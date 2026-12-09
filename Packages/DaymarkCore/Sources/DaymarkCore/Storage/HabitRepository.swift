import Foundation

public enum RepositoryError: Error, LocalizedError, Equatable {
    case habitNotFound(UUID)
    case goalNotFound(UUID)
    case invalidData(String)

    public var errorDescription: String? {
        switch self {
        case .habitNotFound(let id): return "Habit not found: \(id.uuidString)"
        case .goalNotFound(let id): return "Goal not found: \(id.uuidString)"
        case .invalidData(let message): return "Invalid persisted data: \(message)"
        }
    }
}

public final class HabitRepository: Sendable {
    private let db: SQLiteDatabase

    public init(databaseURL: URL) throws {
        let dir = databaseURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.db = try SQLiteDatabase(path: databaseURL.path)
        try migrateIfNeeded()
    }

    public init(inMemory: Bool = true) throws {
        let path = inMemory ? ":memory:" : AppGroupConfig.databaseURL().path
        self.db = try SQLiteDatabase(path: path)
        try migrateIfNeeded()
    }

    // MARK: - Migrations

    private func migrateIfNeeded() throws {
        try db.inTransaction {
            let version = try db.userVersion()
            if version < 1 {
                try applyMigrationV1()
                try db.setUserVersion(1)
            }
            if version < 2 {
                try applyMigrationV2()
                try db.setUserVersion(2)
            }
            if version < 3 {
                try applyMigrationV3()
                try db.setUserVersion(3)
            }
            if version < 4 {
                try applyMigrationV4()
                try db.setUserVersion(4)
            }
        }
    }

    private func applyMigrationV4() throws {
        let statements = [
            """
            CREATE TABLE IF NOT EXISTS goal (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                symbol_name TEXT NOT NULL,
                color_hex TEXT NOT NULL,
                start_date TEXT NOT NULL,
                end_date TEXT NOT NULL,
                progress_mode TEXT NOT NULL CHECK (progress_mode IN ('timeline', 'target')),
                target_value REAL NOT NULL CHECK (target_value > 0),
                current_value REAL NOT NULL DEFAULT 0,
                unit TEXT NOT NULL DEFAULT '',
                status TEXT NOT NULL CHECK (status IN ('active', 'completed', 'archived')),
                reminder_enabled INTEGER NOT NULL DEFAULT 0,
                reminder_time TEXT,
                notification_ids_json TEXT NOT NULL DEFAULT '[]',
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """,
            "CREATE INDEX IF NOT EXISTS idx_goal_status_order ON goal(status, sort_order);"
        ]
        for sql in statements {
            try db.execute(sql)
        }
    }

    private func applyMigrationV2() throws {
        let reminderColumns = try db.query("PRAGMA table_info(reminder);") { row in
            try row.text(1)
        }
        if !reminderColumns.contains("interval_minutes") {
            try db.execute("ALTER TABLE reminder ADD COLUMN interval_minutes INTEGER;")
        }
    }

    /// Collapses accidental exact-duplicate habit clones (same name, type, target, unit, color, and symbol),
    /// keeping the row with the most logged history (or deterministic sample ID / earliest createdAt).
    private func applyMigrationV3() throws {
        struct Candidate {
            let id: String
            let signature: String
            let logCount: Int
            let createdAt: String
        }

        let rows = try db.query(
            """
            SELECT h.id, h.name, h.tracking_type, h.target_value, h.unit, h.color_hex, h.symbol_name, h.created_at,
                   (SELECT COUNT(*) FROM habit_log l WHERE l.habit_id = h.id) AS log_count
            FROM habit h;
            """
        ) { row in
            let id = try row.text(0)
            let sig = [
                try row.text(1),
                try row.text(2),
                String(format: "%.4f", row.double(3)),
                try row.text(4),
                (try row.text(5)).uppercased(),
                try row.text(6)
            ].joined(separator: "|")
            return Candidate(
                id: id,
                signature: sig,
                logCount: row.integer(8),
                createdAt: try row.text(7)
            )
        }

        let grouped = Dictionary(grouping: rows, by: \.signature)
        for (_, candidates) in grouped where candidates.count > 1 {
            let sorted = candidates.sorted { lhs, rhs in
                if lhs.logCount != rhs.logCount { return lhs.logCount > rhs.logCount }
                let lhsSample = lhs.id.hasPrefix("11111111-")
                let rhsSample = rhs.id.hasPrefix("11111111-")
                if lhsSample != rhsSample { return lhsSample }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id < rhs.id
            }
            for duplicate in sorted.dropFirst() {
                try db.execute("DELETE FROM habit WHERE id = ?;", bindings: [.text(duplicate.id)])
            }
        }
    }

    private func applyMigrationV1() throws {
        let statements = [
            """
            CREATE TABLE IF NOT EXISTS habit_category (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                color_hex TEXT NOT NULL,
                symbol_name TEXT NOT NULL,
                sort_order INTEGER NOT NULL DEFAULT 0
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS habit (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                category_id TEXT REFERENCES habit_category(id) ON DELETE SET NULL,
                tracking_type TEXT NOT NULL CHECK (tracking_type IN ('checkbox', 'numeric', 'duration')),
                target_value REAL NOT NULL CHECK (target_value > 0),
                unit TEXT NOT NULL DEFAULT '',
                color_hex TEXT NOT NULL,
                symbol_name TEXT NOT NULL,
                start_date TEXT NOT NULL,
                status TEXT NOT NULL CHECK (status IN ('active', 'paused', 'archived')),
                sort_order INTEGER NOT NULL DEFAULT 0,
                pinned_for_widget INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS habit_schedule (
                id TEXT PRIMARY KEY NOT NULL,
                habit_id TEXT NOT NULL UNIQUE REFERENCES habit(id) ON DELETE CASCADE,
                schedule_type TEXT NOT NULL CHECK (schedule_type IN ('daily', 'weekdays', 'interval', 'weekly_quota')),
                days_of_week_json TEXT NOT NULL DEFAULT '[]',
                interval_days INTEGER,
                weekly_target INTEGER
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS habit_log (
                id TEXT PRIMARY KEY NOT NULL,
                habit_id TEXT NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
                log_date TEXT NOT NULL,
                value REAL NOT NULL DEFAULT 0,
                status TEXT NOT NULL CHECK (status IN ('pending', 'partial', 'completed', 'skipped')),
                completed_at TEXT,
                updated_at TEXT NOT NULL,
                UNIQUE(habit_id, log_date)
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS reminder (
                id TEXT PRIMARY KEY NOT NULL,
                habit_id TEXT NOT NULL UNIQUE REFERENCES habit(id) ON DELETE CASCADE,
                mode TEXT NOT NULL CHECK (mode IN ('fixed_time', 'interval')),
                reminder_time TEXT,
                interval_hours INTEGER,
                interval_minutes INTEGER,
                window_start TEXT,
                window_end TEXT,
                enabled INTEGER NOT NULL DEFAULT 1,
                notification_ids_json TEXT NOT NULL DEFAULT '[]'
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS app_setting (
                key TEXT PRIMARY KEY NOT NULL,
                value_json TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            """,
            "CREATE INDEX IF NOT EXISTS idx_habit_status_order ON habit(status, sort_order);",
            "CREATE INDEX IF NOT EXISTS idx_habit_log_date ON habit_log(log_date);"
        ]

        for sql in statements {
            try db.execute(sql)
        }
    }

    // MARK: - Reads

    public func fetchSnapshot() throws -> DaymarkSnapshot {
        let categories = try fetchCategories()
        let habits = try fetchHabits()
        let schedules = try fetchSchedules()
        let logs = try fetchLogs()
        let reminders = try fetchReminders()
        let goals = try fetchGoals()
        let settings = try fetchSettings()

        var schedulesByHabit: [UUID: HabitSchedule] = [:]
        for schedule in schedules {
            schedulesByHabit[schedule.habitId] = schedule
        }

        var logsByHabit: [UUID: [LocalDateKey: HabitLog]] = [:]
        for log in logs {
            logsByHabit[log.habitId, default: [:]][log.logDate] = log
        }

        var remindersByHabit: [UUID: Reminder] = [:]
        for reminder in reminders {
            remindersByHabit[reminder.habitId] = reminder
        }

        return DaymarkSnapshot(
            categories: categories,
            habits: habits,
            schedulesByHabit: schedulesByHabit,
            logsByHabit: logsByHabit,
            remindersByHabit: remindersByHabit,
            goals: goals,
            settings: settings
        )
    }

    public func fetchCategories() throws -> [HabitCategory] {
        try db.query(
            "SELECT id, name, color_hex, symbol_name, sort_order FROM habit_category ORDER BY sort_order ASC, name ASC;"
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)) else {
                throw RepositoryError.invalidData("Invalid category UUID")
            }
            return HabitCategory(
                id: id,
                name: try row.text(1),
                colorHex: try row.text(2),
                symbolName: try row.text(3),
                sortOrder: row.integer(4)
            )
        }
    }

    public func fetchHabits() throws -> [Habit] {
        try db.query(
            """
            SELECT id, name, category_id, tracking_type, target_value, unit,
                   color_hex, symbol_name, start_date, status, sort_order,
                   pinned_for_widget, created_at, updated_at
            FROM habit
            ORDER BY sort_order ASC, created_at ASC;
            """
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)),
                  let trackingType = TrackingType(rawValue: try row.text(3)),
                  let startDate = LocalDateKey(rawValue: try row.text(8)),
                  let status = HabitStatus(rawValue: try row.text(9)) else {
                throw RepositoryError.invalidData("Corrupted habit row")
            }
            let categoryId = row.optionalText(2).flatMap(UUID.init(uuidString:))
            return Habit(
                id: id,
                name: try row.text(1),
                categoryId: categoryId,
                trackingType: trackingType,
                targetValue: row.double(4),
                unit: try row.text(5),
                colorHex: try row.text(6),
                symbolName: try row.text(7),
                startDate: startDate,
                status: status,
                sortOrder: row.integer(10),
                pinnedForWidget: row.bool(11),
                createdAt: Self.parseDate(try row.text(12)) ?? .now,
                updatedAt: Self.parseDate(try row.text(13)) ?? .now
            )
        }
    }

    public func fetchSchedules() throws -> [HabitSchedule] {
        try db.query(
            """
            SELECT id, habit_id, schedule_type, days_of_week_json, interval_days, weekly_target
            FROM habit_schedule;
            """
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)),
                  let habitId = UUID(uuidString: try row.text(1)),
                  let scheduleType = ScheduleType(rawValue: try row.text(2)) else {
                throw RepositoryError.invalidData("Corrupted schedule row")
            }
            let days: [Int] = Self.decodeJSON(try row.text(3)) ?? []
            return HabitSchedule(
                id: id,
                habitId: habitId,
                scheduleType: scheduleType,
                daysOfWeek: days,
                intervalDays: row.optionalInteger(4),
                weeklyTarget: row.optionalInteger(5)
            )
        }
    }

    public func fetchLogs() throws -> [HabitLog] {
        try db.query(
            """
            SELECT id, habit_id, log_date, value, status, completed_at, updated_at
            FROM habit_log
            ORDER BY log_date DESC;
            """
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)),
                  let habitId = UUID(uuidString: try row.text(1)),
                  let logDate = LocalDateKey(rawValue: try row.text(2)),
                  let status = LogStatus(rawValue: try row.text(4)) else {
                throw RepositoryError.invalidData("Corrupted habit_log row")
            }
            return HabitLog(
                id: id,
                habitId: habitId,
                logDate: logDate,
                value: row.double(3),
                status: status,
                completedAt: row.optionalText(5).flatMap(Self.parseDate),
                updatedAt: Self.parseDate(try row.text(6)) ?? .now
            )
        }
    }

    public func fetchReminders() throws -> [Reminder] {
        try db.query(
            """
            SELECT id, habit_id, mode, reminder_time, interval_hours, window_start, window_end, enabled, notification_ids_json, interval_minutes
            FROM reminder;
            """
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)),
                  let habitId = UUID(uuidString: try row.text(1)),
                  let mode = ReminderMode(rawValue: try row.text(2)) else {
                throw RepositoryError.invalidData("Corrupted reminder row")
            }
            let ids: [String] = Self.decodeJSON(try row.text(8)) ?? []
            return Reminder(
                id: id,
                habitId: habitId,
                mode: mode,
                reminderTime: row.optionalText(3),
                intervalHours: row.optionalInteger(4),
                intervalMinutes: row.optionalInteger(9),
                windowStart: row.optionalText(5),
                windowEnd: row.optionalText(6),
                enabled: row.bool(7),
                notificationIds: ids
            )
        }
    }

    public func fetchSettings() throws -> [String: String] {
        let pairs = try db.query("SELECT key, value_json FROM app_setting;") { row in
            (try row.text(0), try row.text(1))
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }

    public func fetchGoals() throws -> [Goal] {
        try db.query(
            """
            SELECT id, name, symbol_name, color_hex, start_date, end_date,
                   progress_mode, target_value, current_value, unit, status,
                   reminder_enabled, reminder_time, notification_ids_json,
                   sort_order, created_at, updated_at
            FROM goal
            ORDER BY sort_order ASC, end_date ASC, created_at ASC;
            """
        ) { row in
            guard let id = UUID(uuidString: try row.text(0)),
                  let startDate = LocalDateKey(rawValue: try row.text(4)),
                  let endDate = LocalDateKey(rawValue: try row.text(5)),
                  let progressMode = GoalProgressMode(rawValue: try row.text(6)),
                  let status = GoalStatus(rawValue: try row.text(10)) else {
                throw RepositoryError.invalidData("Corrupted goal row")
            }
            let ids: [String] = Self.decodeJSON(try row.text(13)) ?? []
            return Goal(
                id: id,
                name: try row.text(1),
                symbolName: try row.text(2),
                colorHex: try row.text(3),
                startDate: startDate,
                endDate: endDate,
                progressMode: progressMode,
                targetValue: row.double(7),
                currentValue: row.double(8),
                unit: try row.text(9),
                status: status,
                reminderEnabled: row.bool(11),
                reminderTime: row.optionalText(12),
                notificationIds: ids,
                sortOrder: row.integer(14),
                createdAt: Self.parseDate(try row.text(15)) ?? .now,
                updatedAt: Self.parseDate(try row.text(16)) ?? .now
            )
        }
    }

    // MARK: - Writes

    public func upsertCategory(_ category: HabitCategory) throws {
        try db.execute(
            """
            INSERT INTO habit_category (id, name, color_hex, symbol_name, sort_order)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                color_hex = excluded.color_hex,
                symbol_name = excluded.symbol_name,
                sort_order = excluded.sort_order;
            """,
            bindings: [
                .text(category.id.uuidString),
                .text(category.name),
                .text(category.colorHex),
                .text(category.symbolName),
                .integer(Int64(category.sortOrder))
            ]
        )
    }

    public func deleteCategory(id: UUID) throws {
        try db.execute("DELETE FROM habit_category WHERE id = ?;", bindings: [.text(id.uuidString)])
    }

    public func upsertHabit(
        _ habit: Habit,
        schedule: HabitSchedule,
        reminder: Reminder? = nil
    ) throws {
        try db.inTransaction {
            try insertOrUpdateHabitRow(habit)
            try insertOrUpdateScheduleRow(schedule)
            if let reminder {
                try insertOrUpdateReminderRow(reminder)
            } else {
                try db.execute("DELETE FROM reminder WHERE habit_id = ?;", bindings: [.text(habit.id.uuidString)])
            }
        }
    }

    public func setHabitStatus(id: UUID, status: HabitStatus, updatedAt: Date = .now) throws {
        try db.execute(
            "UPDATE habit SET status = ?, updated_at = ? WHERE id = ?;",
            bindings: [.text(status.rawValue), .text(Self.formatDate(updatedAt)), .text(id.uuidString)]
        )
    }

    public func reorderHabits(_ orderedIds: [UUID], updatedAt: Date = .now) throws {
        let nowString = Self.formatDate(updatedAt)
        try db.inTransaction {
            for (index, id) in orderedIds.enumerated() {
                try db.execute(
                    "UPDATE habit SET sort_order = ?, updated_at = ? WHERE id = ?;",
                    bindings: [.integer(Int64(index)), .text(nowString), .text(id.uuidString)]
                )
            }
        }
    }

    public func deleteHabit(id: UUID) throws {
        try db.execute("DELETE FROM habit WHERE id = ?;", bindings: [.text(id.uuidString)])
    }

    @discardableResult
    public func upsertLog(
        habitId: UUID,
        date: LocalDateKey,
        value: Double,
        explicitStatus: LogStatus? = nil,
        now: Date = .now
    ) throws -> HabitLog {
        try db.inTransaction {
            let habits = try db.query(
                "SELECT target_value FROM habit WHERE id = ? LIMIT 1;",
                bindings: [.text(habitId.uuidString)]
            ) { $0.double(0) }

            guard let targetValue = habits.first else {
                throw RepositoryError.habitNotFound(habitId)
            }

            let clampedValue = max(0, value)
            let derivedStatus: LogStatus
            if let explicitStatus {
                derivedStatus = explicitStatus
            } else if clampedValue >= targetValue {
                derivedStatus = .completed
            } else if clampedValue > 0 {
                derivedStatus = .partial
            } else {
                derivedStatus = .pending
            }

            let existing = try db.query(
                "SELECT id, completed_at FROM habit_log WHERE habit_id = ? AND log_date = ? LIMIT 1;",
                bindings: [.text(habitId.uuidString), .text(date.rawValue)]
            ) { row in
                (try row.text(0), row.optionalText(1).flatMap(Self.parseDate))
            }.first

            let logId = existing.flatMap { UUID(uuidString: $0.0) } ?? UUID()
            let completedAt: Date? = derivedStatus == .completed ? (existing?.1 ?? now) : nil

            try db.execute(
                """
                INSERT INTO habit_log (id, habit_id, log_date, value, status, completed_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(habit_id, log_date) DO UPDATE SET
                    value = excluded.value,
                    status = excluded.status,
                    completed_at = excluded.completed_at,
                    updated_at = excluded.updated_at;
                """,
                bindings: [
                    .text(logId.uuidString),
                    .text(habitId.uuidString),
                    .text(date.rawValue),
                    .real(clampedValue),
                    .text(derivedStatus.rawValue),
                    completedAt.map { .text(Self.formatDate($0)) } ?? .null,
                    .text(Self.formatDate(now))
                ]
            )

            return HabitLog(
                id: logId,
                habitId: habitId,
                logDate: date,
                value: clampedValue,
                status: derivedStatus,
                completedAt: completedAt,
                updatedAt: now
            )
        }
    }

    @discardableResult
    public func toggleCheckboxHabit(
        habitId: UUID,
        date: LocalDateKey,
        now: Date = .now
    ) throws -> HabitLog {
        try db.inTransaction {
            let rows = try db.query(
                "SELECT target_value FROM habit WHERE id = ? LIMIT 1;",
                bindings: [.text(habitId.uuidString)]
            ) { $0.double(0) }
            guard let targetValue = rows.first else {
                throw RepositoryError.habitNotFound(habitId)
            }

            let current = try db.query(
                "SELECT value, status FROM habit_log WHERE habit_id = ? AND log_date = ? LIMIT 1;",
                bindings: [.text(habitId.uuidString), .text(date.rawValue)]
            ) { row in
                (row.double(0), try row.text(1))
            }.first

            let isCurrentlyDone = (current?.1 == LogStatus.completed.rawValue)
                || ((current?.0 ?? 0) >= targetValue && current?.1 != LogStatus.skipped.rawValue)

            let nextValue = isCurrentlyDone ? 0.0 : targetValue
            let nextStatus: LogStatus = isCurrentlyDone ? .pending : .completed
            return try upsertLog(habitId: habitId, date: date, value: nextValue, explicitStatus: nextStatus, now: now)
        }
    }

    public func updateReminderNotificationIds(habitId: UUID, notificationIds: [String]) throws {
        try db.execute(
            "UPDATE reminder SET notification_ids_json = ? WHERE habit_id = ?;",
            bindings: [.text(Self.encodeJSON(notificationIds)), .text(habitId.uuidString)]
        )
    }

    public func upsertGoal(_ goal: Goal) throws {
        try db.execute(
            """
            INSERT INTO goal (
                id, name, symbol_name, color_hex, start_date, end_date,
                progress_mode, target_value, current_value, unit, status,
                reminder_enabled, reminder_time, notification_ids_json,
                sort_order, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                symbol_name = excluded.symbol_name,
                color_hex = excluded.color_hex,
                start_date = excluded.start_date,
                end_date = excluded.end_date,
                progress_mode = excluded.progress_mode,
                target_value = excluded.target_value,
                current_value = excluded.current_value,
                unit = excluded.unit,
                status = excluded.status,
                reminder_enabled = excluded.reminder_enabled,
                reminder_time = excluded.reminder_time,
                notification_ids_json = excluded.notification_ids_json,
                sort_order = excluded.sort_order,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                .text(goal.id.uuidString),
                .text(goal.name),
                .text(goal.symbolName),
                .text(goal.colorHex),
                .text(goal.startDate.rawValue),
                .text(goal.endDate.rawValue),
                .text(goal.progressMode.rawValue),
                .real(goal.targetValue),
                .real(goal.currentValue),
                .text(goal.unit),
                .text(goal.status.rawValue),
                .integer(goal.reminderEnabled ? 1 : 0),
                goal.reminderTime.map { .text($0) } ?? .null,
                .text(Self.encodeJSON(goal.notificationIds)),
                .integer(Int64(goal.sortOrder)),
                .text(Self.formatDate(goal.createdAt)),
                .text(Self.formatDate(goal.updatedAt))
            ]
        )
    }

    public func setGoalStatus(id: UUID, status: GoalStatus, updatedAt: Date = .now) throws {
        try db.execute(
            "UPDATE goal SET status = ?, updated_at = ? WHERE id = ?;",
            bindings: [.text(status.rawValue), .text(Self.formatDate(updatedAt)), .text(id.uuidString)]
        )
    }

    public func updateGoalNotificationIds(goalId: UUID, notificationIds: [String]) throws {
        try db.execute(
            "UPDATE goal SET notification_ids_json = ? WHERE id = ?;",
            bindings: [.text(Self.encodeJSON(notificationIds)), .text(goalId.uuidString)]
        )
    }

    public func deleteGoal(id: UUID) throws {
        try db.execute("DELETE FROM goal WHERE id = ?;", bindings: [.text(id.uuidString)])
    }

    public func setSetting(key: String, value: String, now: Date = .now) throws {
        try db.execute(
            """
            INSERT INTO app_setting (key, value_json, updated_at)
            VALUES (?, ?, ?)
            ON CONFLICT(key) DO UPDATE SET
                value_json = excluded.value_json,
                updated_at = excluded.updated_at;
            """,
            bindings: [.text(key), .text(value), .text(Self.formatDate(now))]
        )
    }

    public func eraseAllData() throws {
        try db.inTransaction {
            try db.execute("DELETE FROM habit_log;")
            try db.execute("DELETE FROM reminder;")
            try db.execute("DELETE FROM habit_schedule;")
            try db.execute("DELETE FROM habit;")
            try db.execute("DELETE FROM habit_category;")
            try db.execute("DELETE FROM goal;")
            try db.execute("DELETE FROM app_setting;")
        }
    }

    // MARK: - Backup

    public func exportBackup(now: Date = .now) throws -> DaymarkBackup {
        let snapshot = try fetchSnapshot()
        let schedules = snapshot.schedulesByHabit.values.sorted { $0.habitId.uuidString < $1.habitId.uuidString }
        let logs = snapshot.logsByHabit.values.flatMap { $0.values }.sorted {
            if $0.logDate != $1.logDate { return $0.logDate < $1.logDate }
            return $0.habitId.uuidString < $1.habitId.uuidString
        }
        let reminders = snapshot.remindersByHabit.values.sorted { $0.habitId.uuidString < $1.habitId.uuidString }

        return DaymarkBackup(
            schemaVersion: DaymarkBackup.currentSchemaVersion,
            exportedAt: now,
            categories: snapshot.categories,
            habits: snapshot.habits,
            schedules: schedules,
            logs: logs,
            reminders: reminders,
            goals: snapshot.goals,
            settings: snapshot.settings
        )
    }

    public func importBackup(_ backup: DaymarkBackup, replaceExisting: Bool = true) throws {
        try BackupCodec.validate(backup)
        try db.inTransaction {
            if replaceExisting {
                try eraseAllData()
            }

            for category in backup.categories {
                try upsertCategory(category)
            }
            for habit in backup.habits {
                try insertOrUpdateHabitRow(habit)
            }
            for schedule in backup.schedules {
                try insertOrUpdateScheduleRow(schedule)
            }
            for log in backup.logs {
                try insertOrUpdateLogRow(log)
            }
            for reminder in backup.reminders {
                // Restored notifications must be re-scheduled on this device cleanly
                var sanitized = reminder
                sanitized.notificationIds = []
                try insertOrUpdateReminderRow(sanitized)
            }
            for goal in backup.goals {
                var sanitized = goal
                sanitized.notificationIds = []
                try upsertGoal(sanitized)
            }
            for (key, value) in backup.settings {
                try setSetting(key: key, value: value)
            }
        }
    }

    // MARK: - Private Row Helpers

    private func insertOrUpdateHabitRow(_ habit: Habit) throws {
        try db.execute(
            """
            INSERT INTO habit (
                id, name, category_id, tracking_type, target_value, unit,
                color_hex, symbol_name, start_date, status, sort_order,
                pinned_for_widget, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                category_id = excluded.category_id,
                tracking_type = excluded.tracking_type,
                target_value = excluded.target_value,
                unit = excluded.unit,
                color_hex = excluded.color_hex,
                symbol_name = excluded.symbol_name,
                start_date = excluded.start_date,
                status = excluded.status,
                sort_order = excluded.sort_order,
                pinned_for_widget = excluded.pinned_for_widget,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                .text(habit.id.uuidString),
                .text(habit.name),
                habit.categoryId.map { .text($0.uuidString) } ?? .null,
                .text(habit.trackingType.rawValue),
                .real(habit.targetValue),
                .text(habit.unit),
                .text(habit.colorHex),
                .text(habit.symbolName),
                .text(habit.startDate.rawValue),
                .text(habit.status.rawValue),
                .integer(Int64(habit.sortOrder)),
                .integer(habit.pinnedForWidget ? 1 : 0),
                .text(Self.formatDate(habit.createdAt)),
                .text(Self.formatDate(habit.updatedAt))
            ]
        )
    }

    private func insertOrUpdateScheduleRow(_ schedule: HabitSchedule) throws {
        try db.execute(
            """
            INSERT INTO habit_schedule (
                id, habit_id, schedule_type, days_of_week_json, interval_days, weekly_target
            ) VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id) DO UPDATE SET
                id = excluded.id,
                schedule_type = excluded.schedule_type,
                days_of_week_json = excluded.days_of_week_json,
                interval_days = excluded.interval_days,
                weekly_target = excluded.weekly_target;
            """,
            bindings: [
                .text(schedule.id.uuidString),
                .text(schedule.habitId.uuidString),
                .text(schedule.scheduleType.rawValue),
                .text(Self.encodeJSON(schedule.daysOfWeek)),
                schedule.intervalDays.map { .integer(Int64($0)) } ?? .null,
                schedule.weeklyTarget.map { .integer(Int64($0)) } ?? .null
            ]
        )
    }

    private func insertOrUpdateLogRow(_ log: HabitLog) throws {
        try db.execute(
            """
            INSERT INTO habit_log (id, habit_id, log_date, value, status, completed_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id, log_date) DO UPDATE SET
                id = excluded.id,
                value = excluded.value,
                status = excluded.status,
                completed_at = excluded.completed_at,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                .text(log.id.uuidString),
                .text(log.habitId.uuidString),
                .text(log.logDate.rawValue),
                .real(log.value),
                .text(log.status.rawValue),
                log.completedAt.map { .text(Self.formatDate($0)) } ?? .null,
                .text(Self.formatDate(log.updatedAt))
            ]
        )
    }

    private func insertOrUpdateReminderRow(_ reminder: Reminder) throws {
        try db.execute(
            """
            INSERT INTO reminder (
                id, habit_id, mode, reminder_time, interval_hours, interval_minutes, window_start, window_end, enabled, notification_ids_json
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id) DO UPDATE SET
                id = excluded.id,
                mode = excluded.mode,
                reminder_time = excluded.reminder_time,
                interval_hours = excluded.interval_hours,
                interval_minutes = excluded.interval_minutes,
                window_start = excluded.window_start,
                window_end = excluded.window_end,
                enabled = excluded.enabled,
                notification_ids_json = excluded.notification_ids_json;
            """,
            bindings: [
                .text(reminder.id.uuidString),
                .text(reminder.habitId.uuidString),
                .text(reminder.mode.rawValue),
                reminder.reminderTime.map { .text($0) } ?? .null,
                reminder.intervalHours.map { .integer(Int64($0)) } ?? .null,
                reminder.intervalMinutes.map { .integer(Int64($0)) } ?? .null,
                reminder.windowStart.map { .text($0) } ?? .null,
                reminder.windowEnd.map { .text($0) } ?? .null,
                .integer(reminder.enabled ? 1 : 0),
                .text(Self.encodeJSON(reminder.notificationIds))
            ]
        )
    }

    private static func formatDate(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private static func parseDate(_ value: String) -> Date? {
        let withFrac = ISO8601DateFormatter()
        withFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let parsed = withFrac.date(from: value) {
            return parsed
        }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: value)
    }

    private static func encodeJSON<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    private static func decodeJSON<T: Decodable>(_ raw: String) -> T? {
        guard let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
