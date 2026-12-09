import AppIntents
import DaymarkCore
import Foundation
import WidgetKit

/// Transient 2-second highlight stored in App Group `UserDefaults` (inspired by `dimeApp` `QuickAddFeedback`).
enum QuickCheckInFeedback {
    static let duration: TimeInterval = 2.0

    static func record(_ habitId: String) {
        AppGroupConfig.sharedDefaults?.set(
            ["habitId": habitId, "date": Date.now.timeIntervalSince1970],
            forKey: AppGroupConfig.DefaultsKey.quickCheckInFeedback
        )
    }

    static func recent(at now: Date = .now) -> (habitId: String, until: Date)? {
        guard let stored = AppGroupConfig.sharedDefaults?.dictionary(forKey: AppGroupConfig.DefaultsKey.quickCheckInFeedback),
              let id = stored["habitId"] as? String,
              let time = stored["date"] as? TimeInterval else {
            return nil
        }
        let until = Date(timeIntervalSince1970: time + duration)
        return until > now ? (id, until) : nil
    }
}

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Habit"
    static let isDiscoverable: Bool = false

    @Parameter(title: "Habit ID")
    var habitId: String

    init() {}

    init(habitId: String) {
        self.habitId = habitId
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: habitId) else {
            return .result()
        }
        let repo = try HabitRepository(databaseURL: AppGroupConfig.databaseURL())
        QuickCheckInFeedback.record(habitId)
        try repo.toggleCheckboxHabit(habitId: uuid, date: LocalDateKey())
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Open DayMark Today"
    static let openAppWhenRun: Bool = true

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        .result()
    }
}
