import CoreFoundation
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
    private let darwinObserverRegistered: Bool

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
        self.darwinObserverRegistered = (repository == nil)

        if darwinObserverRegistered {
            registerDarwinDatabaseObserver()
        }
    }

    deinit {
        if darwinObserverRegistered {
            let center = CFNotificationCenterGetDarwinNotifyCenter()
            let name = CFNotificationName(AppGroupConfig.databaseChangedDarwinNotification as CFString)
            CFNotificationCenterRemoveObserver(
                center,
                Unmanaged.passUnretained(self).toOpaque(),
                name,
                nil
            )
        }
    }

    private func registerDarwinDatabaseObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(AppGroupConfig.databaseChangedDarwinNotification as CFString)
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, rawObserver, _, _, _ in
                guard let rawObserver else { return }
                let store = Unmanaged<DaymarkStore>.fromOpaque(rawObserver).takeUnretainedValue()
                Task { @MainActor in
                    store.refreshFromDisk()
                }
            },
            name.rawValue,
            nil,
            .deliverImmediately
        )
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
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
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
                Toasts.shared.showDone(String(localized: "All habits completed today"))
            }
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not save habit"))
        }
    }

    func updateProgress(habitId: UUID, on date: LocalDateKey, value: Double, status: LogStatus?) {
        guard let repository else {
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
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
                Toasts.shared.showDone(String(localized: "\(habit.name) completed"))
            }
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not update progress"))
        }
    }

    func saveHabit(_ habit: Habit, schedule: HabitSchedule, reminder: Reminder? = nil) {
        guard let repository else {
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
            return
        }
        do {
            try repository.upsertHabit(habit, schedule: schedule, reminder: reminder)
            refreshFromDisk()
            Toasts.shared.showDone(String(localized: "Habit saved"))
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminder(for: habit.id) }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not save habit"))
        }
    }

    func setHabitStatus(id: UUID, status: HabitStatus) {
        guard let repository else {
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
            return
        }
        do {
            try repository.setHabitStatus(id: id, status: status)
            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminder(for: id) }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not update habit"))
        }
    }

    func deleteHabit(id: UUID) {
        guard let repository else {
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
            return
        }
        do {
            try repository.deleteHabit(id: id)
            refreshFromDisk()
            Toasts.shared.showDone(String(localized: "Habit deleted"))
            WidgetCenter.shared.reloadAllTimelines()
            Task { await ReminderScheduler.shared.clearNotifications(forHabitId: id) }
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not delete habit"))
        }
    }

    func exportBackupData() throws -> Data {
        guard let repository else {
            throw RepositoryError.invalidData(String(localized: "Storage unavailable"))
        }
        let backup = try repository.exportBackup()
        return try BackupCodec.encode(backup)
    }

    func importBackupData(_ data: Data) throws {
        guard let repository else {
            throw RepositoryError.invalidData(String(localized: "Storage unavailable"))
        }
        let backup = try BackupCodec.decodeAndValidate(data)
        try repository.importBackup(backup, replaceExisting: true)
        refreshFromDisk()
        WidgetCenter.shared.reloadAllTimelines()
        Task { await syncReminders() }
        DataSyncManager.shared.scheduleAutoBackup(repository: repository)
        Toasts.shared.showDone(String(localized: "Backup restored"))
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
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
            return
        }
        do {
            try repository.eraseAllData()
            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            Task { await syncReminders() }
            Toasts.shared.showDone(String(localized: "All data erased"))
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not erase data"))
        }
    }

    func syncReminders() async {
        guard let repository else { return }
        await ReminderScheduler.shared.syncAll(snapshot: snapshot, repository: repository)
        refreshFromDisk()
    }

    func syncReminder(for habitId: UUID) async {
        guard let repository else { return }
        await ReminderScheduler.shared.syncHabit(habitId, snapshot: snapshot, repository: repository)
        refreshFromDisk()
    }

    #if DEBUG
    private static func sampleUUID(_ raw: String) -> UUID {
        UUID(uuidString: raw) ?? UUID()
    }

    func loadSampleRoutine() {
        guard let repository else {
            Toasts.shared.showProblem(String(localized: "Storage unavailable"))
            return
        }

        let categories: [HabitCategory] = [
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555501"),
                name: String(localized: "Health & Fitness"),
                colorHex: "#279AF4",
                symbolName: "heart.fill",
                sortOrder: 0
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555502"),
                name: String(localized: "Hydration & Care"),
                colorHex: "#61C7FA",
                symbolName: "drop.fill",
                sortOrder: 1
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555503"),
                name: String(localized: "Learning & Focus"),
                colorHex: "#C56AF7",
                symbolName: "book.fill",
                sortOrder: 2
            ),
            HabitCategory(
                id: Self.sampleUUID("55555555-5555-5555-5555-555555555504"),
                name: String(localized: "Daily Living"),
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
                    name: String(localized: "Morning workout"),
                    categoryId: healthCatId,
                    trackingType: .duration,
                    targetValue: 45,
                    unit: String(localized: "min"),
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
                    name: String(localized: "Evening vitamins"),
                    categoryId: careCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: String(localized: "1 dose"),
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
                    name: String(localized: "Drink 3L water"),
                    categoryId: careCatId,
                    trackingType: .numeric,
                    targetValue: 3.0,
                    unit: String(localized: "L"),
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
                    name: String(localized: "Japanese practice"),
                    categoryId: learningCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: String(localized: "15 min"),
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
                    name: String(localized: "Stand up from desk"),
                    categoryId: healthCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: String(localized: "Posture break"),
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
                    name: String(localized: "Deep clean & reset"),
                    categoryId: livingCatId,
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: String(localized: "session"),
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
                    name: String(localized: "Strength mobility"),
                    categoryId: healthCatId,
                    trackingType: .duration,
                    targetValue: 25,
                    unit: String(localized: "min"),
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

            refreshFromDisk()
            WidgetCenter.shared.reloadAllTimelines()
            DataSyncManager.shared.scheduleAutoBackup(repository: repository)
            Task { await syncReminders() }
            Toasts.shared.showDone(String(localized: "Sample routine loaded"))
        } catch {
            Toasts.shared.showProblem(String(localized: "Could not load sample routine"))
        }
    }
    #endif
}
