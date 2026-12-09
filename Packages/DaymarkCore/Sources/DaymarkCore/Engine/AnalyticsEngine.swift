import Foundation

public struct TodayHabitItem: Identifiable, Equatable, Sendable {
    public var id: UUID { habit.id }
    public let habit: Habit
    public let schedule: HabitSchedule
    public let log: HabitLog?
    public let streak: HabitStreakSummary

    public var isCompleted: Bool {
        log?.isCompleted(for: habit) ?? false
    }

    public var currentValue: Double {
        log?.value ?? 0
    }

    public var progressRatio: Double {
        guard habit.targetValue > 0 else { return 0 }
        return min(1.0, max(0.0, currentValue / habit.targetValue))
    }
}

public struct DailyDashboardSummary: Equatable, Sendable {
    public let date: LocalDateKey
    public let items: [TodayHabitItem]
    public let scheduledCount: Int
    public let completedCount: Int

    public var completionRatio: Double {
        guard scheduledCount > 0 else { return 0 }
        return Double(completedCount) / Double(scheduledCount)
    }

    public var percentageInt: Int {
        Int((completionRatio * 100).rounded())
    }
}

public struct HeatmapCell: Identifiable, Equatable, Sendable {
    public var id: LocalDateKey { date }
    public let date: LocalDateKey
    public let scheduledCount: Int
    public let completedCount: Int
    public let ratio: Double
    /// `0` (empty/0%), `1` (1-33%), `2` (34-66%), `3` (67-99%), `4` (100%).
    public let level: Int
}

public struct TrendPoint: Identifiable, Equatable, Sendable {
    public var id: LocalDateKey { date }
    public let date: LocalDateKey
    public let completionRatio: Double
    public let percentage: Int
}

public struct HabitPerformance: Identifiable, Equatable, Sendable {
    public var id: UUID { habit.id }
    public let habit: Habit
    public let consistencyRatio: Double
    public let consistencyPercent: Int
    public let scheduledOpportunities: Int
    public let completedCount: Int
    public let streak: HabitStreakSummary
}

public enum AnalyticsEngine {
    public static func dailySummary(
        snapshot: DaymarkSnapshot,
        on date: LocalDateKey,
        today: LocalDateKey = LocalDateKey(),
        firstWeekday: Int = 2,
        includeLoggedNonActive: Bool = false
    ) -> DailyDashboardSummary {
        let sortedHabits = snapshot.habits.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }

        var items: [TodayHabitItem] = []
        for habit in sortedHabits {
            let schedule = snapshot.schedulesByHabit[habit.id] ?? HabitSchedule(habitId: habit.id)
            let logs = snapshot.logsByHabit[habit.id] ?? [:]
            let log = logs[date]

            let scheduledActive = ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: date, includeNonActive: false)
            let hasHistoricalLog = includeLoggedNonActive && log != nil && date >= habit.startDate
            guard scheduledActive || hasHistoricalLog else { continue }

            let streak = StreakEngine.summarize(
                habit: habit,
                schedule: schedule,
                logsByDate: logs,
                today: today,
                firstWeekday: firstWeekday
            )
            items.append(TodayHabitItem(habit: habit, schedule: schedule, log: log, streak: streak))
        }

        let scheduledCount = items.filter { $0.log?.status != .skipped }.count
        let completedCount = items.filter { $0.isCompleted }.count
        return DailyDashboardSummary(
            date: date,
            items: items,
            scheduledCount: scheduledCount,
            completedCount: completedCount
        )
    }

    public static func consistencyRate(
        snapshot: DaymarkSnapshot,
        from start: LocalDateKey,
        to end: LocalDateKey,
        firstWeekday: Int = 2
    ) -> Double {
        guard start <= end else { return 0 }
        let performances = habitPerformances(snapshot: snapshot, from: start, to: end, today: end, firstWeekday: firstWeekday)
        let totalOpportunities = performances.reduce(0) { $0 + $1.scheduledOpportunities }
        let totalCompleted = performances.reduce(0) { $0 + $1.completedCount }
        guard totalOpportunities > 0 else { return 0 }
        return min(1.0, Double(totalCompleted) / Double(totalOpportunities))
    }

    public static func habitPerformances(
        snapshot: DaymarkSnapshot,
        from start: LocalDateKey,
        to end: LocalDateKey,
        today: LocalDateKey = LocalDateKey(),
        firstWeekday: Int = 2
    ) -> [HabitPerformance] {
        guard start <= end else { return [] }

        return snapshot.habits
            .filter { $0.status != .archived }
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { habit in
                let schedule = snapshot.schedulesByHabit[habit.id] ?? HabitSchedule(habitId: habit.id)
                let logs = snapshot.logsByHabit[habit.id] ?? [:]
                let effectiveStart = max(start, habit.startDate)

                var opportunities = 0
                var completed = 0

                if effectiveStart <= end {
                    if schedule.scheduleType == .weeklyQuota {
                        let target = max(1, schedule.weeklyTarget ?? 3)
                        var weekStart = effectiveStart.startOfWeek(firstWeekday: firstWeekday)
                        let lastWeekStart = end.startOfWeek(firstWeekday: firstWeekday)
                        while weekStart <= lastWeekStart {
                            var weekDone = 0
                            var activeDaysInWindow = 0
                            for offset in 0..<7 {
                                let d = weekStart.addingDays(offset)
                                if d >= effectiveStart && d <= end {
                                    activeDaysInWindow += 1
                                    if logs[d]?.isCompleted(for: habit) == true {
                                        weekDone += 1
                                    }
                                }
                            }
                            if activeDaysInWindow > 0 {
                                let scaledTarget = min(target, activeDaysInWindow)
                                opportunities += scaledTarget
                                completed += min(weekDone, scaledTarget)
                            }
                            weekStart = weekStart.addingDays(7)
                        }
                    } else {
                        var cursor = effectiveStart
                        while cursor <= end {
                            if ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: cursor, includeNonActive: true) {
                                let log = logs[cursor]
                                if log?.status != .skipped {
                                    opportunities += 1
                                    if log?.isCompleted(for: habit) == true {
                                        completed += 1
                                    }
                                }
                            }
                            cursor = cursor.addingDays(1)
                        }
                    }
                }

                let ratio = opportunities > 0 ? Double(completed) / Double(opportunities) : 0
                let streak = StreakEngine.summarize(
                    habit: habit,
                    schedule: schedule,
                    logsByDate: logs,
                    today: today,
                    firstWeekday: firstWeekday
                )

                return HabitPerformance(
                    habit: habit,
                    consistencyRatio: ratio,
                    consistencyPercent: Int((ratio * 100).rounded()),
                    scheduledOpportunities: opportunities,
                    completedCount: completed,
                    streak: streak
                )
            }
    }

    public static func heatmap(
        snapshot: DaymarkSnapshot,
        from start: LocalDateKey,
        to end: LocalDateKey,
        firstWeekday: Int = 2
    ) -> [HeatmapCell] {
        guard start <= end else { return [] }
        var cells: [HeatmapCell] = []
        var cursor = start
        while cursor <= end {
            let summary = dailySummary(snapshot: snapshot, on: cursor, today: end, firstWeekday: firstWeekday, includeLoggedNonActive: false)
            let ratio = summary.completionRatio
            let level: Int
            if summary.scheduledCount == 0 || summary.completedCount == 0 {
                level = 0
            } else if ratio < 0.34 {
                level = 1
            } else if ratio < 0.67 {
                level = 2
            } else if ratio < 1.0 {
                level = 3
            } else {
                level = 4
            }
            cells.append(HeatmapCell(
                date: cursor,
                scheduledCount: summary.scheduledCount,
                completedCount: summary.completedCount,
                ratio: ratio,
                level: level
            ))
            cursor = cursor.addingDays(1)
        }
        return cells
    }

    public static func trendSeries(
        snapshot: DaymarkSnapshot,
        from start: LocalDateKey,
        to end: LocalDateKey,
        firstWeekday: Int = 2
    ) -> [TrendPoint] {
        heatmap(snapshot: snapshot, from: start, to: end, firstWeekday: firstWeekday).map { cell in
            TrendPoint(
                date: cell.date,
                completionRatio: cell.ratio,
                percentage: Int((cell.ratio * 100).rounded())
            )
        }
    }
}
