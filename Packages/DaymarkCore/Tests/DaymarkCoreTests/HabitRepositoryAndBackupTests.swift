import Foundation
import Testing
@testable import DaymarkCore

@Suite("HabitRepository & BackupCodec")
struct HabitRepositoryAndBackupTests {
    @Test("Upserts habit, prevents duplicate logs per day, and toggles cleanly")
    func repositoryCrudAndUpsert() throws {
        let repo = try HabitRepository(inMemory: true)
        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))

        let checkboxHabit = Habit(
            name: "Morning workout",
            trackingType: .checkbox,
            targetValue: 1,
            startDate: today.addingDays(-5)
        )
        let checkboxSchedule = HabitSchedule(habitId: checkboxHabit.id, scheduleType: .daily)

        let waterHabit = Habit(
            name: "Drink 3L water",
            trackingType: .numeric,
            targetValue: 3.0,
            unit: "litres",
            startDate: today.addingDays(-5)
        )
        let waterSchedule = HabitSchedule(habitId: waterHabit.id, scheduleType: .daily)

        try repo.upsertHabit(checkboxHabit, schedule: checkboxSchedule)
        try repo.upsertHabit(waterHabit, schedule: waterSchedule)

        // Toggle checkbox on -> completed
        let firstToggle = try repo.toggleCheckboxHabit(habitId: checkboxHabit.id, date: today)
        #expect(firstToggle.status == .completed)
        #expect(firstToggle.value == 1)

        // Toggle checkbox off -> pending
        let secondToggle = try repo.toggleCheckboxHabit(habitId: checkboxHabit.id, date: today)
        #expect(secondToggle.status == .pending)
        #expect(secondToggle.value == 0)

        // Numeric partial -> completed (same habit_id + log_date updates in place)
        let partialLog = try repo.upsertLog(habitId: waterHabit.id, date: today, value: 1.5)
        #expect(partialLog.status == .partial)
        #expect(partialLog.completedAt == nil)

        let completedLog = try repo.upsertLog(habitId: waterHabit.id, date: today, value: 3.0)
        #expect(completedLog.id == partialLog.id)
        #expect(completedLog.status == .completed)
        #expect(completedLog.completedAt != nil)

        let snapshot = try repo.fetchSnapshot()
        #expect(snapshot.habits.count == 2)
        #expect(snapshot.logsByHabit[waterHabit.id]?.count == 1)
    }

    @Test("Backup export and restore round-trip preserves exact data and clears OS notification IDs")
    func backupRoundTrip() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("daymark-test-\(UUID().uuidString)")
            .appendingPathComponent("daymark.sqlite")
        defer { try? FileManager.default.removeItem(at: tempURL.deletingLastPathComponent()) }

        let repo = try HabitRepository(databaseURL: tempURL)
        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))

        let category = HabitCategory(name: "Health", colorHex: "#61C7FA", symbolName: "drop.fill", sortOrder: 0)
        try repo.upsertCategory(category)

        let habit = Habit(
            name: "Drink 3L water",
            categoryId: category.id,
            trackingType: .numeric,
            targetValue: 3.0,
            unit: "L",
            colorHex: "#61C7FA",
            symbolName: "drop.fill",
            startDate: today.addingDays(-2),
            pinnedForWidget: true
        )
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .weekdays, daysOfWeek: [1, 2, 3, 4, 5])
        let reminder = Reminder(
            habitId: habit.id,
            mode: .interval,
            reminderTime: nil,
            intervalHours: nil,
            intervalMinutes: 45,
            windowStart: "09:00",
            windowEnd: "18:00",
            enabled: true,
            notificationIds: ["old-os-id-1", "old-os-id-2"]
        )

        try repo.upsertHabit(habit, schedule: schedule, reminder: reminder)
        try repo.upsertLog(habitId: habit.id, date: today, value: 3.0)
        try repo.setSetting(key: "theme", value: "\"oled_dark\"")

        let exported = try repo.exportBackup()
        let json = try BackupCodec.encode(exported)

        try repo.eraseAllData()
        #expect(try repo.fetchHabits().isEmpty)

        let decoded = try BackupCodec.decodeAndValidate(json)
        try repo.importBackup(decoded, replaceExisting: true)

        let restored = try repo.fetchSnapshot()
        #expect(restored.categories == [category])
        #expect(restored.habits.count == 1)
        #expect(restored.habits.first?.id == habit.id)
        #expect(restored.schedulesByHabit[habit.id] == schedule)
        #expect(restored.logsByHabit[habit.id]?[today]?.status == .completed)
        #expect(restored.remindersByHabit[habit.id]?.notificationIds.isEmpty == true)
        #expect(restored.remindersByHabit[habit.id]?.intervalMinutes == 45)
        #expect(restored.remindersByHabit[habit.id]?.windowStart == "09:00")
        #expect(restored.remindersByHabit[habit.id]?.windowEnd == "18:00")
        #expect(restored.settings["theme"] == "\"oled_dark\"")
    }

    @Test("BackupCodec rejects unsupported schema version and orphan logs")
    func backupValidationErrors() throws {
        let habitId = UUID()
        let date = try #require(LocalDateKey(rawValue: "2026-12-09"))

        let badVersion = DaymarkBackup(
            schemaVersion: 99,
            categories: [],
            habits: [],
            schedules: [],
            logs: [],
            reminders: []
        )
        #expect(throws: BackupError.unsupportedSchemaVersion(99)) {
            try BackupCodec.validate(badVersion)
        }

        let orphanLogBackup = DaymarkBackup(
            schemaVersion: 1,
            categories: [],
            habits: [],
            schedules: [],
            logs: [HabitLog(habitId: habitId, logDate: date, value: 1, status: .completed)],
            reminders: []
        )
        #expect(throws: BackupError.orphanLog(habitId)) {
            try BackupCodec.validate(orphanLogBackup)
        }
    }

    @Test("AutoBackupService snapshots, deduplicates unchanged data, mirrors, and prunes cleanly")
    func autoBackupServiceLifecycle() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("daymark-autobackup-\(UUID().uuidString)")
        let backupDir = root.appendingPathComponent("AutoBackups", isDirectory: true)
        let mirrorDir = root.appendingPathComponent("Mirror", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        #expect(SyncConfiguration.activeMode == .local)
        #expect(SyncConfiguration.isCloudKitEnabled == false)

        let repo = try HabitRepository(inMemory: true)
        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))
        let habit = Habit(name: "Drink water", trackingType: .checkbox)
        try repo.upsertHabit(habit, schedule: HabitSchedule(habitId: habit.id))

        let first = try #require(try AutoBackupService.writeSnapshot(
            from: repo,
            into: backupDir,
            maxRetained: 2,
            mirrorDirectory: mirrorDir
        ))
        // Second call with unchanged data deduplicates
        let second = try AutoBackupService.writeSnapshot(
            from: repo,
            into: backupDir,
            maxRetained: 2,
            mirrorDirectory: mirrorDir
        )
        #expect(second?.id == first.id)
        #expect(AutoBackupService.listBackups(in: backupDir).count == 1)

        // Mutate data twice and retain max 2 snapshots
        try repo.upsertLog(habitId: habit.id, date: today, value: 1)
        _ = try AutoBackupService.writeSnapshot(from: repo, into: backupDir, maxRetained: 2, mirrorDirectory: mirrorDir)

        try repo.upsertLog(habitId: habit.id, date: today.addingDays(-1), value: 1)
        _ = try AutoBackupService.writeSnapshot(from: repo, into: backupDir, maxRetained: 2, mirrorDirectory: mirrorDir)

        #expect(AutoBackupService.listBackups(in: backupDir).count == 2)
        let mirrored = try #require(try AutoBackupService.loadMirroredBackup(in: mirrorDir))
        #expect(mirrored.logs.count == 2)
    }

    @Test("Migrates existing v1 SQLite database lacking interval_minutes to v2 cleanly")
    func v1DatabaseMigratesIntervalMinutes() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("daymark-v1-mig-\(UUID().uuidString)")
        let dbURL = dir.appendingPathComponent("daymark.sqlite")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // Seed a legacy v1 SQLite file without `interval_minutes`
        do {
            let legacy = try SQLiteDatabase(path: dbURL.path)
            try legacy.execute("""
                CREATE TABLE habit_category (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, color_hex TEXT NOT NULL, symbol_name TEXT NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0);
            """)
            try legacy.execute("""
                CREATE TABLE habit (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, category_id TEXT, tracking_type TEXT NOT NULL, target_value REAL NOT NULL, unit TEXT NOT NULL DEFAULT '', color_hex TEXT NOT NULL, symbol_name TEXT NOT NULL, start_date TEXT NOT NULL, status TEXT NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0, pinned_for_widget INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL);
            """)
            try legacy.execute("""
                CREATE TABLE habit_schedule (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL UNIQUE, schedule_type TEXT NOT NULL, days_of_week_json TEXT NOT NULL DEFAULT '[]', interval_days INTEGER, weekly_target INTEGER);
            """)
            try legacy.execute("""
                CREATE TABLE habit_log (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL, log_date TEXT NOT NULL, value REAL NOT NULL DEFAULT 0, status TEXT NOT NULL, completed_at TEXT, updated_at TEXT NOT NULL, UNIQUE(habit_id, log_date));
            """)
            try legacy.execute("""
                CREATE TABLE reminder (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL UNIQUE, mode TEXT NOT NULL, reminder_time TEXT, interval_hours INTEGER, window_start TEXT, window_end TEXT, enabled INTEGER NOT NULL DEFAULT 1, notification_ids_json TEXT NOT NULL DEFAULT '[]');
            """)
            try legacy.execute("""
                CREATE TABLE app_setting (key TEXT PRIMARY KEY NOT NULL, value_json TEXT NOT NULL, updated_at TEXT NOT NULL);
            """)
            try legacy.setUserVersion(1)
        }

        let repo = try HabitRepository(databaseURL: dbURL)
        let habit = Habit(name: "Water", trackingType: .numeric, targetValue: 3, unit: "L")
        let reminder = Reminder(
            habitId: habit.id,
            mode: .interval,
            reminderTime: nil,
            intervalHours: nil,
            intervalMinutes: 45,
            windowStart: "09:00",
            windowEnd: "18:00",
            enabled: true
        )
        try repo.upsertHabit(habit, schedule: HabitSchedule(habitId: habit.id), reminder: reminder)

        let fetched = try repo.fetchReminders()
        #expect(fetched.count == 1)
        #expect(fetched.first?.intervalMinutes == 45)
    }

    @Test("Migration v3 deduplicates identical habit clones while keeping distinct habits")
    func v3MigrationDeduplicatesIdenticalHabits() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("daymark-v3-dedupe-\(UUID().uuidString)")
        let dbURL = dir.appendingPathComponent("daymark.sqlite")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))
        do {
            let legacy = try SQLiteDatabase(path: dbURL.path)
            let ddlStatements = [
                "CREATE TABLE habit_category (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, color_hex TEXT NOT NULL, symbol_name TEXT NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0);",
                "CREATE TABLE habit (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, category_id TEXT, tracking_type TEXT NOT NULL, target_value REAL NOT NULL, unit TEXT NOT NULL DEFAULT '', color_hex TEXT NOT NULL, symbol_name TEXT NOT NULL, start_date TEXT NOT NULL, status TEXT NOT NULL, sort_order INTEGER NOT NULL DEFAULT 0, pinned_for_widget INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL);",
                "CREATE TABLE habit_schedule (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL UNIQUE, schedule_type TEXT NOT NULL, days_of_week_json TEXT NOT NULL DEFAULT '[]', interval_days INTEGER, weekly_target INTEGER);",
                "CREATE TABLE habit_log (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL, log_date TEXT NOT NULL, value REAL NOT NULL DEFAULT 0, status TEXT NOT NULL, completed_at TEXT, updated_at TEXT NOT NULL, UNIQUE(habit_id, log_date));",
                "CREATE TABLE reminder (id TEXT PRIMARY KEY NOT NULL, habit_id TEXT NOT NULL UNIQUE, mode TEXT NOT NULL, reminder_time TEXT, interval_hours INTEGER, interval_minutes INTEGER, window_start TEXT, window_end TEXT, enabled INTEGER NOT NULL DEFAULT 1, notification_ids_json TEXT NOT NULL DEFAULT '[]');",
                "CREATE TABLE app_setting (key TEXT PRIMARY KEY NOT NULL, value_json TEXT NOT NULL, updated_at TEXT NOT NULL);"
            ]
            for sql in ddlStatements {
                try legacy.execute(sql)
            }
            // Insert 3 identical clones of "Morning workout" + 1 distinct "Read a book"
            let cloneIds = [UUID().uuidString, UUID().uuidString, UUID().uuidString]
            for (idx, cid) in cloneIds.enumerated() {
                try legacy.execute(
                    "INSERT INTO habit VALUES (?, 'Morning workout', NULL, 'duration', 45, 'min', '#279AF4', 'figure.run', '2026-12-01', 'active', 0, 1, '2026-12-01T00:00:00Z', '2026-12-01T00:00:00Z');"
                    , bindings: [.text(cid)]
                )
                try legacy.execute(
                    "INSERT INTO habit_schedule VALUES (?, ?, 'daily', '[]', NULL, NULL);",
                    bindings: [.text(UUID().uuidString), .text(cid)]
                )
                if idx == 1 {
                    try legacy.execute(
                        "INSERT INTO habit_log VALUES (?, ?, ?, 45, 'completed', NULL, '2026-12-09T00:00:00Z');",
                        bindings: [.text(UUID().uuidString), .text(cid), .text(today.rawValue)]
                    )
                }
            }
            let distinctId = UUID().uuidString
            try legacy.execute(
                "INSERT INTO habit VALUES (?, 'Read a book', NULL, 'checkbox', 1, '20 min', '#C56AF7', 'book.fill', '2026-12-01', 'active', 1, 1, '2026-12-01T00:00:00Z', '2026-12-01T00:00:00Z');",
                bindings: [.text(distinctId)]
            )
            try legacy.setUserVersion(2)
        }

        let repo = try HabitRepository(databaseURL: dbURL)
        let habits = try repo.fetchHabits()
        #expect(habits.count == 2)
        #expect(Set(habits.map(\.name)) == ["Morning workout", "Read a book"])
        // The clone that had logged history should be preserved
        let workout = try #require(habits.first { $0.name == "Morning workout" })
        let logs = try repo.fetchLogs()
        #expect(logs.contains { $0.habitId == workout.id })
    }

    @Test("Goals persist through SQLite v4 migration, progress computation, and backup round-trip")
    func goalPersistenceProgressAndBackup() throws {
        let repo = try HabitRepository(inMemory: true)
        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))

        let timelineGoal = Goal(
            name: "30-Day Exercise Challenge",
            symbolName: "figure.run",
            colorHex: "#279AF4",
            startDate: today.addingDays(-10),
            endDate: today.addingDays(20),
            progressMode: .timeline,
            reminderEnabled: true,
            reminderTime: "08:30"
        )
        #expect(timelineGoal.daysRemaining(from: today) == 20)
        #expect(abs(timelineGoal.progressRatio(on: today) - (10.0 / 30.0)) < 0.001)

        let targetGoal = Goal(
            name: "Read 10 Books",
            symbolName: "book.fill",
            colorHex: "#C56AF7",
            startDate: today.addingDays(-5),
            endDate: today.addingDays(25),
            progressMode: .target,
            targetValue: 10,
            currentValue: 4,
            unit: "books"
        )
        #expect(targetGoal.progressPercent(on: today) == 40)

        try repo.upsertGoal(timelineGoal)
        try repo.upsertGoal(targetGoal)

        let backup = try repo.exportBackup()
        let encoded = try BackupCodec.encode(backup)
        try repo.eraseAllData()
        #expect(try repo.fetchGoals().isEmpty)

        let decoded = try BackupCodec.decodeAndValidate(encoded)
        try repo.importBackup(decoded, replaceExisting: true)
        let restored = try repo.fetchGoals()
        #expect(restored.count == 2)
        #expect(restored.contains { $0.id == timelineGoal.id && $0.reminderTime == "08:30" })
        #expect(restored.contains { $0.id == targetGoal.id && $0.currentValue == 4 && $0.unit == "books" })
    }
}
