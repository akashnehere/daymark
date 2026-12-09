import DaymarkCore
import Foundation
@preconcurrency import UserNotifications

@MainActor
final class ReminderScheduler: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderScheduler()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    var onOpenHabit: ((UUID) -> Void)?
    var onOpenGoal: ((UUID) -> Void)?

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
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

    func syncAll(snapshot: DaymarkSnapshot, repository: HabitRepository) async {
        let center = UNUserNotificationCenter.current()

        // Cancel every previously scheduled DayMark habit and goal notification deterministically
        let pending = await center.pendingNotificationRequests()
        let existingIds = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("daymark.rem.") || $0.hasPrefix("daymark.goal.rem.") }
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

        let activeGoalReminders = snapshot.goals.filter {
            $0.status == .active && $0.reminderEnabled
        }

        guard !items.isEmpty || !activeGoalReminders.isEmpty else {
            for habit in snapshot.habits where snapshot.remindersByHabit[habit.id] != nil {
                try? repository.updateReminderNotificationIds(habitId: habit.id, notificationIds: [])
            }
            for goal in snapshot.goals where !goal.notificationIds.isEmpty {
                try? repository.updateGoalNotificationIds(goalId: goal.id, notificationIds: [])
            }
            return
        }

        let authorized = await requestAuthorizationIfNeeded()
        guard authorized else {
            for item in items {
                try? repository.updateReminderNotificationIds(habitId: item.habit.id, notificationIds: [])
            }
            for goal in snapshot.goals where !goal.notificationIds.isEmpty {
                try? repository.updateGoalNotificationIds(goalId: goal.id, notificationIds: [])
            }
            return
        }

        let specs = ReminderTriggerPlanner.planTriggers(for: items, goals: snapshot.goals)
        var idsByHabit: [UUID: [String]] = [:]
        var idsByGoal: [UUID: [String]] = [:]

        for spec in specs {
            let content = UNMutableNotificationContent()
            content.title = spec.title
            content.body = spec.body
            content.sound = .default
            content.threadIdentifier = spec.habitId.uuidString
            content.userInfo = spec.isGoal
                ? ["goalId": spec.habitId.uuidString]
                : ["habitId": spec.habitId.uuidString]

            var dateComponents = DateComponents()
            dateComponents.hour = spec.hour
            dateComponents.minute = spec.minute
            if let weekday = spec.foundationWeekday {
                dateComponents.weekday = weekday
            }

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(identifier: spec.identifier, content: content, trigger: trigger)

            do {
                try await center.add(request)
                if spec.isGoal {
                    idsByGoal[spec.habitId, default: []].append(spec.identifier)
                } else {
                    idsByHabit[spec.habitId, default: []].append(spec.identifier)
                }
            } catch {
                // Keep syncing remaining slots even if a single request fails
            }
        }

        for habit in snapshot.habits where snapshot.remindersByHabit[habit.id] != nil {
            let scheduledIds = idsByHabit[habit.id] ?? []
            try? repository.updateReminderNotificationIds(habitId: habit.id, notificationIds: scheduledIds)
        }
        for goal in snapshot.goals {
            let scheduledIds = idsByGoal[goal.id] ?? []
            if goal.notificationIds != scheduledIds {
                try? repository.updateGoalNotificationIds(goalId: goal.id, notificationIds: scheduledIds)
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let rawId = userInfo["goalId"] as? String, let uuid = UUID(uuidString: rawId) {
            Task { @MainActor in
                ReminderScheduler.shared.onOpenGoal?(uuid)
            }
        } else if let rawId = userInfo["habitId"] as? String, let uuid = UUID(uuidString: rawId) {
            Task { @MainActor in
                ReminderScheduler.shared.onOpenHabit?(uuid)
            }
        }
        completionHandler()
    }
}
