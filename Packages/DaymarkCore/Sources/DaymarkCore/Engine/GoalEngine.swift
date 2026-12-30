import Foundation

public enum GoalScheduleEngine {
    /// Returns whether `goal` spans `date` (`startDate <= date <= endDate`) and, for `.dailyChecklist`
    /// goals, matches its configured `scheduleType` / `daysOfWeek` / `intervalDays`.
    public static func isScheduled(
        goal: Goal,
        on date: LocalDateKey,
        includeNonActive: Bool = false
    ) -> Bool {
        guard includeNonActive || goal.status == .active else { return false }

        switch goal.trackingType {
        case .milestones:
            return date >= goal.startDate && date <= goal.endDate
        case .timeline, .numeric:
            return date >= goal.startDate && date <= goal.endDate
        case .dailyChecklist:
            guard date >= goal.startDate && date <= goal.endDate else { return false }
            switch goal.scheduleType {
            case .daily:
                return true
            case .weekdays:
                return goal.daysOfWeek.contains(date.isoWeekday)
            case .interval:
                let interval = max(2, goal.intervalDays ?? 2)
                let diff = LocalDateKey.daysBetween(goal.startDate, date)
                return diff >= 0 && (diff % interval) == 0
            }
        }
    }

    public static func spans(goal: Goal, on date: LocalDateKey) -> Bool {
        date >= goal.startDate && date <= goal.endDate
    }
}

public struct TodayChecklistGoalItem: Identifiable, Equatable, Sendable {
    public var id: UUID { goal.id }
    public let goal: Goal
    public let log: GoalLog?
    public let currentStreak: Int
    public let longestStreak: Int

    public var completedIndices: Set<Int> {
        Set(log?.completedIndices ?? [])
    }

    public var isCompleted: Bool {
        log?.isCompleted(for: goal) ?? false
    }

    public var dailyStepCompletionRatio: Double {
        if goal.checklistItems.isEmpty {
            return isCompleted ? 1.0 : 0.0
        }
        return min(1.0, Double(completedIndices.count) / Double(goal.checklistItems.count))
    }
}

public enum GoalStreakEngine {
    public static func summarize(
        goal: Goal,
        logsByDate: [LocalDateKey: GoalLog],
        today: LocalDateKey
    ) -> (current: Int, longest: Int) {
        guard goal.trackingType == .dailyChecklist, today >= goal.startDate else {
            return (0, 0)
        }
        let effectiveEnd = min(today, goal.endDate)

        var longest = 0
        var running = 0
        var cursor = goal.startDate
        while cursor <= effectiveEnd {
            if GoalScheduleEngine.isScheduled(goal: goal, on: cursor, includeNonActive: true) {
                if let log = logsByDate[cursor] {
                    if log.status == .skipped {
                        // Preserves streak
                    } else if log.isCompleted(for: goal) {
                        running += 1
                        longest = max(longest, running)
                    } else {
                        running = 0
                    }
                } else if cursor < today {
                    running = 0
                }
            }
            cursor = cursor.addingDays(1)
        }

        var current = 0
        var backCursor = effectiveEnd
        if GoalScheduleEngine.isScheduled(goal: goal, on: backCursor, includeNonActive: true) {
            if let todayLog = logsByDate[backCursor], todayLog.isCompleted(for: goal) {
                current += 1
            }
            backCursor = backCursor.addingDays(-1)
        }
        while backCursor >= goal.startDate {
            if GoalScheduleEngine.isScheduled(goal: goal, on: backCursor, includeNonActive: true) {
                if let log = logsByDate[backCursor] {
                    if log.status == .skipped {
                        backCursor = backCursor.addingDays(-1)
                        continue
                    } else if log.isCompleted(for: goal) {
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

        return (current, max(longest, current))
    }
}

public enum GoalAnalyticsEngine {
    public static func dailyChecklistItems(
        snapshot: DaymarkSnapshot,
        on date: LocalDateKey,
        today: LocalDateKey = LocalDateKey(),
        includeLoggedNonActive: Bool = false
    ) -> [TodayChecklistGoalItem] {
        let sortedGoals = snapshot.goals
            .filter { $0.trackingType == .dailyChecklist }
            .sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.createdAt < $1.createdAt
            }

        return sortedGoals.compactMap { goal in
            let logs = snapshot.logsByGoal[goal.id] ?? [:]
            let log = logs[date]
            let scheduledActive = GoalScheduleEngine.isScheduled(goal: goal, on: date, includeNonActive: false)
            let hasHistoricalLog = includeLoggedNonActive && log != nil && date >= goal.startDate && date <= goal.endDate
            guard scheduledActive || hasHistoricalLog else { return nil }
            let streak = GoalStreakEngine.summarize(goal: goal, logsByDate: logs, today: today)
            return TodayChecklistGoalItem(
                goal: goal,
                log: log,
                currentStreak: streak.current,
                longestStreak: streak.longest
            )
        }
    }
}
