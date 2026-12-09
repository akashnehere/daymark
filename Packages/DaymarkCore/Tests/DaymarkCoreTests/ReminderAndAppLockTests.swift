import Foundation
import Testing
@testable import DaymarkCore

@Suite("ReminderTriggerPlanner & AppLockPolicy")
struct ReminderAndAppLockTests {
    @Test("Fixed-time weekday schedule maps ISO weekdays to Foundation weekdays")
    func weekdayFixedTimeMapping() {
        let habit = Habit(name: "Japanese", trackingType: .checkbox, unit: "15 min")
        // ISO 1=Mon, 5=Fri, 7=Sun -> Foundation 2=Mon, 6=Fri, 1=Sun
        let schedule = HabitSchedule(habitId: habit.id, scheduleType: .weekdays, daysOfWeek: [1, 5, 7])
        let reminder = Reminder(habitId: habit.id, mode: .fixedTime, reminderTime: "20:30", enabled: true)

        let specs = ReminderTriggerPlanner.planTriggers(for: [(habit, schedule, reminder)])
        #expect(specs.count == 3)
        #expect(specs.map(\.foundationWeekday) == [2, 6, 1])
        #expect(specs.allSatisfy { $0.hour == 20 && $0.minute == 30 })
    }

    @Test("Interval reminder expands bounded window slots and skips paused habits")
    func intervalWindowAndPausedSkip() {
        let water = Habit(name: "Water", trackingType: .numeric, targetValue: 3, unit: "L", status: .active)
        let waterSched = HabitSchedule(habitId: water.id, scheduleType: .daily)
        let waterRem = Reminder(
            habitId: water.id,
            mode: .interval,
            intervalHours: 2,
            windowStart: "08:00",
            windowEnd: "14:00",
            enabled: true
        )

        let paused = Habit(name: "Paused", status: .paused)
        let pausedSched = HabitSchedule(habitId: paused.id, scheduleType: .daily)
        let pausedRem = Reminder(habitId: paused.id, mode: .fixedTime, reminderTime: "07:00", enabled: true)

        let specs = ReminderTriggerPlanner.planTriggers(for: [
            (water, waterSched, waterRem),
            (paused, pausedSched, pausedRem)
        ])

        // 08:00, 10:00, 12:00, 14:00 -> 4 slots; paused excluded
        #expect(specs.map(\.hour) == [8, 10, 12, 14])
        #expect(specs.allSatisfy { $0.habitId == water.id && $0.foundationWeekday == nil })
    }

    @Test("Sub-hour minute interval expands every 45 minutes within daily window")
    func subHourMinuteIntervalExpansion() {
        let standUp = Habit(name: "Stand up from desk", trackingType: .checkbox, status: .active)
        let sched = HabitSchedule(habitId: standUp.id, scheduleType: .daily)
        let rem = Reminder(
            habitId: standUp.id,
            mode: .interval,
            intervalMinutes: 45,
            windowStart: "09:00",
            windowEnd: "12:00",
            enabled: true
        )

        let specs = ReminderTriggerPlanner.planTriggers(for: [(standUp, sched, rem)])
        #expect(specs.map { ($0.hour, $0.minute) }.map { "\($0.0):\($0.1)" } == [
            "9:0", "9:45", "10:30", "11:15", "12:0"
        ])
        #expect(ReminderTriggerPlanner.formatInterval(minutes: 45) == "45m")
        #expect(ReminderTriggerPlanner.formatInterval(minutes: 90) == "1h 30m")
        #expect(ReminderTriggerPlanner.intervalSlots(windowStart: "20:00", windowEnd: "08:00", intervalMinutes: 45).isEmpty)
    }

    @Test("Respects maxTotalSlots budget below iOS 64-notification limit")
    func respectsMaxSlotCap() {
        var items: [(Habit, HabitSchedule, Reminder)] = []
        for idx in 0..<15 {
            let h = Habit(name: "Habit \(idx)")
            let s = HabitSchedule(habitId: h.id, scheduleType: .weekdays, daysOfWeek: Array(1...7))
            let r = Reminder(habitId: h.id, mode: .fixedTime, reminderTime: "09:00", enabled: true)
            items.append((h, s, r))
        }

        let specs = ReminderTriggerPlanner.planTriggers(for: items, maxTotalSlots: 60)
        #expect(specs.count == 60)
    }

    @Test("Goal daily reminder schedules while active and stops after end date")
    func goalDailyReminderPlanning() throws {
        let today = try #require(LocalDateKey(rawValue: "2026-12-09"))
        let activeGoal = Goal(
            name: "Exercise Goal",
            startDate: today.addingDays(-2),
            endDate: today.addingDays(5),
            reminderEnabled: true,
            reminderTime: "07:45"
        )
        let expiredGoal = Goal(
            name: "Past Goal",
            startDate: today.addingDays(-10),
            endDate: today.addingDays(-1),
            reminderEnabled: true,
            reminderTime: "08:00"
        )

        let specs = ReminderTriggerPlanner.planTriggers(
            for: [],
            goals: [activeGoal, expiredGoal],
            referenceDate: today
        )
        #expect(specs.count == 1)
        #expect(specs.first?.isGoal == true)
        #expect(specs.first?.habitId == activeGoal.id)
        #expect(specs.first?.hour == 7 && specs.first?.minute == 45)
        #expect(specs.first?.body == "5 days remaining for your goal.")
    }

    @Test("AppLockPolicy evaluates cold launch, inactive transitions, and grace periods accurately")
    func appLockGracePeriods() {
        let bg = Date(timeIntervalSince1970: 1_000_000)

        #expect(AppLockPolicy.shouldLockOnColdLaunch(isEnabled: false) == false)
        #expect(AppLockPolicy.shouldLockOnColdLaunch(isEnabled: true) == true)

        // Returning from .inactive without ever entering .background (e.g., Face ID sheet) must NOT lock
        #expect(AppLockPolicy.shouldLockOnReturnFromBackground(
            isEnabled: true,
            gracePeriod: .immediately,
            backgroundedAt: nil
        ) == false)

        // Immediate grace locks as soon as app returns from .background
        #expect(AppLockPolicy.shouldLockOnReturnFromBackground(
            isEnabled: true,
            gracePeriod: .immediately,
            backgroundedAt: bg,
            now: bg
        ) == true)

        // 4 minutes elapsed with 5-minute grace -> stays unlocked
        #expect(AppLockPolicy.shouldLockOnReturnFromBackground(
            isEnabled: true,
            gracePeriod: .fiveMinutes,
            backgroundedAt: bg,
            now: bg.addingTimeInterval(240)
        ) == false)

        // 5 minutes elapsed -> requires unlock
        #expect(AppLockPolicy.shouldLockOnReturnFromBackground(
            isEnabled: true,
            gracePeriod: .fiveMinutes,
            backgroundedAt: bg,
            now: bg.addingTimeInterval(300)
        ) == true)
    }
}
