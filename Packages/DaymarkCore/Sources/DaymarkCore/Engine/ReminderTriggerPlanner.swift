import Foundation

public struct ReminderTriggerSpec: Equatable, Sendable {
    public let identifier: String
    public let habitId: UUID
    public let isGoal: Bool
    public let title: String
    public let body: String
    public let hour: Int
    public let minute: Int
    /// Foundation weekday (`1` = Sunday ... `7` = Saturday), or `nil` for daily repeat.
    public let foundationWeekday: Int?

    public init(
        identifier: String,
        habitId: UUID,
        isGoal: Bool = false,
        title: String,
        body: String,
        hour: Int,
        minute: Int,
        foundationWeekday: Int?
    ) {
        self.identifier = identifier
        self.habitId = habitId
        self.isGoal = isGoal
        self.title = title
        self.body = body
        self.hour = hour
        self.minute = minute
        self.foundationWeekday = foundationWeekday
    }
}

public enum ReminderTriggerPlanner {
    /// iOS caps pending local notifications per app at 64; keep headroom for safety.
    public static let defaultMaxPendingSlots = 60

    public static func planTriggers(
        for items: [(habit: Habit, schedule: HabitSchedule, reminder: Reminder)],
        goals: [Goal] = [],
        referenceDate: LocalDateKey = LocalDateKey(),
        maxTotalSlots: Int = defaultMaxPendingSlots
    ) -> [ReminderTriggerSpec] {
        var planned: [ReminderTriggerSpec] = []

        for goal in goals {
            guard goal.status == .active,
                  goal.reminderEnabled,
                  referenceDate <= goal.endDate else {
                continue
            }
            guard planned.count < maxTotalSlots else { break }

            let hm = parseHourMinute(goal.reminderTime ?? "09:00") ?? (9, 0)
            let daysLeft = goal.daysRemaining(from: referenceDate)
            let bodyText: String
            if daysLeft == 0 {
                bodyText = "Goal target date is today."
            } else if daysLeft == 1 {
                bodyText = "1 day remaining for your goal."
            } else {
                bodyText = "\(daysLeft) days remaining for your goal."
            }

            planned.append(
                ReminderTriggerSpec(
                    identifier: "daymark.goal.rem.\(goal.id.uuidString).daily",
                    habitId: goal.id,
                    isGoal: true,
                    title: goal.name,
                    body: bodyText,
                    hour: hm.hour,
                    minute: hm.minute,
                    foundationWeekday: nil
                )
            )
        }

        for (habit, schedule, reminder) in items {
            guard habit.status == .active, reminder.enabled else { continue }
            guard planned.count < maxTotalSlots else { break }

            let bodyText = notificationBody(for: habit)
            let specsForHabit: [ReminderTriggerSpec]

            switch reminder.mode {
            case .fixedTime:
                let hm = parseHourMinute(reminder.reminderTime ?? "08:00") ?? (8, 0)
                if schedule.scheduleType == .weekdays && !schedule.daysOfWeek.isEmpty {
                    specsForHabit = schedule.daysOfWeek.sorted().enumerated().map { idx, isoDay in
                        let foundationDay = (isoDay % 7) + 1
                        return ReminderTriggerSpec(
                            identifier: "daymark.rem.\(habit.id.uuidString).w\(isoDay).\(idx)",
                            habitId: habit.id,
                            title: habit.name,
                            body: bodyText,
                            hour: hm.hour,
                            minute: hm.minute,
                            foundationWeekday: foundationDay
                        )
                    }
                } else {
                    specsForHabit = [
                        ReminderTriggerSpec(
                            identifier: "daymark.rem.\(habit.id.uuidString).daily",
                            habitId: habit.id,
                            title: habit.name,
                            body: bodyText,
                            hour: hm.hour,
                            minute: hm.minute,
                            foundationWeekday: nil
                        )
                    ]
                }

            case .interval:
                let slots = intervalSlots(
                    windowStart: reminder.windowStart ?? "08:00",
                    windowEnd: reminder.windowEnd ?? "20:00",
                    intervalMinutes: reminder.resolvedIntervalMinutes
                )
                specsForHabit = slots.enumerated().map { idx, hm in
                    ReminderTriggerSpec(
                        identifier: "daymark.rem.\(habit.id.uuidString).int.\(idx)",
                        habitId: habit.id,
                        title: habit.name,
                        body: bodyText,
                        hour: hm.hour,
                        minute: hm.minute,
                        foundationWeekday: nil
                    )
                }
            }

            for spec in specsForHabit {
                guard planned.count < maxTotalSlots else { break }
                planned.append(spec)
            }
        }

        return planned
    }

    public static func intervalSlots(
        windowStart: String,
        windowEnd: String,
        intervalMinutes: Int
    ) -> [(hour: Int, minute: Int)] {
        let startHM = parseHourMinute(windowStart) ?? (8, 0)
        let endHM = parseHourMinute(windowEnd) ?? (20, 0)
        let startTotal = startHM.hour * 60 + startHM.minute
        let endTotal = endHM.hour * 60 + endHM.minute
        let stepMinutes = max(5, min(720, intervalMinutes))

        guard startTotal <= endTotal else { return [] }

        var slots: [(hour: Int, minute: Int)] = []
        var cursor = startTotal
        while cursor <= endTotal {
            slots.append((cursor / 60, cursor % 60))
            cursor += stepMinutes
        }
        return slots
    }

    public static func formatInterval(minutes: Int) -> String {
        let clamped = max(5, minutes)
        let hours = clamped / 60
        let mins = clamped % 60
        if hours == 0 {
            return "\(mins)m"
        }
        if mins == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(mins)m"
    }

    public static func parseHourMinute(_ raw: String) -> (hour: Int, minute: Int)? {
        let parts = raw.split(separator: ":")
        guard parts.count == 2,
              let h = Int(parts[0]), (0...23).contains(h),
              let m = Int(parts[1]), (0...59).contains(m) else {
            return nil
        }
        return (h, m)
    }

    private static func notificationBody(for habit: Habit) -> String {
        switch habit.trackingType {
        case .checkbox:
            return habit.unit.isEmpty ? "Time for your daily check-in." : "Goal: \(habit.unit)"
        case .numeric, .duration:
            let target = habit.targetValue.rounded() == habit.targetValue
                ? String(Int(habit.targetValue))
                : String(format: "%.1f", habit.targetValue)
            return "Target: \(target) \(habit.unit)".trimmingCharacters(in: .whitespaces)
        }
    }
}
