import Foundation

public enum TrackingType: String, Codable, CaseIterable, Sendable {
    case checkbox
    case numeric
    case duration
}

public enum HabitStatus: String, Codable, CaseIterable, Sendable {
    case active
    case paused
    case archived
}

public enum ScheduleType: String, Codable, CaseIterable, Sendable {
    case daily
    case weekdays
    case interval
    case weeklyQuota = "weekly_quota"
}

public enum LogStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case partial
    case completed
    case skipped
}

public enum ReminderMode: String, Codable, CaseIterable, Sendable {
    case fixedTime = "fixed_time"
    case interval
}

public struct HabitCategory: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var colorHex: String
    public var symbolName: String
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        symbolName: String,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.sortOrder = sortOrder
    }
}

public struct Habit: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var categoryId: UUID?
    public var trackingType: TrackingType
    public var targetValue: Double
    public var unit: String
    public var colorHex: String
    public var symbolName: String
    public var startDate: LocalDateKey
    public var status: HabitStatus
    public var sortOrder: Int
    public var pinnedForWidget: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        categoryId: UUID? = nil,
        trackingType: TrackingType = .checkbox,
        targetValue: Double = 1,
        unit: String = "",
        colorHex: String = HabitPalette.colors[0],
        symbolName: String = "checkmark.circle.fill",
        startDate: LocalDateKey = LocalDateKey(),
        status: HabitStatus = .active,
        sortOrder: Int = 0,
        pinnedForWidget: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.categoryId = categoryId
        self.trackingType = trackingType
        self.targetValue = trackingType == .checkbox ? 1 : max(0.01, targetValue)
        self.unit = unit
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.startDate = startDate
        self.status = status
        self.sortOrder = sortOrder
        self.pinnedForWidget = pinnedForWidget
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct HabitSchedule: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public var scheduleType: ScheduleType
    /// ISO weekdays (`1` = Monday ... `7` = Sunday).
    public var daysOfWeek: [Int]
    public var intervalDays: Int?
    public var weeklyTarget: Int?

    public init(
        id: UUID = UUID(),
        habitId: UUID,
        scheduleType: ScheduleType = .daily,
        daysOfWeek: [Int] = Array(1...7),
        intervalDays: Int? = nil,
        weeklyTarget: Int? = nil
    ) {
        self.id = id
        self.habitId = habitId
        self.scheduleType = scheduleType
        self.daysOfWeek = Array(Set(daysOfWeek.filter { (1...7).contains($0) })).sorted()
        self.intervalDays = intervalDays.map { max(2, $0) }
        self.weeklyTarget = weeklyTarget.map { min(7, max(1, $0)) }
    }
}

public struct HabitLog: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public let logDate: LocalDateKey
    public var value: Double
    public var status: LogStatus
    public var completedAt: Date?
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        habitId: UUID,
        logDate: LocalDateKey,
        value: Double,
        status: LogStatus,
        completedAt: Date? = nil,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.habitId = habitId
        self.logDate = logDate
        self.value = max(0, value)
        self.status = status
        self.completedAt = completedAt
        self.updatedAt = updatedAt
    }

    public func isCompleted(for habit: Habit) -> Bool {
        if status == .skipped { return false }
        return status == .completed || value >= habit.targetValue
    }
}

public struct Reminder: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public var mode: ReminderMode
    /// Local `"HH:mm"` for `.fixedTime`.
    public var reminderTime: String?
    public var intervalHours: Int?
    public var intervalMinutes: Int?
    /// Local `"HH:mm"` bounds for `.interval`.
    public var windowStart: String?
    public var windowEnd: String?
    public var enabled: Bool
    public var notificationIds: [String]

    public var resolvedIntervalMinutes: Int {
        if let minutes = intervalMinutes {
            return max(5, min(720, minutes))
        }
        if let hours = intervalHours {
            return max(1, min(12, hours)) * 60
        }
        return 120
    }

    public init(
        id: UUID = UUID(),
        habitId: UUID,
        mode: ReminderMode = .fixedTime,
        reminderTime: String? = "08:00",
        intervalHours: Int? = nil,
        intervalMinutes: Int? = nil,
        windowStart: String? = nil,
        windowEnd: String? = nil,
        enabled: Bool = true,
        notificationIds: [String] = []
    ) {
        self.id = id
        self.habitId = habitId
        self.mode = mode
        self.reminderTime = reminderTime
        self.intervalHours = intervalHours
        self.intervalMinutes = intervalMinutes
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.enabled = enabled
        self.notificationIds = notificationIds
    }
}

public enum GoalStatus: String, Codable, CaseIterable, Sendable {
    case active
    case completed
    case archived
}

public enum GoalProgressMode: String, Codable, CaseIterable, Sendable {
    /// Progress bar advances automatically from `startDate` toward `endDate`.
    case timeline
    /// Progress bar advances via logged progress (`currentValue / targetValue`).
    case target
}

public struct Goal: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var symbolName: String
    public var colorHex: String
    public var startDate: LocalDateKey
    public var endDate: LocalDateKey
    public var progressMode: GoalProgressMode
    public var targetValue: Double
    public var currentValue: Double
    public var unit: String
    public var status: GoalStatus
    public var reminderEnabled: Bool
    public var reminderTime: String?
    public var notificationIds: [String]
    public var sortOrder: Int
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "flag.fill",
        colorHex: String = HabitPalette.colors[0],
        startDate: LocalDateKey = LocalDateKey(),
        endDate: LocalDateKey = LocalDateKey().addingDays(30),
        progressMode: GoalProgressMode = .timeline,
        targetValue: Double = 100,
        currentValue: Double = 0,
        unit: String = "",
        status: GoalStatus = .active,
        reminderEnabled: Bool = false,
        reminderTime: String? = "09:00",
        notificationIds: [String] = [],
        sortOrder: Int = 0,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.startDate = startDate
        self.endDate = max(startDate, endDate)
        self.progressMode = progressMode
        self.targetValue = max(0.01, targetValue)
        self.currentValue = max(0, currentValue)
        self.unit = unit
        self.status = status
        self.reminderEnabled = reminderEnabled
        self.reminderTime = reminderTime
        self.notificationIds = notificationIds
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func daysRemaining(from today: LocalDateKey = LocalDateKey()) -> Int {
        LocalDateKey.daysBetween(today, endDate)
    }

    public func daysUntilStart(from today: LocalDateKey = LocalDateKey()) -> Int {
        LocalDateKey.daysBetween(today, startDate)
    }

    public func totalDurationDays() -> Int {
        max(1, LocalDateKey.daysBetween(startDate, endDate))
    }

    public func progressRatio(on today: LocalDateKey = LocalDateKey()) -> Double {
        if status == .completed { return 1.0 }
        switch progressMode {
        case .target:
            guard targetValue > 0 else { return 0 }
            return min(1.0, max(0.0, currentValue / targetValue))
        case .timeline:
            if today <= startDate { return 0 }
            if today >= endDate { return 1.0 }
            let elapsed = max(0, LocalDateKey.daysBetween(startDate, today))
            return min(1.0, max(0.0, Double(elapsed) / Double(totalDurationDays())))
        }
    }

    public func progressPercent(on today: LocalDateKey = LocalDateKey()) -> Int {
        Int((progressRatio(on: today) * 100).rounded())
    }
}

public struct DaymarkSnapshot: Equatable, Sendable {
    public var categories: [HabitCategory]
    public var habits: [Habit]
    public var schedulesByHabit: [UUID: HabitSchedule]
    public var logsByHabit: [UUID: [LocalDateKey: HabitLog]]
    public var remindersByHabit: [UUID: Reminder]
    public var goals: [Goal]
    public var settings: [String: String]

    public init(
        categories: [HabitCategory] = [],
        habits: [Habit] = [],
        schedulesByHabit: [UUID: HabitSchedule] = [:],
        logsByHabit: [UUID: [LocalDateKey: HabitLog]] = [:],
        remindersByHabit: [UUID: Reminder] = [:],
        goals: [Goal] = [],
        settings: [String: String] = [:]
    ) {
        self.categories = categories
        self.habits = habits
        self.schedulesByHabit = schedulesByHabit
        self.logsByHabit = logsByHabit
        self.remindersByHabit = remindersByHabit
        self.goals = goals
        self.settings = settings
    }
}

public struct DaymarkBackup: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let exportedAt: Date
    public let categories: [HabitCategory]
    public let habits: [Habit]
    public let schedules: [HabitSchedule]
    public let logs: [HabitLog]
    public let reminders: [Reminder]
    public let goals: [Goal]
    public let settings: [String: String]

    public init(
        schemaVersion: Int = DaymarkBackup.currentSchemaVersion,
        exportedAt: Date = .now,
        categories: [HabitCategory],
        habits: [Habit],
        schedules: [HabitSchedule],
        logs: [HabitLog],
        reminders: [Reminder],
        goals: [Goal] = [],
        settings: [String: String] = [:]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.categories = categories
        self.habits = habits
        self.schedules = schedules
        self.logs = logs
        self.reminders = reminders
        self.goals = goals
        self.settings = settings
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, exportedAt, categories, habits, schedules, logs, reminders, goals, settings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        categories = try container.decode([HabitCategory].self, forKey: .categories)
        habits = try container.decode([Habit].self, forKey: .habits)
        schedules = try container.decode([HabitSchedule].self, forKey: .schedules)
        logs = try container.decode([HabitLog].self, forKey: .logs)
        reminders = try container.decode([Reminder].self, forKey: .reminders)
        goals = try container.decodeIfPresent([Goal].self, forKey: .goals) ?? []
        settings = try container.decodeIfPresent([String: String].self, forKey: .settings) ?? [:]
    }
}
