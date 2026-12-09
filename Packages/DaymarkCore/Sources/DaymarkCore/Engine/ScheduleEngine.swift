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
}
