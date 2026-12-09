import DaymarkCore
import Foundation
import WidgetKit

struct WidgetHabitRow: Identifiable, Hashable {
    let id: UUID
    let name: String
    let unit: String
    let targetValue: Double
    let currentValue: Double
    let isCheckbox: Bool
    let isCompleted: Bool
    let streakCount: Int
    let streakUnit: StreakUnit
    let colorHex: String
    let symbolName: String
    let pinnedForWidget: Bool

    var deepLinkURL: URL {
        URL(string: "daymark://habit/\(id.uuidString)")!
    }
}

struct WeekDayStatus: Identifiable, Hashable {
    let id: LocalDateKey
    let letter: String
    let isToday: Bool
    let isCompleted: Bool
    let isScheduled: Bool
}

struct DaymarkWidgetEntry: TimelineEntry {
    let date: Date
    let dateKey: LocalDateKey
    let completedCount: Int
    let scheduledCount: Int
    let percentage: Int
    let ratio: Double
    let weeklyConsistency: Int
    let bestStreak: Int
    let habits: [WidgetHabitRow]
    let weekStrip: [WeekDayStatus]
    let privacyEnabled: Bool
    let recentHabitId: String?

    static var placeholder: DaymarkWidgetEntry {
        let today = LocalDateKey()
        return DaymarkWidgetEntry(
            date: .now,
            dateKey: today,
            completedCount: 3,
            scheduledCount: 5,
            percentage: 60,
            ratio: 0.6,
            weeklyConsistency: 82,
            bestStreak: 12,
            habits: [
                WidgetHabitRow(id: UUID(), name: "Morning workout", unit: "min", targetValue: 45, currentValue: 45, isCheckbox: false, isCompleted: true, streakCount: 12, streakUnit: .days, colorHex: "#279AF4", symbolName: "figure.run", pinnedForWidget: true),
                WidgetHabitRow(id: UUID(), name: "Evening vitamins", unit: "1 dose", targetValue: 1, currentValue: 1, isCheckbox: true, isCompleted: true, streakCount: 8, streakUnit: .days, colorHex: "#EC7A58", symbolName: "pills.fill", pinnedForWidget: true),
                WidgetHabitRow(id: UUID(), name: "Japanese practice", unit: "15 min", targetValue: 1, currentValue: 1, isCheckbox: true, isCompleted: true, streakCount: 5, streakUnit: .days, colorHex: "#F3BF56", symbolName: "character.book.closed.fill", pinnedForWidget: true),
                WidgetHabitRow(id: UUID(), name: "Drink 3L water", unit: "L", targetValue: 3, currentValue: 1.5, isCheckbox: false, isCompleted: false, streakCount: 3, streakUnit: .days, colorHex: "#61C7FA", symbolName: "drop.fill", pinnedForWidget: true),
                WidgetHabitRow(id: UUID(), name: "Stand up from desk", unit: "Posture break", targetValue: 1, currentValue: 0, isCheckbox: true, isCompleted: false, streakCount: 6, streakUnit: .days, colorHex: "#5FAF9F", symbolName: "figure.walk", pinnedForWidget: false)
            ],
            weekStrip: [
                WeekDayStatus(id: today.addingDays(-2), letter: "M", isToday: false, isCompleted: true, isScheduled: true),
                WeekDayStatus(id: today.addingDays(-1), letter: "T", isToday: false, isCompleted: true, isScheduled: true),
                WeekDayStatus(id: today, letter: "W", isToday: true, isCompleted: false, isScheduled: true),
                WeekDayStatus(id: today.addingDays(1), letter: "T", isToday: false, isCompleted: false, isScheduled: false),
                WeekDayStatus(id: today.addingDays(2), letter: "F", isToday: false, isCompleted: false, isScheduled: false),
                WeekDayStatus(id: today.addingDays(3), letter: "S", isToday: false, isCompleted: false, isScheduled: false),
                WeekDayStatus(id: today.addingDays(4), letter: "S", isToday: false, isCompleted: false, isScheduled: false)
            ],
            privacyEnabled: false,
            recentHabitId: nil
        )
    }
}

struct DaymarkTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaymarkWidgetEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (DaymarkWidgetEntry) -> Void) {
        let entry = buildEntry(at: .now, recentHabitId: nil)
        if context.isPreview && entry.scheduledCount == 0 {
            completion(.placeholder)
        } else {
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaymarkWidgetEntry>) -> Void) {
        let now = Date.now
        let recent = QuickCheckInFeedback.recent(at: now)
        var entries = [buildEntry(at: now, recentHabitId: recent?.habitId)]

        if let recent {
            entries.append(buildEntry(at: recent.until, recentHabitId: nil))
        }

        // Schedule midnight rollover entry at 00:00:01 local time so daily % resets cleanly
        let nextDayStart = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(1)
        entries.append(buildEntry(at: nextDayStart, recentHabitId: nil))

        completion(Timeline(entries: entries, policy: .after(nextDayStart)))
    }

    private func buildEntry(at date: Date, recentHabitId: String?) -> DaymarkWidgetEntry {
        let key = LocalDateKey(date: date)
        let defaults = AppGroupConfig.sharedDefaults
        let firstWeekday = defaults?.integer(forKey: AppGroupConfig.DefaultsKey.firstWeekday) ?? 2
        let validWeekday = (1...7).contains(firstWeekday) ? firstWeekday : 2
        let privacy = defaults?.bool(forKey: AppGroupConfig.DefaultsKey.lockScreenPrivacy) ?? false

        guard let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()),
              let snapshot = try? repo.fetchSnapshot() else {
            return DaymarkWidgetEntry(
                date: date,
                dateKey: key,
                completedCount: 0,
                scheduledCount: 0,
                percentage: 0,
                ratio: 0,
                weeklyConsistency: 0,
                bestStreak: 0,
                habits: [],
                weekStrip: [],
                privacyEnabled: privacy,
                recentHabitId: recentHabitId
            )
        }

        let summary = AnalyticsEngine.dailySummary(
            snapshot: snapshot,
            on: key,
            today: key,
            firstWeekday: validWeekday
        )

        let weekStart = key.startOfWeek(firstWeekday: validWeekday)
        let weekEnd = weekStart.addingDays(6)
        let weeklyRate = AnalyticsEngine.consistencyRate(
            snapshot: snapshot,
            from: weekStart,
            to: min(key, weekEnd),
            firstWeekday: validWeekday
        )

        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        let weekStrip: [WeekDayStatus] = (0..<7).map { offset in
            let dayKey = weekStart.addingDays(offset)
            let dayLetter = letters[max(0, min(6, dayKey.foundationWeekday - 1))]
            if dayKey > key {
                return WeekDayStatus(id: dayKey, letter: dayLetter, isToday: false, isCompleted: false, isScheduled: false)
            }
            let daySummary = AnalyticsEngine.dailySummary(snapshot: snapshot, on: dayKey, today: key, firstWeekday: validWeekday)
            return WeekDayStatus(
                id: dayKey,
                letter: dayLetter,
                isToday: dayKey == key,
                isCompleted: daySummary.scheduledCount > 0 && daySummary.completedCount == daySummary.scheduledCount,
                isScheduled: daySummary.scheduledCount > 0
            )
        }

        let orderedItems = summary.items.sorted { lhs, rhs in
            if lhs.habit.pinnedForWidget != rhs.habit.pinnedForWidget {
                return lhs.habit.pinnedForWidget && !rhs.habit.pinnedForWidget
            }
            return lhs.habit.sortOrder < rhs.habit.sortOrder
        }

        let rows = orderedItems.map { item in
            WidgetHabitRow(
                id: item.habit.id,
                name: item.habit.name,
                unit: item.habit.unit,
                targetValue: item.habit.targetValue,
                currentValue: item.currentValue,
                isCheckbox: item.habit.trackingType == .checkbox,
                isCompleted: item.isCompleted,
                streakCount: item.streak.currentStreak,
                streakUnit: item.streak.unit,
                colorHex: item.habit.colorHex,
                symbolName: item.habit.symbolName,
                pinnedForWidget: item.habit.pinnedForWidget
            )
        }

        return DaymarkWidgetEntry(
            date: date,
            dateKey: key,
            completedCount: summary.completedCount,
            scheduledCount: summary.scheduledCount,
            percentage: summary.percentageInt,
            ratio: summary.completionRatio,
            weeklyConsistency: Int((weeklyRate * 100).rounded()),
            bestStreak: summary.items.map(\.streak.currentStreak).max() ?? 0,
            habits: rows,
            weekStrip: weekStrip,
            privacyEnabled: privacy,
            recentHabitId: recentHabitId
        )
    }
}
