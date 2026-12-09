import DaymarkCore
import Foundation
import Observation
import WidgetKit

@Observable
@MainActor
final class DaymarkStore {
    private let repository: HabitRepository?
    private(set) var snapshot: DaymarkSnapshot
    private(set) var todayKey: LocalDateKey
    private(set) var dataVersion: Int = 0

    var firstWeekday: Int {
        let raw = AppGroupConfig.sharedDefaults?.integer(forKey: AppGroupConfig.DefaultsKey.firstWeekday) ?? 2
        return (1...7).contains(raw) ? raw : 2
    }

    init(repository: HabitRepository? = nil) {
        let resolvedRepo: HabitRepository?
        if let repository {
            resolvedRepo = repository
        } else {
            resolvedRepo = (try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()))
                ?? (try? HabitRepository(inMemory: true))
        }
        self.repository = resolvedRepo
        self.todayKey = LocalDateKey()
        self.snapshot = (try? resolvedRepo?.fetchSnapshot()) ?? DaymarkSnapshot()
    }

    var todaySummary: DailyDashboardSummary {
        AnalyticsEngine.dailySummary(
            snapshot: snapshot,
            on: todayKey,
            today: todayKey,
            firstWeekday: firstWeekday
        )
    }

    func summary(for date: LocalDateKey) -> DailyDashboardSummary {
        AnalyticsEngine.dailySummary(
            snapshot: snapshot,
            on: date,
            today: todayKey,
            firstWeekday: firstWeekday,
            includeLoggedNonActive: date < todayKey
        )
    }

    func refreshFromDisk() {
        todayKey = LocalDateKey()
        if let fresh = try? repository?.fetchSnapshot() {
            snapshot = fresh
            dataVersion += 1
        }
    }

    func toggleCheckbox(habitId: UUID, on date: LocalDateKey) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            let previousDoneCount = summary(for: date).completedCount
            let updated = try repository.toggleCheckboxHabit(habitId: habitId, date: date)
            snapshot.logsByHabit[habitId, default: [:]][date] = updated
            dataVersion += 1
            HapticsManager.impact(.light)

            let afterSummary = summary(for: date)
            if date == todayKey,
               afterSummary.scheduledCount > 0,
               afterSummary.completedCount == afterSummary.scheduledCount,
               afterSummary.completedCount > previousDoneCount {
                HapticsManager.notify(.success)
                Toasts.shared.showDone("All habits completed today")
            }
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not save habit")
        }
    }

    func updateProgress(habitId: UUID, on date: LocalDateKey, value: Double, status: LogStatus?) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            let wasDone = snapshot.logsByHabit[habitId]?[date]?.status == .completed
            let updated = try repository.upsertLog(
                habitId: habitId,
                date: date,
                value: value,
                explicitStatus: status
            )
            snapshot.logsByHabit[habitId, default: [:]][date] = updated
            dataVersion += 1

            if !wasDone && updated.status == .completed,
               let habit = snapshot.habits.first(where: { $0.id == habitId }) {
                Toasts.shared.showDone("\(habit.name) completed")
            }
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not update progress")
        }
    }

    func saveHabit(_ habit: Habit, schedule: HabitSchedule, reminder: Reminder? = nil) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.upsertHabit(habit, schedule: schedule, reminder: reminder)
            refreshFromDisk()
            Toasts.shared.showDone("Habit saved")
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not save habit")
        }
    }

    func setHabitStatus(id: UUID, status: HabitStatus) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.setHabitStatus(id: id, status: status)
            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not update habit")
        }
    }

    func deleteHabit(id: UUID) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.deleteHabit(id: id)
            refreshFromDisk()
            Toasts.shared.showDone("Habit deleted")
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not delete habit")
        }
    }

    func saveGoal(_ goal: Goal) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.upsertGoal(goal)
            refreshFromDisk()
            Toasts.shared.showDone("Goal saved")
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not save goal")
        }
    }

    func updateGoalProgress(id: UUID, currentValue: Double, status: GoalStatus? = nil) {
        guard let repository,
              var goal = snapshot.goals.first(where: { $0.id == id }) else {
            return
        }
        goal.currentValue = max(0, currentValue)
        if let status {
            goal.status = status
        } else if goal.progressMode == .target && goal.currentValue >= goal.targetValue {
            goal.status = .completed
        } else if goal.status == .completed && goal.currentValue < goal.targetValue {
            goal.status = .active
        }
        goal.updatedAt = .now

        do {
            try repository.upsertGoal(goal)
            refreshFromDisk()
            if goal.status == .completed {
                HapticsManager.notify(.success)
                Toasts.shared.showDone("\(goal.name) achieved")
            }
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not update goal")
        }
    }

    func setGoalStatus(id: UUID, status: GoalStatus) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.setGoalStatus(id: id, status: status)
            refreshFromDisk()
            if status == .completed {
                HapticsManager.notify(.success)
                Toasts.shared.showDone("Goal completed")
            }
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not update goal")
        }
    }

    func deleteGoal(id: UUID) {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.deleteGoal(id: id)
            refreshFromDisk()
            Toasts.shared.showDone("Goal deleted")
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem("Could not delete goal")
        }
    }

    func exportBackupData() throws -> Data {
        guard let repository else {
            throw RepositoryError.invalidData("Storage unavailable")
        }
        let backup = try repository.exportBackup()
        return try BackupCodec.encode(backup)
    }

    func importBackupData(_ data: Data) throws {
        guard let repository else {
            throw RepositoryError.invalidData("Storage unavailable")
        }
        let backup = try BackupCodec.decodeAndValidate(data)
        try repository.importBackup(backup, replaceExisting: true)
        refreshFromDisk()
        WidgetCenter.shared.reloadAllTimelines()
        Task { await syncReminders() }
        DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        Toasts.shared.showDone("Backup restored")
    }

    func triggerBackupNow() async {
        guard let repository else { return }
        await DataSyncManager.shared.performBackupNow(repository: repository, force: true)
    }

    func syncWithCloudIfEnabled() async {
        await DataSyncManager.shared.restoreFromCloudKitIfNeeded(into: self)
    }

    func eraseAllData() {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }
        do {
            try repository.eraseAllData()
            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            Toasts.shared.showDone("All data erased")
        } catch {
            Toasts.shared.showProblem("Could not erase data")
        }
    }

    func syncReminders() async {
        guard let repository else { return }
        await ReminderScheduler.shared.syncAll(snapshot: snapshot, repository: repository)
        refreshFromDisk()
    }

    #if DEBUG
    private static func sampleUUID(_ raw: String) -> UUID {
        UUID(uuidString: raw) ?? UUID()
    }

    func loadSampleRoutine() {
        guard let repository else {
            Toasts.shared.showProblem("Storage unavailable")
            return
        }

        let categories: [HabitCategory] = [
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555501"),
                name: "Health & Fitness",
                colorHex: "#279AF4",
                symbolName: "heart.fill",
                sortOrder: 0
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555502"),
                name: "Hydration & Care",
                colorHex: "#61C7FA",
                symbolName: "drop.fill",
                sortOrder: 1
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555503"),
                name: "Learning & Focus",
                colorHex: "#C56AF7",
                symbolName: "book.fill",
                sortOrder: 2
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555504"),
                name: "Daily Living",
                colorHex: "#5FAF9F",
                symbolName: "leaf.fill",
                sortOrder: 3
            )
        ]

        let healthCatId = categories[0].id
        let careCatId = categories[1].id
        let learningCatId = categories[2].id
        let livingCatId = categories[3].id

        let start = todayKey.addingDays(-90)

        struct SampleHabitSeed {
            let habit: Habit
            let scheduleType: ScheduleType
            let days: [Int]
            let intervalDays: Int?
            let weeklyTarget: Int?
            let todayValue: Double
            let reminder: Reminder?
        }

        let samples: [SampleHabitSeed] = [
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111101"),
                    name: "Morning workout",
                    categoryId: healthCatId,
                    trackingType: .duration,
                    targetValue: 45,
                    unit: "min",
                    colorHex: "#279AF4",
                    symbolName: "figure.run",
                    startDate: start,
                    status: .active,
                    sortOrder: 0,
                    pinnedForWidget: true
                ),
                scheduleType: .daily,
                days: Array(1...7),
                intervalDays: nil,
                weeklyTarget: nil,
                todayValue: 45,
                reminder: Reminder(
                    id: Self.sampleUUID("22222222-2222-2222-2222-222222222201"),
                    habitId: Self.sampleUUID("11111111-1111-1111-1111-111111111101"),
                    mode: .fixedTime,
                    reminderTime: "07:00",
                    enabled: true
                )
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111102"),
                    name: "Evening vitamins",
                    categoryId: careCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "1 dose",
                    colorHex: "#EC7A58",
                    symbolName: "pills.fill",
                    startDate: start,
                    status: .active,
                    sortOrder: 1,
                    pinnedForWidget: true
                ),
                scheduleType: .daily,
                days: Array(1...7),
                intervalDays: nil,
                weeklyTarget: nil,
                todayValue: 0,
                reminder: Reminder(
                    id: Self.sampleUUID("22222222-2222-2222-2222-222222222202"),
                    habitId: Self.sampleUUID("11111111-1111-1111-1111-111111111102"),
                    mode: .fixedTime,
                    reminderTime: "21:00",
                    enabled: true
                )
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111103"),
                    name: "Drink 3L water",
                    categoryId: careCatId,
                    trackingType: .numeric,
                    targetValue: 3.0,
                    unit: "L",
                    colorHex: "#61C7FA",
                    symbolName: "drop.fill",
                    startDate: start,
                    status: .active,
                    sortOrder: 2,
                    pinnedForWidget: true
                ),
                scheduleType: .daily,
                days: Array(1...7),
                intervalDays: nil,
                weeklyTarget: nil,
                todayValue: 1.5,
                reminder: Reminder(
                    id: Self.sampleUUID("22222222-2222-2222-2222-222222222203"),
                    habitId: Self.sampleUUID("11111111-1111-1111-1111-111111111103"),
                    mode: .interval,
                    reminderTime: nil,
                    intervalHours: nil,
                    intervalMinutes: 45,
                    windowStart: "09:00",
                    windowEnd: "21:00",
                    enabled: true
                )
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111104"),
                    name: "Japanese practice",
                    categoryId: learningCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "15 min",
                    colorHex: "#F3BF56",
                    symbolName: "character.book.closed.fill",
                    startDate: start,
                    status: .active,
                    sortOrder: 3,
                    pinnedForWidget: true
                ),
                scheduleType: .weekdays,
                days: [1, 3, 5],
                intervalDays: nil,
                weeklyTarget: nil,
                todayValue: 1,
                reminder: nil
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111105"),
                    name: "Stand up from desk",
                    categoryId: healthCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "Posture break",
                    colorHex: "#5FAF9F",
                    symbolName: "figure.walk",
                    startDate: start,
                    status: .active,
                    sortOrder: 4,
                    pinnedForWidget: false
                ),
                scheduleType: .weekdays,
                days: [1, 2, 3, 4, 5],
                intervalDays: nil,
                weeklyTarget: nil,
                todayValue: 0,
                reminder: Reminder(
                    id: Self.sampleUUID("22222222-2222-2222-2222-222222222205"),
                    habitId: Self.sampleUUID("11111111-1111-1111-1111-111111111105"),
                    mode: .interval,
                    reminderTime: nil,
                    intervalHours: nil,
                    intervalMinutes: 45,
                    windowStart: "09:30",
                    windowEnd: "18:30",
                    enabled: true
                )
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111106"),
                    name: "Deep clean & reset",
                    categoryId: livingCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "session",
                    colorHex: "#7CB0AA",
                    symbolName: "leaf.fill",
                    startDate: start,
                    status: .active,
                    sortOrder: 5,
                    pinnedForWidget: false
                ),
                scheduleType: .weeklyQuota,
                days: Array(1...7),
                intervalDays: nil,
                weeklyTarget: 3,
                todayValue: 0,
                reminder: nil
            ),
            SampleHabitSeed(
                habit: Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111107"),
                    name: "Strength mobility",
                    categoryId: healthCatId,
                    trackingType: .duration,
                    targetValue: 25,
                    unit: "min",
                    colorHex: "#6E7BF1",
                    symbolName: "dumbbell.fill",
                    startDate: start,
                    status: .paused,
                    sortOrder: 6,
                    pinnedForWidget: false
                ),
                scheduleType: .interval,
                days: Array(1...7),
                intervalDays: 2,
                weeklyTarget: nil,
                todayValue: 0,
                reminder: nil
            )
        ]

        do {
            let legacyAndSampleHabitNames = Set(samples.map(\.habit.name) + ["Evening walk", "Read a book"])
            for existing in snapshot.habits where existing.id.uuidString.hasPrefix("11111111-") || legacyAndSampleHabitNames.contains(existing.name) {
                try repository.deleteHabit(id: existing.id)
            }

            let sampleCategoryNames = Set(categories.map(\.name))
            for existing in snapshot.categories where existing.id.uuidString.hasPrefix("55555555-") || sampleCategoryNames.contains(existing.name) {
                try repository.deleteCategory(id: existing.id)
            }
            for category in categories {
                try repository.upsertCategory(category)
            }

            for item in samples {
                let schedule = HabitSchedule(
                    id: UUID(uuidString: item.habit.id.uuidString.replacingOccurrences(of: "11111111-", with: "33333333-")) ?? UUID(),
                    habitId: item.habit.id,
                    scheduleType: item.scheduleType,
                    daysOfWeek: item.days,
                    intervalDays: item.intervalDays,
                    weeklyTarget: item.weeklyTarget
                )
                try repository.upsertHabit(item.habit, schedule: schedule, reminder: item.reminder)

                for back in 1...90 {
                    let day = todayKey.addingDays(-back)
                    if ScheduleEngine.isScheduled(habit: item.habit, schedule: schedule, on: day) {
                        let seedIndex = back + item.habit.sortOrder
                        if seedIndex % 13 == 0 {
                            try repository.upsertLog(habitId: item.habit.id, date: day, value: 0, explicitStatus: .skipped)
                        } else if seedIndex % 7 == 0 {
                            continue
                        } else if item.habit.trackingType != .checkbox && seedIndex % 9 == 0 {
                            let partialValue = (item.habit.targetValue * 0.5 * 10).rounded() / 10
                            try repository.upsertLog(habitId: item.habit.id, date: day, value: partialValue)
                        } else {
                            try repository.upsertLog(habitId: item.habit.id, date: day, value: item.habit.targetValue)
                        }
                    }
                }
                if item.todayValue > 0 && ScheduleEngine.isScheduled(habit: item.habit, schedule: schedule, on: todayKey) {
                    try repository.upsertLog(habitId: item.habit.id, date: todayKey, value: item.todayValue)
                }
            }

            let sampleGoals: [Goal] = [
                Goal(
                    id: Self.sampleUUID("44444444-4444-4444-4444-444444444401"),
                    name: "30-Day Exercise Challenge",
                    symbolName: "figure.run",
                    colorHex: "#279AF4",
                    startDate: todayKey.addingDays(-10),
                    endDate: todayKey.addingDays(20),
                    progressMode: .timeline,
                    status: .active,
                    reminderEnabled: true,
                    reminderTime: "09:00",
                    sortOrder: 0
                ),
                Goal(
                    id: Self.sampleUUID("44444444-4444-4444-4444-444444444402"),
                    name: "Read 10 Books",
                    symbolName: "book.fill",
                    colorHex: "#C56AF7",
                    startDate: todayKey.addingDays(-25),
                    endDate: todayKey.addingDays(35),
                    progressMode: .target,
                    targetValue: 10,
                    currentValue: 4,
                    unit: "books",
                    status: .active,
                    reminderEnabled: true,
                    reminderTime: "20:00",
                    sortOrder: 1
                ),
                Goal(
                    id: Self.sampleUUID("44444444-4444-4444-4444-444444444403"),
                    name: "14-Day Early Rise Sprint",
                    symbolName: "sun.max.fill",
                    colorHex: "#F3BF56",
                    startDate: todayKey.addingDays(-11),
                    endDate: todayKey.addingDays(3),
                    progressMode: .timeline,
                    status: .active,
                    reminderEnabled: false,
                    reminderTime: nil,
                    sortOrder: 2
                ),
                Goal(
                    id: Self.sampleUUID("44444444-4444-4444-4444-444444444404"),
                    name: "21-Day Sugar Detox",
                    symbolName: "leaf.fill",
                    colorHex: "#5FAF9F",
                    startDate: todayKey.addingDays(-45),
                    endDate: todayKey.addingDays(-24),
                    progressMode: .timeline,
                    status: .completed,
                    reminderEnabled: false,
                    reminderTime: nil,
                    sortOrder: 3
                )
            ]

            let sampleGoalNames = Set(sampleGoals.map(\.name))
            for existing in snapshot.goals where existing.id.uuidString.hasPrefix("44444444-") || sampleGoalNames.contains(existing.name) {
                try repository.deleteGoal(id: existing.id)
            }
            for goal in sampleGoals {
                try repository.upsertGoal(goal)
            }

            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
            Task { await syncReminders() }
            Toasts.shared.showDone("Sample routine loaded")
        } catch {
            Toasts.shared.showProblem("Could not load sample routine")
        }
    }
    #endif
}
