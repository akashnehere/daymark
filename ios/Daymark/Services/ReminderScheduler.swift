import DaymarkCore
import Foundation
@preconcurrency import UserNotifications
import WidgetKit

@MainActor
final class ReminderScheduler: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderScheduler()

    enum Category {
        static let checkbox = "daymark.habit.checkbox"
        static let measure = "daymark.habit.measure"
    }

    enum Action {
        static let logDefault = "daymark.action.log_default"
        static let recordCustom = "daymark.action.record_custom"
        static let markComplete = "daymark.action.mark_complete"
        static let skipToday = "daymark.action.skip_today"
    }

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    var onOpenHabit: ((UUID) -> Void)? {
        didSet {
            if let pending = pendingOpenHabitId, let handler = onOpenHabit {
                pendingOpenHabitId = nil
                handler(pending)
            }
        }
    }
    var onDidMutateFromNotification: (() -> Void)?
    private var pendingOpenHabitId: UUID?

    private override init() {
        super.init()
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        registerCategories(on: center)
    }

    func registerCategories(on center: UNUserNotificationCenter = .current()) {
        let logDefaultAction = UNNotificationAction(
            identifier: Action.logDefault,
            title: String(localized: "Add Default"),
            options: []
        )
        let recordCustomAction = UNTextInputNotificationAction(
            identifier: Action.recordCustom,
            title: String(localized: "Record Value"),
            options: [],
            textInputButtonTitle: String(localized: "Record"),
            textInputPlaceholder: String(localized: "Add amount (e.g. 0.5)")
        )
        let markCompleteAction = UNNotificationAction(
            identifier: Action.markComplete,
            title: String(localized: "Mark Completed"),
            options: []
        )
        let skipTodayAction = UNNotificationAction(
            identifier: Action.skipToday,
            title: String(localized: "Skip Today"),
            options: []
        )

        let checkboxCategory = UNNotificationCategory(
            identifier: Category.checkbox,
            actions: [markCompleteAction, skipTodayAction],
            intentIdentifiers: [],
            options: []
        )
        let measureCategory = UNNotificationCategory(
            identifier: Category.measure,
            actions: [logDefaultAction, recordCustomAction, markCompleteAction, skipTodayAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([checkboxCategory, measureCategory])
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            await refreshAuthorizationStatus()
            return granted
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    /// Rebuilds every active reminder deterministically.
    func syncAll(snapshot: DaymarkSnapshot, repository: HabitRepository) async {
        let center = UNUserNotificationCenter.current()
        registerCategories(on: center)

        let pending = await center.pendingNotificationRequests()
        let existingIds = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("daymark.rem.") }
        if !existingIds.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: existingIds)
        }

        let items: [(habit: Habit, schedule: HabitSchedule, reminder: Reminder)] = snapshot.habits.compactMap { habit in
            guard let reminder = snapshot.remindersByHabit[habit.id], reminder.enabled else {
                return nil
            }
            let schedule = snapshot.schedulesByHabit[habit.id] ?? HabitSchedule(habitId: habit.id)
            return (habit, schedule, reminder)
        }

        guard !items.isEmpty else {
            for habit in snapshot.habits where snapshot.remindersByHabit[habit.id] != nil {
                try? repository.updateReminderNotificationIds(habitId: habit.id, notificationIds: [])
            }
            return
        }

        let authorized = await requestAuthorizationIfNeeded()
        guard authorized else {
            for item in items {
                try? repository.updateReminderNotificationIds(habitId: item.habit.id, notificationIds: [])
            }
            return
        }

        let habitsById = Dictionary(uniqueKeysWithValues: snapshot.habits.map { ($0.id, $0) })
        let specs = ReminderTriggerPlanner.planTriggers(for: items)
        var idsByHabit: [UUID: [String]] = [:]

        for spec in specs {
            guard let habit = habitsById[spec.habitId] else { continue }
            let request = makeNotificationRequest(for: spec, habit: habit)
            do {
                try await center.add(request)
                idsByHabit[spec.habitId, default: []].append(spec.identifier)
            } catch {
                // Keep scheduling remaining slots even if one fails.
            }
        }

        for habit in snapshot.habits where snapshot.remindersByHabit[habit.id] != nil {
            let scheduledIds = idsByHabit[habit.id] ?? []
            try? repository.updateReminderNotificationIds(habitId: habit.id, notificationIds: scheduledIds)
        }
    }

    /// Clears only notifications belonging to `habitId` (both pending and delivered) and reschedules it if active.
    func syncHabit(_ habitId: UUID, snapshot: DaymarkSnapshot, repository: HabitRepository) async {
        let center = UNUserNotificationCenter.current()
        registerCategories(on: center)
        await clearNotifications(forHabitId: habitId, center: center)

        guard let habit = snapshot.habits.first(where: { $0.id == habitId }),
              habit.status == .active,
              let reminder = snapshot.remindersByHabit[habitId],
              reminder.enabled else {
            if snapshot.remindersByHabit[habitId] != nil {
                try? repository.updateReminderNotificationIds(habitId: habitId, notificationIds: [])
            }
            return
        }

        let authorized = await requestAuthorizationIfNeeded()
        guard authorized else {
            try? repository.updateReminderNotificationIds(habitId: habitId, notificationIds: [])
            return
        }

        let existingPendingCount = await center.pendingNotificationRequests().count
        let remainingCapacity = max(0, ReminderTriggerPlanner.defaultMaxPendingSlots - existingPendingCount)
        let schedule = snapshot.schedulesByHabit[habitId] ?? HabitSchedule(habitId: habitId)
        let specs = ReminderTriggerPlanner.planTriggers(
            for: [(habit, schedule, reminder)],
            maxTotalSlots: remainingCapacity
        )

        var scheduledIds: [String] = []
        for spec in specs {
            let request = makeNotificationRequest(for: spec, habit: habit)
            do {
                try await center.add(request)
                scheduledIds.append(spec.identifier)
            } catch {
                // Continue adding remaining slots.
            }
        }
        try? repository.updateReminderNotificationIds(habitId: habitId, notificationIds: scheduledIds)
    }

    /// Removes only pending & delivered notifications belonging to `habitId`, preserving all other habits.
    func clearNotifications(forHabitId habitId: UUID, center: UNUserNotificationCenter = .current()) async {
        let prefix = "daymark.rem.\(habitId.uuidString)."

        let pending = await center.pendingNotificationRequests()
        let matchingPending = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        if !matchingPending.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: matchingPending)
        }

        await clearDeliveredNotifications(forHabitId: habitId, excludingIdentifier: nil, center: center)
    }

    private func clearDeliveredNotifications(
        forHabitId habitId: UUID,
        excludingIdentifier: String?,
        center: UNUserNotificationCenter = .current()
    ) async {
        let prefix = "daymark.rem.\(habitId.uuidString)."
        let thread = habitId.uuidString
        let delivered = await center.deliveredNotifications()
        let matching = delivered
            .map(\.request)
            .filter { req in
                guard req.identifier != excludingIdentifier else { return false }
                return req.identifier.hasPrefix(prefix) || req.content.threadIdentifier == thread
            }
            .map(\.identifier)
        if !matching.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: matching)
        }
    }

    private func makeNotificationRequest(for spec: ReminderTriggerSpec, habit: Habit) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = spec.title
        content.body = localizedBody(for: habit)
        content.sound = .default
        content.threadIdentifier = spec.habitId.uuidString
        content.categoryIdentifier = habit.trackingType == .checkbox ? Category.checkbox : Category.measure
        content.interruptionLevel = spec.isTimeSensitive ? .timeSensitive : .active
        content.relevanceScore = spec.isTimeSensitive ? 1.0 : 0.5
        content.userInfo = [
            "habitId": spec.habitId.uuidString,
            "defaultIncrement": habit.resolvedDefaultIncrement
        ]

        var dateComponents = DateComponents()
        dateComponents.hour = spec.hour
        dateComponents.minute = spec.minute
        if let weekday = spec.foundationWeekday {
            dateComponents.weekday = weekday
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        return UNNotificationRequest(identifier: spec.identifier, content: content, trigger: trigger)
    }

    private func localizedBody(for habit: Habit) -> String {
        switch habit.trackingType {
        case .checkbox:
            return habit.unit.isEmpty
                ? String(localized: "Time for your daily check-in.")
                : String(localized: "Goal: \(habit.unit)")
        case .numeric, .duration:
            let target = L10n.formatNumber(habit.targetValue, maxFractionDigits: 2)
            let step = L10n.formatNumber(habit.resolvedDefaultIncrement, maxFractionDigits: 2)
            let unitSuffix = habit.unit.isEmpty ? "" : " \(habit.unit)"
            return String(localized: "Target: \(target)\(unitSuffix) · Default: +\(step)\(unitSuffix)")
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let habitIdString = notification.request.content.userInfo["habitId"] as? String
        let currentIdentifier = notification.request.identifier
        if let habitIdString, let uuid = UUID(uuidString: habitIdString) {
            Task { @MainActor in
                // Keep only the newest alert for this habit in Notification Center.
                await ReminderScheduler.shared.clearDeliveredNotifications(
                    forHabitId: uuid,
                    excludingIdentifier: currentIdentifier,
                    center: center
                )
            }
        }
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let actionId = response.actionIdentifier
        let inputText = (response as? UNTextInputNotificationResponse)?.userText

        guard let rawId = userInfo["habitId"] as? String,
              let habitId = UUID(uuidString: rawId) else {
            completionHandler()
            return
        }

        nonisolated(unsafe) let finish = completionHandler
        switch actionId {
        case Action.markComplete, Action.logDefault, Action.recordCustom, Action.skipToday:
            Task { @MainActor in
                await ReminderScheduler.shared.performBackgroundAction(
                    actionId,
                    forHabitId: habitId,
                    inputText: inputText
                )
                finish()
            }
        case UNNotificationDefaultActionIdentifier:
            Task { @MainActor in
                await ReminderScheduler.shared.clearDeliveredNotifications(
                    forHabitId: habitId,
                    excludingIdentifier: nil,
                    center: center
                )
                ReminderScheduler.shared.routeOpenHabit(habitId)
                finish()
            }
        default:
            finish()
        }
    }

    private func routeOpenHabit(_ habitId: UUID) {
        if let handler = onOpenHabit {
            handler(habitId)
        } else {
            pendingOpenHabitId = habitId
        }
    }

    private func performBackgroundAction(
        _ actionId: String,
        forHabitId habitId: UUID,
        inputText: String? = nil
    ) async {
        guard let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()) else {
            return
        }

        let quickAction: HabitQuickRecordAction?
        switch actionId {
        case Action.markComplete:
            quickAction = .markComplete
        case Action.logDefault:
            quickAction = .addDefault
        case Action.recordCustom:
            if let text = inputText, let parsed = HabitQuickRecorder.parsePositiveAmount(text) {
                quickAction = .addAmount(parsed)
            } else {
                quickAction = nil
            }
        case Action.skipToday:
            quickAction = .skipToday
        default:
            quickAction = nil
        }

        if let quickAction {
            _ = try? HabitQuickRecorder.perform(quickAction, habitId: habitId, repository: repo)
        }

        await clearDeliveredNotifications(forHabitId: habitId, excludingIdentifier: nil)
        WidgetCenter.shared.reloadAllTimelines()
        DataSyncManager.shared.scheduleAutoBackup(repository: repo)
        onDidMutateFromNotification?()
    }
}
