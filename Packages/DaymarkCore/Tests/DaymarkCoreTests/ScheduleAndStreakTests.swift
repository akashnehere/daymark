import Foundation
import Testing
@testable import DaymarkCore

@Suite("Schedule, Streak & Analytics Engines")
struct ScheduleAndStreakTests {
    @Test("Weekday schedule skips weekends and preserves active streak")
    func weekdayStreakAcrossWeekend() throws {
        let start = try #require(LocalDateKey(rawValue: "2026-12-01")) // Tue
        let habit = Habit(name: "Deep Work", startDate: start)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .weekdays, daysOfWeek: [1, 2, 3, 4, 5])

        let thu = try #require(LocalDateKey(rawValue: "2026-12-03"))
        let fri = try #require(LocalDateKey(rawValue: "2026-12-04"))
        let sat = try #require(LocalDateKey(rawValue: "2026-12-05"))
        let mon = try #require(LocalDateKey(rawValue: "2026-12-07"))
        let tue = try #require(LocalDateKey(rawValue: "2026-12-08"))

        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: sat) == false)
        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: mon) == true)

        let logs: [LocalDateKey: HabitLog] = [
            thu: HabitLog(habitId: habit.id, logDate: thu, value: 1, status: .completed),
            fri: HabitLog(habitId: habit.id, logDate: fri, value: 1, status: .completed),
            mon: HabitLog(habitId: habit.id, logDate: mon, value: 1, status: .completed)
        ]

        // Today (Tue) not logged yet -> active 3-day streak from Thu, Fri, Mon remains intact
        let summaryIncompleteToday = StreakEngine.summarize(habit: habit, schedule: schedule, logsByDate: logs, today: tue)
        #expect(summaryIncompleteToday.currentStreak == 3)
        #expect(summaryIncompleteToday.longestStreak == 3)
        #expect(summaryIncompleteToday.totalCompletedDays == 3)

        // Completing Tue increments streak to 4
        var logsWithTue = logs
        logsWithTue[tue] = HabitLog(habitId: habit.id, logDate: tue, value: 1, status: .completed)
        let summaryCompleteToday = StreakEngine.summarize(habit: habit, schedule: schedule, logsByDate: logsWithTue, today: tue)
        #expect(summaryCompleteToday.currentStreak == 4)
        #expect(summaryCompleteToday.longestStreak == 4)
    }

    @Test("Missed scheduled yesterday resets current streak while keeping longest streak")
    func missedYesterdayResetsStreak() throws {
        let start = try #require(LocalDateKey(rawValue: "2026-12-01"))
        let habit = Habit(name: "Read", startDate: start)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .daily)

        let d1 = start
        let d2 = start.addingDays(1)
        let d3 = start.addingDays(2)
        // d4 (Dec 4) missed
        let d5 = start.addingDays(4)

        let logs: [LocalDateKey: HabitLog] = [
            d1: HabitLog(habitId: habit.id, logDate: d1, value: 1, status: .completed),
            d2: HabitLog(habitId: habit.id, logDate: d2, value: 1, status: .completed),
            d3: HabitLog(habitId: habit.id, logDate: d3, value: 1, status: .completed),
            d5: HabitLog(habitId: habit.id, logDate: d5, value: 1, status: .completed)
        ]

        let summary = StreakEngine.summarize(habit: habit, schedule: schedule, logsByDate: logs, today: d5)
        #expect(summary.currentStreak == 1)
        #expect(summary.longestStreak == 3)
        #expect(summary.totalCompletedDays == 4)
    }

    @Test("Skipped day preserves streak without inflating completed count")
    func skippedDayNeutral() throws {
        let d1 = try #require(LocalDateKey(rawValue: "2026-12-01"))
        let d2 = d1.addingDays(1)
        let d3 = d1.addingDays(2)

        let habit = Habit(name: "Run", startDate: d1)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .daily)

        let logs: [LocalDateKey: HabitLog] = [
            d1: HabitLog(habitId: habit.id, logDate: d1, value: 1, status: .completed),
            d2: HabitLog(habitId: habit.id, logDate: d2, value: 0, status: .skipped),
            d3: HabitLog(habitId: habit.id, logDate: d3, value: 1, status: .completed)
        ]

        let summary = StreakEngine.summarize(habit: habit, schedule: schedule, logsByDate: logs, today: d3)
        #expect(summary.currentStreak == 2)
        #expect(summary.totalCompletedDays == 2)
    }

    @Test("Interval schedule fires every N days from startDate")
    func intervalSchedule() throws {
        let start = try #require(LocalDateKey(rawValue: "2026-12-01"))
        let habit = Habit(name: "Strength", startDate: start)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .interval, intervalDays: 3)

        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: start) == true)
        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: start.addingDays(1)) == false)
        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: start.addingDays(2)) == false)
        #expect(ScheduleEngine.isScheduled(habit: habit, schedule: schedule, on: start.addingDays(3)) == true)
        #expect(ScheduleEngine.nextScheduledDate(for: habit, schedule: schedule, from: start.addingDays(1)) == start.addingDays(3))

        let sundayWorkout = Habit(name: "Sunday Run", startDate: start)
        let sundaySchedule = HabitSchedule(habitId: sundayWorkout.id, scheduleType: .weekdays, daysOfWeek: [7])
        // 2026-12-01 is Tuesday (ISO 2); next Sunday (ISO 7) is 2026-12-06
        let nextSunday = ScheduleEngine.nextScheduledDate(for: sundayWorkout, schedule: sundaySchedule, from: start)
        #expect(nextSunday?.rawValue == "2026-12-06")
    }

    @Test("Weekly quota streak counts consecutive qualifying weeks")
    func weeklyQuotaStreak() throws {
        let mon1 = try #require(LocalDateKey(rawValue: "2026-11-30")) // Monday
        let habit = Habit(name: "Gym 3x", startDate: mon1)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .weeklyQuota, weeklyTarget: 3)

        // Week 1: 3 completions; Week 2 (in progress, Mon Dec 7): 1 completion
        let logs: [LocalDateKey: HabitLog] = [
            mon1: HabitLog(habitId: habit.id, logDate: mon1, value: 1, status: .completed),
            mon1.addingDays(2): HabitLog(habitId: habit.id, logDate: mon1.addingDays(2), value: 1, status: .completed),
            mon1.addingDays(4): HabitLog(habitId: habit.id, logDate: mon1.addingDays(4), value: 1, status: .completed),
            mon1.addingDays(7): HabitLog(habitId: habit.id, logDate: mon1.addingDays(7), value: 1, status: .completed)
        ]

        let today = mon1.addingDays(8) // Tue Week 2
        let summary = StreakEngine.summarize(habit: habit, schedule: schedule, logsByDate: logs, today: today, firstWeekday: 2)
        #expect(summary.unit == .weeks)
        #expect(summary.currentStreak == 1)
        #expect(summary.totalCompletedDays == 4)
    }

    @Test("Consistency excludes unscheduled weekend days and computes heatmap levels")
    func consistencyAndHeatmap() throws {
        let mon = try #require(LocalDateKey(rawValue: "2026-12-07"))
        let sun = mon.addingDays(6)

        let habit = Habit(name: "Journal", startDate: mon)
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .weekdays, daysOfWeek: [1, 2, 3, 4, 5])

        var logs: [LocalDateKey: HabitLog] = [:]
        for offset in 0..<4 {
            let d = mon.addingDays(offset)
            logs[d] = HabitLog(habitId: habit.id, logDate: d, value: 1, status: .completed)
        }

        let snapshot = DaymarkSnapshot(
            habits: [habit],
            schedulesByHabit: [habit.id: schedule],
            logsByHabit: [habit.id: logs]
        )

        let rate = AnalyticsEngine.consistencyRate(snapshot: snapshot, from: mon, to: sun)
        #expect(abs(rate - 0.8) < 0.0001) // 4 out of 5 weekdays, weekends ignored

        let heatmap = AnalyticsEngine.heatmap(snapshot: snapshot, from: mon, to: sun)
        #expect(heatmap.count == 7)
        #expect(heatmap[0].level == 4)
        #expect(heatmap[4].level == 0)
        #expect(heatmap[5].scheduledCount == 0)
    }

    @Test("Palette auto-picks next unused color and wraps around")
    func paletteSelection() {
        let first = HabitPalette.nextHabitColour(used: [])
        #expect(first == HabitPalette.colors[0])

        let second = HabitPalette.nextHabitColour(used: [HabitPalette.colors[0]])
        #expect(second == HabitPalette.colors[1])

        let wrapped = HabitPalette.nextHabitColour(used: HabitPalette.colors)
        #expect(wrapped == HabitPalette.colors[0])
    }
}
