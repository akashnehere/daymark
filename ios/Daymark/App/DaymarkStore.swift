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
        let start = todayKey.addingDays(-21)
        let samples: [(habit: Habit, schedule: ScheduleType, days: [Int], todayVal: Double, reminder: Reminder?)] = [
            (
                Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111101"),
                    name: "Morning workout",
                    trackingType: .duration,
                    targetValue: 45,
                    unit: "min",
                    colorHex: "#279AF4",
                    symbolName: "figure.run",
                    startDate: start,
                    sortOrder: 0,
                    pinnedForWidget: true
                ),
                .daily, Array(1...7), 45, nil
            ),
            (
                Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111102"),
                    name: "Read a book",
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "20 min",
                    colorHex: "#C56AF7",
                    symbolName: "book.fill",
                    startDate: start,
                    sortOrder: 1,
                    pinnedForWidget: true
                ),
                .daily, Array(1...7), 1, nil
            ),
            (
                Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111103"),
                    name: "Japanese practice",
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "15 min",
                    colorHex: "#F3BF56",
                    symbolName: "character.book.closed.fill",
                    startDate: start,
                    sortOrder: 2,
                    pinnedForWidget: true
                ),
                .weekdays, [1, 2, 3, 4, 5], 1, nil
            ),
            (
                Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111104"),
                    name: "Drink 3L water",
                    trackingType: .numeric,
                    targetValue: 3.0,
                    unit: "L",
                    colorHex: "#61C7FA",
                    symbolName: "drop.fill",
                    startDate: start,
                    sortOrder: 3,
                    pinnedForWidget: true
                ),
                .daily,
                Array(1...7),
                1.5,
                Reminder(
                    id: Self.sampleUUID("22222222-2222-2222-2222-222222222204"),
                    habitId: Self.sampleUUID("11111111-1111-1111-1111-111111111104"),
                    mode: .interval,
                    reminderTime: nil,
                    intervalHours: nil,
                    intervalMinutes: 45,
                    windowStart: "09:00",
                    windowEnd: "21:00",
                    enabled: true
                )
            ),
            (
                Habit(
                    id: Self.sampleUUID("11111111-1111-1111-1111-111111111105"),
                    name: "Stand up from desk",
                    trackingType: .checkbox,
                    targetValue: 1,
                    unit: "Posture break",
                    colorHex: "#5FAF9F",
                    symbolName: "figure.walk",
                    startDate: start,
                    sortOrder: 4,
                    pinnedForWidget: false
                ),
                .weekdays,
                [1, 2, 3, 4, 5],
                0,
                Reminder(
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
            )
        ]

        do {
            // Remove any earlier random-UUID sample duplicates by matching sample names before seeding.
            let sampleNames = Set(samples.map(\.habit.name) + ["Evening walk"])
            for existing in snapshot.habits where sampleNames.contains(existing.name) {
                try repository.deleteHabit(id: existing.id)
            }

            for item in samples {
                let schedule = HabitSchedule(
                    id: UUID(uuidString: item.habit.id.uuidString.replacingOccurrences(of: "11111111-", with: "33333333-")) ?? UUID(),
                    habitId: item.habit.id,
                    scheduleType: item.schedule,
                    daysOfWeek: item.days
                )
                try repository.upsertHabit(item.habit, schedule: schedule, reminder: item.reminder)

                for back in 1...18 {
                    let day = todayKey.addingDays(-back)
                    if ScheduleEngine.isScheduled(habit: item.habit, schedule: schedule, on: day) {
                        let deterministicGap = (back + item.habit.sortOrder) % 6 == 0
                        if !deterministicGap {
                            try repository.upsertLog(habitId: item.habit.id, date: day, value: item.habit.targetValue)
                        }
                    }
                }
                if item.todayVal > 0 {
                    try repository.upsertLog(habitId: item.habit.id, date: todayKey, value: item.todayVal)
                }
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
