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

    @Test("HabitQuickRecorder parses amounts and applies notification quick-record mutations")
    func quickRecorderMutationsAndParsing() throws {
        #expect(HabitQuickRecorder.parsePositiveAmount("0.5") == 0.5)
        #expect(HabitQuickRecorder.parsePositiveAmount("+250") == 250)
        #expect(HabitQuickRecorder.parsePositiveAmount(" 1,25 ") == 1.25)
        #expect(HabitQuickRecorder.parsePositiveAmount("0") == nil)
        #expect(HabitQuickRecorder.parsePositiveAmount("-5") == nil)
        #expect(HabitQuickRecorder.parsePositiveAmount("abc") == nil)

        let repo = try HabitRepository(inMemory: true)
        let water = Habit(
            name: "Drink Water",
            trackingType: .numeric,
            targetValue: 3.0,
            defaultIncrement: 0.5,
            unit: "L",
            colorHex: "#279AF4",
            symbolName: "drop.fill"
        )
        try repo.upsertHabit(water, schedule: HabitSchedule(habitId: water.id))
        let today = try #require(LocalDateKey(year: 2026, month: 12, day: 16))

        let first = try HabitQuickRecorder.perform(.addDefault, habitId: water.id, date: today, repository: repo)
        #expect(first?.log.value == 0.5)
        #expect(first?.log.status == .partial)

        let custom = try HabitQuickRecorder.perform(.addAmount(1.75), habitId: water.id, date: today, repository: repo)
        #expect(custom?.log.value == 2.25)
        #expect(custom?.log.status == .partial)

        let skipped = try HabitQuickRecorder.perform(.skipToday, habitId: water.id, date: today, repository: repo)
        #expect(skipped?.log.status == .skipped)
        #expect(skipped?.log.value == 0)

        // Adding after skipped starts fresh from 0 rather than carrying stale partial value
        let afterSkip = try HabitQuickRecorder.perform(.addAmount(3.0), habitId: water.id, date: today, repository: repo)
        #expect(afterSkip?.log.value == 3.0)
        #expect(afterSkip?.log.status == .completed)

        let reset = try HabitQuickRecorder.perform(.resetToday, habitId: water.id, date: today, repository: repo)
        #expect(reset?.log.value == 0)
        #expect(reset?.log.status == .pending)
    }
}
