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

public struct HabitUnitOption: Identifiable, Hashable, Sendable {
    public var id: String { symbol }
    public let symbol: String
    public let label: String
    public let defaultTarget: Double
    public let defaultIncrement: Double

    public init(symbol: String, label: String, defaultTarget: Double, defaultIncrement: Double) {
        self.symbol = symbol
        self.label = label
        self.defaultTarget = defaultTarget
        self.defaultIncrement = defaultIncrement
    }
}

public enum HabitUnitCatalog {
    public static let numericPresets: [HabitUnitOption] = [
        HabitUnitOption(symbol: "L", label: "Liters", defaultTarget: 3, defaultIncrement: 0.25),
        HabitUnitOption(symbol: "ml", label: "Milliliters", defaultTarget: 2000, defaultIncrement: 250),
        HabitUnitOption(symbol: "glasses", label: "Glasses", defaultTarget: 8, defaultIncrement: 1),
        HabitUnitOption(symbol: "km", label: "Kilometers", defaultTarget: 5, defaultIncrement: 1),
        HabitUnitOption(symbol: "mi", label: "Miles", defaultTarget: 3, defaultIncrement: 0.5),
        HabitUnitOption(symbol: "steps", label: "Steps", defaultTarget: 10000, defaultIncrement: 1000),
        HabitUnitOption(symbol: "pages", label: "Pages", defaultTarget: 20, defaultIncrement: 5),
        HabitUnitOption(symbol: "reps", label: "Reps", defaultTarget: 50, defaultIncrement: 10),
        HabitUnitOption(symbol: "hrs", label: "Hours", defaultTarget: 2, defaultIncrement: 0.5),
        HabitUnitOption(symbol: "kcal", label: "Calories", defaultTarget: 500, defaultIncrement: 100),
        HabitUnitOption(symbol: "kg", label: "Kilograms", defaultTarget: 1, defaultIncrement: 0.5)
    ]

    public static func preset(for unit: String) -> HabitUnitOption? {
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return numericPresets.first { $0.symbol.caseInsensitiveCompare(trimmed) == .orderedSame }
    }

    public static func isNumericPreset(_ unit: String) -> Bool {
        preset(for: unit) != nil
    }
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
    public var defaultIncrement: Double?
    public var unit: String
    public var colorHex: String
    public var symbolName: String
    public var startDate: LocalDateKey
    public var status: HabitStatus
    public var sortOrder: Int
    public var pinnedForWidget: Bool
    public var createdAt: Date
    public var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id, name, categoryId, trackingType, targetValue, defaultIncrement, unit, colorHex, symbolName, startDate, status, sortOrder, pinnedForWidget, createdAt, updatedAt
    }

    public init(
        id: UUID = UUID(),
        name: String,
        categoryId: UUID? = nil,
        trackingType: TrackingType = .checkbox,
        targetValue: Double = 1,
        defaultIncrement: Double? = nil,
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
        self.defaultIncrement = trackingType == .checkbox ? nil : defaultIncrement.map { max(0.01, $0) }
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

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(UUID.self, forKey: .id)
        let name = try container.decode(String.self, forKey: .name)
        let categoryId = try container.decodeIfPresent(UUID.self, forKey: .categoryId)
        let trackingType = try container.decode(TrackingType.self, forKey: .trackingType)
        let targetValue = try container.decode(Double.self, forKey: .targetValue)
        let defaultIncrement = try container.decodeIfPresent(Double.self, forKey: .defaultIncrement)
        let unit = try container.decode(String.self, forKey: .unit)
        let colorHex = try container.decode(String.self, forKey: .colorHex)
        let symbolName = try container.decode(String.self, forKey: .symbolName)
        let startDate = try container.decode(LocalDateKey.self, forKey: .startDate)
        let status = try container.decode(HabitStatus.self, forKey: .status)
        let sortOrder = try container.decode(Int.self, forKey: .sortOrder)
        let pinnedForWidget = try container.decode(Bool.self, forKey: .pinnedForWidget)
        let createdAt = try container.decode(Date.self, forKey: .createdAt)
        let updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        self.init(
            id: id,
            name: name,
            categoryId: categoryId,
            trackingType: trackingType,
            targetValue: targetValue,
            defaultIncrement: defaultIncrement,
            unit: unit,
            colorHex: colorHex,
            symbolName: symbolName,
            startDate: startDate,
            status: status,
            sortOrder: sortOrder,
            pinnedForWidget: pinnedForWidget,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// Default quick-step / notification increment amount for measuring habits.
    public var resolvedDefaultIncrement: Double {
        if let defaultIncrement, defaultIncrement > 0 {
            return defaultIncrement
        }
        if trackingType == .duration {
            return min(targetValue, 5)
        }
        if let preset = HabitUnitCatalog.preset(for: unit) {
            return min(targetValue, preset.defaultIncrement)
        }
        if targetValue <= 5 {
            return 0.25
        }
        if targetValue >= 1000 {
            return 100
        }
        return 1
    }

    /// Three distinct quick-increment presets anchored around `resolvedDefaultIncrement`.
    public var quickIncrementOptions: [Double] {
        let base = resolvedDefaultIncrement
        let second = (base * 2 * 100).rounded() / 100
        let third = (base * 4 * 100).rounded() / 100
        return [base, second, third]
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
    public var isTimeSensitive: Bool
    public var notificationIds: [String]

    private enum CodingKeys: String, CodingKey {
        case id, habitId, mode, reminderTime, intervalHours, intervalMinutes, windowStart, windowEnd, enabled, isTimeSensitive, notificationIds
    }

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
        isTimeSensitive: Bool = false,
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
        self.isTimeSensitive = isTimeSensitive
        self.notificationIds = notificationIds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            habitId: try container.decode(UUID.self, forKey: .habitId),
            mode: try container.decode(ReminderMode.self, forKey: .mode),
            reminderTime: try container.decodeIfPresent(String.self, forKey: .reminderTime),
            intervalHours: try container.decodeIfPresent(Int.self, forKey: .intervalHours),
            intervalMinutes: try container.decodeIfPresent(Int.self, forKey: .intervalMinutes),
            windowStart: try container.decodeIfPresent(String.self, forKey: .windowStart),
            windowEnd: try container.decodeIfPresent(String.self, forKey: .windowEnd),
            enabled: try container.decode(Bool.self, forKey: .enabled),
            isTimeSensitive: try container.decodeIfPresent(Bool.self, forKey: .isTimeSensitive) ?? false,
            notificationIds: try container.decodeIfPresent([String].self, forKey: .notificationIds) ?? []
        )
    }
}

public struct DaymarkSnapshot: Equatable, Sendable {
    public var categories: [HabitCategory]
    public var habits: [Habit]
    public var schedulesByHabit: [UUID: HabitSchedule]
    public var logsByHabit: [UUID: [LocalDateKey: HabitLog]]
    public var remindersByHabit: [UUID: Reminder]
    public var settings: [String: String]

    public init(
        categories: [HabitCategory] = [],
        habits: [Habit] = [],
        schedulesByHabit: [UUID: HabitSchedule] = [:],
        logsByHabit: [UUID: [LocalDateKey: HabitLog]] = [:],
        remindersByHabit: [UUID: Reminder] = [:],
        settings: [String: String] = [:]
    ) {
        self.categories = categories
        self.habits = habits
        self.schedulesByHabit = schedulesByHabit
        self.logsByHabit = logsByHabit
        self.remindersByHabit = remindersByHabit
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
    public let settings: [String: String]

    public init(
        schemaVersion: Int = DaymarkBackup.currentSchemaVersion,
        exportedAt: Date = .now,
        categories: [HabitCategory],
        habits: [Habit],
        schedules: [HabitSchedule],
        logs: [HabitLog],
        reminders: [Reminder],
        settings: [String: String] = [:]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.categories = categories
        self.habits = habits
        self.schedules = schedules
        self.logs = logs
        self.reminders = reminders
        self.settings = settings
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, exportedAt, categories, habits, schedules, logs, reminders, settings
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
        settings = try container.decodeIfPresent([String: String].self, forKey: .settings) ?? [:]
    }
}
