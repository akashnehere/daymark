import AppIntents
import DaymarkCore
import SwiftUI
import WidgetKit

struct WidgetGoalEntity: AppEntity, Identifiable {
    let id: String
    let name: String
    let symbolName: String
    let colorHex: String

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Goal"
    static let defaultQuery = WidgetGoalEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            image: .init(systemName: symbolName)
        )
    }
}

struct WidgetGoalEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetGoalEntity] {
        let all = loadActiveGoals()
        let idSet = Set(identifiers)
        return all.filter { idSet.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WidgetGoalEntity] {
        loadActiveGoals()
    }

    func defaultResult() async -> WidgetGoalEntity? {
        loadActiveGoals().first
    }

    private func loadActiveGoals() -> [WidgetGoalEntity] {
        guard let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()),
              let goals = try? repo.fetchGoals() else {
            return []
        }
        return goals
            .filter { $0.status == .active }
            .sorted { $0.sortOrder < $1.sortOrder }
            .map {
                WidgetGoalEntity(
                    id: $0.id.uuidString,
                    name: $0.name,
                    symbolName: $0.symbolName,
                    colorHex: $0.colorHex
                )
            }
    }
}

struct GoalCountdownIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Goal Countdown"
    static let description = IntentDescription("Track days remaining and progress toward a selected goal.")

    @Parameter(title: "Goal")
    var goal: WidgetGoalEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Track \(\.$goal)")
    }
}

struct GoalCountdownEntry: TimelineEntry {
    let date: Date
    let todayKey: LocalDateKey
    let goalId: UUID?
    let goalName: String
    let symbolName: String
    let colorHex: String
    let startDate: LocalDateKey
    let endDate: LocalDateKey
    let daysRemaining: Int
    let daysUntilStart: Int
    let progressRatio: Double
    let progressPercent: Int
    let isCompleted: Bool
    let progressSubtitle: String
    let privacyEnabled: Bool
    let hasGoal: Bool

    var deepLinkURL: URL {
        if let goalId {
            return URL(string: "daymark://goal/\(goalId.uuidString)") ?? URL(string: "daymark://today")!
        }
        return URL(string: "daymark://new-goal")!
    }

    static var placeholder: GoalCountdownEntry {
        let today = LocalDateKey()
        return GoalCountdownEntry(
            date: .now,
            todayKey: today,
            goalId: nil,
            goalName: "30-Day Exercise Challenge",
            symbolName: "figure.run",
            colorHex: "#279AF4",
            startDate: today.addingDays(-10),
            endDate: today.addingDays(20),
            daysRemaining: 20,
            daysUntilStart: -10,
            progressRatio: 0.33,
            progressPercent: 33,
            isCompleted: false,
            progressSubtitle: "Day 10 of 30",
            privacyEnabled: false,
            hasGoal: true
        )
    }
}

struct GoalCountdownProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> GoalCountdownEntry {
        .placeholder
    }

    func snapshot(for configuration: GoalCountdownIntent, in context: Context) async -> GoalCountdownEntry {
        let entry = buildEntry(for: configuration, at: .now)
        if context.isPreview && !entry.hasGoal {
            return .placeholder
        }
        return entry
    }

    func timeline(for configuration: GoalCountdownIntent, in context: Context) async -> Timeline<GoalCountdownEntry> {
        let now = Date.now
        let current = buildEntry(for: configuration, at: now)
        let nextDayStart = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(1)
        let nextDay = buildEntry(for: configuration, at: nextDayStart)
        return Timeline(entries: [current, nextDay], policy: .after(nextDayStart))
    }

    private func buildEntry(for configuration: GoalCountdownIntent, at date: Date) -> GoalCountdownEntry {
        let todayKey = LocalDateKey(date: date)
        let privacy = AppGroupConfig.sharedDefaults?.bool(forKey: AppGroupConfig.DefaultsKey.lockScreenPrivacy) ?? false

        guard let repo = try? HabitRepository(databaseURL: AppGroupConfig.databaseURL()),
              let goals = try? repo.fetchGoals() else {
            return emptyEntry(at: date, todayKey: todayKey, privacy: privacy)
        }

        let visibleGoals = goals
            .filter { $0.status == .active || $0.status == .completed }
            .sorted {
                if $0.status != $1.status { return $0.status == .active }
                return $0.sortOrder < $1.sortOrder
            }

        let chosenGoal: Goal? = {
            if let idStr = configuration.goal?.id,
               let targetUUID = UUID(uuidString: idStr),
               let match = visibleGoals.first(where: { $0.id == targetUUID }) {
                return match
            }
            return visibleGoals.first(where: { $0.status == .active }) ?? visibleGoals.first
        }()

        guard let goal = chosenGoal else {
            return emptyEntry(at: date, todayKey: todayKey, privacy: privacy)
        }

        let ratio = goal.progressRatio(on: todayKey)
        let pct = goal.progressPercent(on: todayKey)
        let subtitle: String
        if goal.progressMode == .target {
            let cur = formatValue(goal.currentValue)
            let target = formatValue(goal.targetValue)
            let unitPart = goal.unit.isEmpty ? "" : " \(goal.unit)"
            subtitle = "\(cur)/\(target)\(unitPart)"
        } else {
            let totalDays = goal.totalDurationDays()
            let elapsed = max(0, min(totalDays, LocalDateKey.daysBetween(goal.startDate, todayKey)))
            subtitle = "Day \(elapsed) of \(totalDays)"
        }

        return GoalCountdownEntry(
            date: date,
            todayKey: todayKey,
            goalId: goal.id,
            goalName: goal.name,
            symbolName: goal.symbolName,
            colorHex: goal.colorHex,
            startDate: goal.startDate,
            endDate: goal.endDate,
            daysRemaining: goal.daysRemaining(from: todayKey),
            daysUntilStart: goal.daysUntilStart(from: todayKey),
            progressRatio: ratio,
            progressPercent: pct,
            isCompleted: goal.status == .completed,
            progressSubtitle: subtitle,
            privacyEnabled: privacy,
            hasGoal: true
        )
    }

    private func emptyEntry(at date: Date, todayKey: LocalDateKey, privacy: Bool) -> GoalCountdownEntry {
        GoalCountdownEntry(
            date: date,
            todayKey: todayKey,
            goalId: nil,
            goalName: "Add a Goal",
            symbolName: "flag.fill",
            colorHex: HabitPalette.accentLimeHex,
            startDate: todayKey,
            endDate: todayKey,
            daysRemaining: 0,
            daysUntilStart: 0,
            progressRatio: 0,
            progressPercent: 0,
            isCompleted: false,
            progressSubtitle: "Tap to create",
            privacyEnabled: privacy,
            hasGoal: false
        )
    }

    private func formatValue(_ value: Double) -> String {
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}

struct GoalCountdownWidget: Widget {
    let kind: String = "GoalCountdownWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: GoalCountdownIntent.self,
            provider: GoalCountdownProvider()
        ) { entry in
            GoalCountdownWidgetView(entry: entry)
                .containerBackground(Color.PrimaryBackground, for: .widget)
                .widgetURL(entry.deepLinkURL)
        }
        .configurationDisplayName("Goal Countdown")
        .description("Count down to a goal's end date with its progress bar.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct GoalLockScreenWidget: Widget {
    let kind: String = "GoalLockScreenWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: GoalCountdownIntent.self,
            provider: GoalCountdownProvider()
        ) { entry in
            GoalLockScreenWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
                .widgetURL(entry.deepLinkURL)
        }
        .configurationDisplayName("Goal Progress")
        .description("See your goal countdown and progress right on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

private struct GoalWidgetProgressBar: View {
    let ratio: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.SecondaryBackground)
                Capsule()
                    .fill(Color.AccentLime)
                    .frame(width: max(0, proxy.size.width * min(1, max(0, ratio))))
            }
            .clipShape(Capsule())
        }
        .frame(height: 5)
    }
}

struct GoalCountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GoalCountdownEntry

    private var goalColor: Color {
        Color(hex: entry.colorHex)
    }

    private var heroNumber: String {
        if entry.isCompleted { return "✓" }
        if entry.daysUntilStart > 0 { return "\(entry.daysUntilStart)" }
        if entry.daysRemaining == 0 { return "TODAY" }
        if entry.daysRemaining < 0 { return "\(abs(entry.daysRemaining))" }
        return "\(entry.daysRemaining)"
    }

    private var heroCaption: String {
        if entry.isCompleted { return "ACHIEVED" }
        if entry.daysUntilStart > 0 { return entry.daysUntilStart == 1 ? "STARTS TOMORROW" : "DAYS TO START" }
        if entry.daysRemaining == 0 { return "ENDS TODAY" }
        if entry.daysRemaining == 1 { return "DAY LEFT" }
        if entry.daysRemaining > 1 { return "DAYS LEFT" }
        return abs(entry.daysRemaining) == 1 ? "DAY PAST" : "DAYS PAST"
    }

    private var dateRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return "\(formatter.string(from: entry.startDate.startOfDay())) – \(formatter.string(from: entry.endDate.startOfDay()))"
    }

    private var endDateShort: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: entry.endDate.startOfDay()).uppercased()
    }

    var body: some View {
        switch family {
        case .systemMedium:
            mediumView
        default:
            smallView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: entry.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(goalColor)
                    .frame(width: 28, height: 28)
                    .background(goalColor.opacity(0.20), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Spacer()

                Text(entry.hasGoal ? endDateShort : "GOAL")
                    .font(.app(size: 9.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(entry.daysRemaining <= 1 && !entry.isCompleted ? Color.AccentLimeText : Color.SubtitleText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if entry.hasGoal {
                VStack(alignment: .leading, spacing: 1) {
                    Text(heroNumber)
                        .font(.app(size: entry.daysRemaining == 0 && !entry.isCompleted ? 25 : 36, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(entry.isCompleted || entry.daysRemaining == 0 ? Color.AccentLimeText : Color.PrimaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text(heroCaption)
                        .font(.app(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(Color.SubtitleText)
                        .lineLimit(1)
                }
            } else {
                Text("No goals")
                    .font(.app(.subheadline, weight: .bold))
                    .foregroundColor(Color.PrimaryText)
            }

            Spacer(minLength: 6)

            Text(entry.goalName)
                .font(.app(size: 12.5, weight: .semibold))
                .foregroundColor(Color.PrimaryText)
                .lineLimit(1)

            if entry.hasGoal {
                HStack(spacing: 6) {
                    GoalWidgetProgressBar(ratio: entry.progressRatio)
                    Text("\(entry.progressPercent)%")
                        .font(.app(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.AccentLimeText)
                }
                .padding(.top, 5)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .center, spacing: 3) {
                Text(heroNumber)
                    .font(.app(size: entry.daysRemaining == 0 && !entry.isCompleted ? 22 : 36, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(entry.isCompleted || entry.daysRemaining == 0 ? Color.AccentLimeInk : Color.AccentLimeText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(heroCaption)
                    .font(.app(size: 9.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(entry.isCompleted || entry.daysRemaining == 0 ? Color.AccentLimeInk.opacity(0.85) : Color.SubtitleText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 96)
            .frame(maxHeight: .infinity)
            .background(
                entry.isCompleted || entry.daysRemaining == 0 ? Color.AccentLime : Color.SecondaryBackground,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                if !entry.isCompleted && entry.daysRemaining != 0 {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.Outline, lineWidth: 1)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: entry.symbolName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(goalColor)
                        .frame(width: 26, height: 26)
                        .background(goalColor.opacity(0.20), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Text("GOAL · \(dateRangeText.uppercased())")
                        .font(.app(size: 10, weight: .bold))
                        .tracking(0.7)
                        .foregroundColor(Color.SubtitleText)
                        .lineLimit(1)
                }

                Text(entry.goalName)
                    .font(.app(.headline, weight: .bold))
                    .foregroundColor(Color.PrimaryText)
                    .lineLimit(1)

                Text(entry.hasGoal ? "\(entry.progressSubtitle) · \(entry.progressPercent)%" : "Open DayMark to add a goal.")
                    .font(.app(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if entry.hasGoal {
                    GoalWidgetProgressBar(ratio: entry.progressRatio)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct GoalLockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GoalCountdownEntry

    private var countdownCompact: String {
        if entry.isCompleted { return "✓" }
        if entry.daysUntilStart > 0 { return "\(entry.daysUntilStart)d" }
        if entry.daysRemaining <= 0 { return "0d" }
        return "\(entry.daysRemaining)d"
    }

    private var lockSubtitle: String {
        if entry.isCompleted { return "Goal achieved" }
        if entry.daysUntilStart > 0 { return "Starts in \(entry.daysUntilStart)d" }
        if entry.daysRemaining == 0 { return "Ends today · \(entry.progressPercent)%" }
        if entry.daysRemaining == 1 { return "1 day left · \(entry.progressPercent)%" }
        if entry.daysRemaining > 1 { return "\(entry.daysRemaining) days left · \(entry.progressPercent)%" }
        return "Ended · \(entry.progressPercent)%"
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Gauge(value: entry.progressRatio) {
                    Text(entry.goalName)
                } currentValueLabel: {
                    Text(entry.hasGoal ? countdownCompact : "—")
                        .font(.app(size: 14, weight: .bold))
                        .monospacedDigit()
                }
                .gaugeStyle(.accessoryCircularCapacity)
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                if !entry.hasGoal {
                    Text("DayMark · Goals")
                        .font(.app(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    Text("Open DayMark to add a goal")
                        .font(.app(size: 12, weight: .medium))
                } else if entry.privacyEnabled {
                    Text("DayMark · Goal")
                        .font(.app(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    Text(lockSubtitle)
                        .font(.app(size: 12.5, weight: .semibold))
                    Gauge(value: entry.progressRatio) { EmptyView() }
                        .gaugeStyle(.accessoryLinearCapacity)
                } else {
                    Text(entry.goalName)
                        .font(.app(size: 12.5, weight: .bold))
                        .lineLimit(1)
                    Text(lockSubtitle)
                        .font(.app(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Gauge(value: entry.progressRatio) { EmptyView() }
                        .gaugeStyle(.accessoryLinearCapacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        default:
            EmptyView()
        }
    }
}
