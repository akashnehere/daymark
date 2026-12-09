import Foundation

public enum ScheduleEngine {
    /// Returns whether `habit` is scheduled on `date`.
    /// - Parameter includeNonActive: Set `true` when evaluating historical ranges for paused/archived habits.
    public static func isScheduled(
        habit: Habit,
        schedule: HabitSchedule,
        on date: LocalDateKey,
        includeNonActive: Bool = false
    ) -> Bool {
        guard date >= habit.startDate else { return false }
        guard includeNonActive || habit.status == .active else { return false }

        switch schedule.scheduleType {
        case .daily:
            return true
        case .weekdays:
            return schedule.daysOfWeek.contains(date.isoWeekday)
        case .interval:
            let interval = max(2, schedule.intervalDays ?? 2)
            let diff = LocalDateKey.daysBetween(habit.startDate, date)
            return diff >= 0 && (diff % interval) == 0
        case .weeklyQuota:
            return true
        }
    }

    /// Returns the first scheduled `LocalDateKey` on or after `startDate` within `maxLookaheadDays`.
    public static func nextScheduledDate(
        for habit: Habit,
        schedule: HabitSchedule,
        from startDate: LocalDateKey,
        maxLookaheadDays: Int = 90
    ) -> LocalDateKey? {
        guard habit.status == .active, maxLookaheadDays >= 0 else { return nil }
        let searchStart = max(startDate, habit.startDate)
        for offset in 0...maxLookaheadDays {
            let candidate = searchStart.addingDays(offset)
            if isScheduled(habit: habit, schedule: schedule, on: candidate) {
                return candidate
            }
        }
        return nil
    }
}
