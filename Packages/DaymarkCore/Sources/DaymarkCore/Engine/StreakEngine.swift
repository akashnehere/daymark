import Foundation

public enum StreakUnit: String, Codable, Equatable, Sendable {
    case days
    case weeks
}

public struct HabitStreakSummary: Equatable, Sendable {
    public let currentStreak: Int
    public let longestStreak: Int
    public let totalCompletedDays: Int
    public let unit: StreakUnit

    public init(
        currentStreak: Int,
        longestStreak: Int,
        totalCompletedDays: Int,
        unit: StreakUnit = .days
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.totalCompletedDays = totalCompletedDays
        self.unit = unit
    }
}

public enum StreakEngine {
    public static func summarize(
        habit: Habit,
        schedule: HabitSchedule,
        logsByDate: [LocalDateKey: HabitLog],
        today: LocalDateKey,
        firstWeekday: Int = 2
    ) -> HabitStreakSummary {
        guard today >= habit.startDate else {
            return HabitStreakSummary(
                currentStreak: 0,
                longestStreak: 0,
                totalCompletedDays: 0,
                unit: schedule.scheduleType == .weeklyQuota ? .weeks : .days
            )
        }

        let totalCompleted = logsByDate.reduce(into: 0) { count, pair in
            let (date, log) = pair
            if date >= habit.startDate && date <= today && log.isCompleted(for: habit) {
                count += 1
            }
        }

        if schedule.scheduleType == .weeklyQuota {
            return summarizeWeeklyQuota(
                habit: habit,
                weeklyTarget: max(1, schedule.weeklyTarget ?? 3),
                logsByDate: logsByDate,
                today: today,
                firstWeekday: firstWeekday,
                totalCompleted: totalCompleted
            )
        }

        // Longest streak (forward scan from startDate to today)
        var longest = 0
        var running = 0
        var cursor = habit.startDate
        while cursor <= today {
            if ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: cursor, includeNonActive: true) {
                if let log = logsByDate[cursor] {
                    if log.status == .skipped {
                        // Neutral: preserves running streak without incrementing
                    } else if log.isCompleted(for: habit) {
                        running += 1
                        if running > longest { longest = running }
                    } else {
                        running = 0
                    }
                } else {
                    // Today not yet completed doesn't reset longest, and future isn't scanned
                    if cursor < today {
                        running = 0
                    }
                }
            }
            cursor = cursor.addingDays(1)
        }

        // Current streak (backward walk from today)
        var current = 0
        var backCursor = today

        if ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: today, includeNonActive: true) {
            if let todayLog = logsByDate[today], todayLog.isCompleted(for: habit) {
                current += 1
            }
            backCursor = today.addingDays(-1)
        }

        while backCursor >= habit.startDate {
            if ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: backCursor, includeNonActive: true) {
                if let log = logsByDate[backCursor] {
                    if log.status == .skipped {
                        backCursor = backCursor.addingDays(-1)
                        continue
                    } else if log.isCompleted(for: habit) {
                        current += 1
                    } else {
                        break
                    }
                } else {
                    break
                }
            }
            backCursor = backCursor.addingDays(-1)
        }

        return HabitStreakSummary(
            currentStreak: current,
            longestStreak: max(longest, current),
            totalCompletedDays: totalCompleted,
            unit: .days
        )
    }

    private static func summarizeWeeklyQuota(
        habit: Habit,
        weeklyTarget: Int,
        logsByDate: [LocalDateKey: HabitLog],
        today: LocalDateKey,
        firstWeekday: Int,
        totalCompleted: Int
    ) -> HabitStreakSummary {
        let firstWeekStart = habit.startDate.startOfWeek(firstWeekday: firstWeekday)
        let currentWeekStart = today.startOfWeek(firstWeekday: firstWeekday)

        var weekCompletions: [LocalDateKey: Int] = [:]
        var cursor = firstWeekStart
        while cursor <= currentWeekStart {
            var count = 0
            for offset in 0..<7 {
                let day = cursor.addingDays(offset)
                if day >= habit.startDate && day <= today, logsByDate[day]?.isCompleted(for: habit) == true {
                    count += 1
                }
            }
            weekCompletions[cursor] = count
            cursor = cursor.addingDays(7)
        }

        var longest = 0
        var running = 0
        var weekCursor = firstWeekStart
        while weekCursor <= currentWeekStart {
            let met = (weekCompletions[weekCursor] ?? 0) >= weeklyTarget
            if met {
                running += 1
                if running > longest { longest = running }
            } else if weekCursor < currentWeekStart {
                running = 0
            }
            weekCursor = weekCursor.addingDays(7)
        }

        var current = 0
        var backWeek = currentWeekStart
        if (weekCompletions[currentWeekStart] ?? 0) >= weeklyTarget {
            current += 1
        }
        backWeek = currentWeekStart.addingDays(-7)

        while backWeek >= firstWeekStart {
            if (weekCompletions[backWeek] ?? 0) >= weeklyTarget {
                current += 1
                backWeek = backWeek.addingDays(-7)
            } else {
                break
            }
        }

        return HabitStreakSummary(
            currentStreak: current,
            longestStreak: max(longest, current),
            totalCompletedDays: totalCompleted,
            unit: .weeks
        )
    }
}
