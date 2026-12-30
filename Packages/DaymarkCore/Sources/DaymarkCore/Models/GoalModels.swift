import Foundation

public enum GoalTrackingType: String, Codable, CaseIterable, Sendable {
    /// One-off checklist milestones (e.g., "Launch My Portfolio").
    case milestones
    /// Progress advances automatically from `startDate` toward `endDate`.
    case timeline
    /// Progress advances via measurable `currentValue / targetValue` with selectable units.
    case numeric
    /// Time-bound goal with daily check-off and optional daily checklist sub-items.
    case dailyChecklist = "daily_checklist"

    public var displayTitle: String {
        switch self {
        case .milestones: return "Milestones"
        case .timeline: return "Timeline"
        case .numeric: return "Numeric"
        case .dailyChecklist: return "Daily Checklist"
        }
    }
}

public enum GoalStatus: String, Codable, CaseIterable, Sendable {
    case active
    case completed
    case archived
}

public enum GoalScheduleType: String, Codable, CaseIterable, Sendable {
    case daily
    case weekdays
    case interval
}

public enum GoalCoverStyle: String, Codable, CaseIterable, Sendable {
    case workspace
    case runner
    case summit
    case books
    case minimal
}

public struct GoalStep: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var completed: Bool

    public init(id: String = UUID().uuidString, title: String, completed: Bool = false) {
        self.id = id
        self.title = title
        self.completed = completed
    }
}

public struct GoalUnitOption: Identifiable, Hashable, Sendable {
    public var id: String { symbol }
    public let symbol: String
    public let label: String
    public let defaultTarget: Double

    public init(symbol: String, label: String, defaultTarget: Double = 10) {
        self.symbol = symbol
        self.label = label
        self.defaultTarget = defaultTarget
    }
}

public enum GoalUnitCatalog {
    public static let presets: [GoalUnitOption] = [
        GoalUnitOption(symbol: "pages", label: "Pages", defaultTarget: 300),
        GoalUnitOption(symbol: "books", label: "Books", defaultTarget: 12),
        GoalUnitOption(symbol: "km", label: "Kilometers", defaultTarget: 100),
        GoalUnitOption(symbol: "mi", label: "Miles", defaultTarget: 50),
        GoalUnitOption(symbol: "hrs", label: "Hours", defaultTarget: 40),
        GoalUnitOption(symbol: "min", label: "Minutes", defaultTarget: 600),
        GoalUnitOption(symbol: "sessions", label: "Sessions", defaultTarget: 20),
        GoalUnitOption(symbol: "reps", label: "Reps", defaultTarget: 1000),
        GoalUnitOption(symbol: "L", label: "Liters", defaultTarget: 60),
        GoalUnitOption(symbol: "kg", label: "Kilograms", defaultTarget: 5),
        GoalUnitOption(symbol: "$", label: "USD ($)", defaultTarget: 1000),
        GoalUnitOption(symbol: "₹", label: "INR (₹)", defaultTarget: 10000),
        GoalUnitOption(symbol: "%", label: "Percent", defaultTarget: 100)
    ]

    public static func isPreset(_ unit: String) -> Bool {
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return presets.contains { $0.symbol.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
}

public struct Goal: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var symbolName: String
    public var colorHex: String
    public var coverStyle: GoalCoverStyle
    public var startDate: LocalDateKey
    public var endDate: LocalDateKey
    public var trackingType: GoalTrackingType
    public var targetValue: Double
    public var currentValue: Double
    public var unit: String
    /// One-off checklist steps used when `trackingType == .milestones`.
    public var steps: [GoalStep]
    /// Recurring daily sub-tasks used when `trackingType == .dailyChecklist`.
    public var checklistItems: [String]
    public var scheduleType: GoalScheduleType
    /// ISO weekdays (`1` = Monday ... `7` = Sunday) used when `scheduleType == .weekdays`.
    public var daysOfWeek: [Int]
    public var intervalDays: Int?
    public var status: GoalStatus
    public var pinnedForWidget: Bool
    public var reminderEnabled: Bool
    public var reminderTime: String?
    public var notificationIds: [String]
    public var sortOrder: Int
    public var createdAt: Date
    public var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id, title, name, symbolName, colorHex, coverStyle, startDate, endDate, trackingType
        case targetValue, currentValue, unit, steps, checklistItems, scheduleType, daysOfWeek
        case intervalDays, status, pinnedForWidget, reminderEnabled, reminderTime, notificationIds
        case sortOrder, createdAt, updatedAt
    }

    public init(
        id: UUID = UUID(),
        title: String,
        symbolName: String = "flag.fill",
        colorHex: String = HabitPalette.colors[0],
        coverStyle: GoalCoverStyle = .workspace,
        startDate: LocalDateKey = LocalDateKey(),
        endDate: LocalDateKey = LocalDateKey().addingDays(30),
        trackingType: GoalTrackingType = .milestones,
        targetValue: Double = 100,
        currentValue: Double = 0,
        unit: String = "pages",
        steps: [GoalStep] = [],
        checklistItems: [String] = [],
        scheduleType: GoalScheduleType = .daily,
        daysOfWeek: [Int] = Array(1...7),
        intervalDays: Int? = nil,
        status: GoalStatus = .active,
        pinnedForWidget: Bool = true,
        reminderEnabled: Bool = false,
        reminderTime: String? = "09:00",
        notificationIds: [String] = [],
        sortOrder: Int = 0,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.coverStyle = coverStyle
        self.startDate = startDate
        self.endDate = max(startDate, endDate)
        self.trackingType = trackingType
        self.targetValue = trackingType == .numeric ? max(0.01, targetValue) : max(1, targetValue)
        self.currentValue = max(0, currentValue)
        self.unit = unit
        self.steps = steps
            .map { GoalStep(id: $0.id, title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines), completed: $0.completed) }
            .filter { !$0.title.isEmpty }
        self.checklistItems = checklistItems
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        self.scheduleType = scheduleType
        self.daysOfWeek = Array(Set(daysOfWeek.filter { (1...7).contains($0) })).sorted()
        self.intervalDays = intervalDays.map { max(2, $0) }
        self.status = status
        self.pinnedForWidget = pinnedForWidget
        self.reminderEnabled = reminderEnabled
        self.reminderTime = reminderTime
        self.notificationIds = notificationIds
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let id = try c.decode(UUID.self, forKey: .id)
        // Accept both DayMark Web ("title") and WayMark ("name") JSON keys transparently.
        let resolvedTitle = (try c.decodeIfPresent(String.self, forKey: .title))
            ?? (try c.decodeIfPresent(String.self, forKey: .name))
            ?? "Untitled Goal"
        let symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "flag.fill"
        let colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? HabitPalette.colors[0]
        let coverStyle = try c.decodeIfPresent(GoalCoverStyle.self, forKey: .coverStyle) ?? .workspace
        let startDate = try c.decodeIfPresent(LocalDateKey.self, forKey: .startDate) ?? LocalDateKey()
        let endDate = try c.decodeIfPresent(LocalDateKey.self, forKey: .endDate) ?? startDate.addingDays(30)
        let trackingType = try c.decodeIfPresent(GoalTrackingType.self, forKey: .trackingType) ?? .milestones
        let targetValue = try c.decodeIfPresent(Double.self, forKey: .targetValue) ?? 100
        let currentValue = try c.decodeIfPresent(Double.self, forKey: .currentValue) ?? 0
        let unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        let steps = try c.decodeIfPresent([GoalStep].self, forKey: .steps) ?? []
        let checklistItems = try c.decodeIfPresent([String].self, forKey: .checklistItems) ?? []
        let scheduleType = try c.decodeIfPresent(GoalScheduleType.self, forKey: .scheduleType) ?? .daily
        let daysOfWeek = try c.decodeIfPresent([Int].self, forKey: .daysOfWeek) ?? Array(1...7)
        let intervalDays = try c.decodeIfPresent(Int.self, forKey: .intervalDays)
        let status = try c.decodeIfPresent(GoalStatus.self, forKey: .status) ?? .active
        let pinnedForWidget = try c.decodeIfPresent(Bool.self, forKey: .pinnedForWidget) ?? true
        let reminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? false
        let reminderTime = try c.decodeIfPresent(String.self, forKey: .reminderTime)
        let notificationIds = try c.decodeIfPresent([String].self, forKey: .notificationIds) ?? []
        let sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        let createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        let updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now

        self.init(
            id: id,
            title: resolvedTitle,
            symbolName: symbolName,
            colorHex: colorHex,
            coverStyle: coverStyle,
            startDate: startDate,
            endDate: endDate,
            trackingType: trackingType,
            targetValue: targetValue,
            currentValue: currentValue,
            unit: unit,
            steps: steps,
            checklistItems: checklistItems,
            scheduleType: scheduleType,
            daysOfWeek: daysOfWeek,
            intervalDays: intervalDays,
            status: status,
            pinnedForWidget: pinnedForWidget,
            reminderEnabled: reminderEnabled,
            reminderTime: reminderTime,
            notificationIds: notificationIds,
            sortOrder: sortOrder,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(symbolName, forKey: .symbolName)
        try c.encode(colorHex, forKey: .colorHex)
        try c.encode(coverStyle, forKey: .coverStyle)
        try c.encode(startDate, forKey: .startDate)
        try c.encode(endDate, forKey: .endDate)
        try c.encode(trackingType, forKey: .trackingType)
        try c.encode(targetValue, forKey: .targetValue)
        try c.encode(currentValue, forKey: .currentValue)
        try c.encode(unit, forKey: .unit)
        try c.encode(steps, forKey: .steps)
        try c.encode(checklistItems, forKey: .checklistItems)
        try c.encode(scheduleType, forKey: .scheduleType)
        try c.encode(daysOfWeek, forKey: .daysOfWeek)
        try c.encodeIfPresent(intervalDays, forKey: .intervalDays)
        try c.encode(status, forKey: .status)
        try c.encode(pinnedForWidget, forKey: .pinnedForWidget)
        try c.encode(reminderEnabled, forKey: .reminderEnabled)
        try c.encodeIfPresent(reminderTime, forKey: .reminderTime)
        try c.encode(notificationIds, forKey: .notificationIds)
        try c.encode(sortOrder, forKey: .sortOrder)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(updatedAt, forKey: .updatedAt)
    }

    public func daysRemaining(from today: LocalDateKey = LocalDateKey()) -> Int {
        LocalDateKey.daysBetween(today, endDate)
    }

    public func daysUntilStart(from today: LocalDateKey = LocalDateKey()) -> Int {
        LocalDateKey.daysBetween(today, startDate)
    }

    public func totalDurationDays() -> Int {
        max(1, LocalDateKey.daysBetween(startDate, endDate) + 1)
    }

    public func scheduledChecklistDaysCount() -> Int {
        var count = 0
        var cursor = startDate
        while cursor <= endDate {
            if GoalScheduleEngine.isScheduled(goal: self, on: cursor, includeNonActive: true) {
                count += 1
            }
            cursor = cursor.addingDays(1)
        }
        return max(1, count)
    }

    public func completedChecklistDaysCount(logs: [LocalDateKey: GoalLog] = [:]) -> Int {
        logs.reduce(into: 0) { count, pair in
            let (date, log) = pair
            if date >= startDate && date <= endDate && log.isCompleted(for: self) {
                count += 1
            }
        }
    }

    public func progressRatio(on today: LocalDateKey = LocalDateKey(), logs: [LocalDateKey: GoalLog] = [:]) -> Double {
        if status == .completed { return 1.0 }
        switch trackingType {
        case .milestones:
            guard !steps.isEmpty else { return 0 }
            let done = steps.filter(\.completed).count
            return min(1.0, max(0.0, Double(done) / Double(steps.count)))
        case .numeric:
            guard targetValue > 0 else { return 0 }
            return min(1.0, max(0.0, currentValue / targetValue))
        case .dailyChecklist:
            let totalDays = scheduledChecklistDaysCount()
            let done = completedChecklistDaysCount(logs: logs)
            return min(1.0, max(0.0, Double(done) / Double(totalDays)))
        case .timeline:
            if today < startDate { return 0 }
            if today >= endDate { return 1.0 }
            let elapsed = max(0, LocalDateKey.daysBetween(startDate, today))
            let span = max(1, LocalDateKey.daysBetween(startDate, endDate))
            return min(1.0, max(0.0, Double(elapsed) / Double(span)))
        }
    }

    public func progressPercent(on today: LocalDateKey = LocalDateKey(), logs: [LocalDateKey: GoalLog] = [:]) -> Int {
        Int((progressRatio(on: today, logs: logs) * 100).rounded())
    }
}

public struct GoalLog: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let goalId: UUID
    public let logDate: LocalDateKey
    /// Sorted unique 0-based indices matching `goal.checklistItems`.
    public var completedIndices: [Int]
    public var status: LogStatus
    public var completedAt: Date?
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        goalId: UUID,
        logDate: LocalDateKey,
        completedIndices: [Int] = [],
        status: LogStatus = .pending,
        completedAt: Date? = nil,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.goalId = goalId
        self.logDate = logDate
        self.completedIndices = Array(Set(completedIndices.filter { $0 >= 0 })).sorted()
        self.status = status
        self.completedAt = completedAt
        self.updatedAt = updatedAt
    }

    public func isCompleted(for goal: Goal) -> Bool {
        if status == .skipped { return false }
        if goal.checklistItems.isEmpty {
            return status == .completed
        }
        return status == .completed || completedIndices.count >= goal.checklistItems.count
    }
}

/// Standalone WayMark backup envelope imported directly into DayMark.
public struct WaymarkImportBackup: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let goals: [Goal]
    public let logs: [GoalLog]
    public let settings: [String: String]?
}
