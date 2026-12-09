import Charts
import DaymarkCore
import SwiftUI

enum InsightsTimeframe: String, CaseIterable, Identifiable {
    case week = "7D"
    case month = "30D"
    case ninety = "90D"
    case all = "All"

    var id: String { rawValue }
}

enum HeatmapRange: String, CaseIterable, Identifiable {
    case sevenDays = "7D"
    case thirtyDays = "30D"
    case ninetyDays = "90D"

    var id: String { rawValue }

    var dayCount: Int {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 30
        case .ninetyDays: return 90
        }
    }

    var columnCount: Int {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 10
        case .ninetyDays: return 15
        }
    }
}

private struct InsightsDashboardKey: Equatable {
    let timeframe: InsightsTimeframe
    let heatmapRange: HeatmapRange
    let firstWeekday: Int
    let dataVersion: Int
    let todayKey: LocalDateKey
}

private struct InsightsDashboardModel {
    let consistencyPercent: Int
    let bestStreak: Int
    let totalCompleted: Int
    let heatmapCells: [HeatmapCell]
    let trendPoints: [TrendPoint]
    let performances: [HabitPerformance]
}

struct InsightsView: View {
    @Environment(DaymarkStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scrollToTopTrigger: Int = 0
    @State private var timeframe: InsightsTimeframe = .week
    @State private var heatmapRange: HeatmapRange = .thirtyDays
    @State private var dashboard: InsightsDashboardModel?
    @Namespace private var timeframeNamespace
    @Namespace private var heatmapRangeNamespace

    private var dashboardKey: InsightsDashboardKey {
        InsightsDashboardKey(
            timeframe: timeframe,
            heatmapRange: heatmapRange,
            firstWeekday: store.firstWeekday,
            dataVersion: store.dataVersion,
            todayKey: store.todayKey
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollTopAnchor()

                VStack(alignment: .leading, spacing: 18) {
                    headerRow

                    if store.snapshot.habits.isEmpty && store.snapshot.goals.isEmpty {
                        emptyState
                    } else {
                        if !activeGoals.isEmpty {
                            goalsSection
                        }
                        if let model = dashboard, !store.snapshot.habits.isEmpty {
                            summaryPair(model)
                            heatmapCard(model.heatmapCells)
                            trendChartCard(model.trendPoints)
                            habitBreakdownSection(model.performances)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
            }
        }
        .background(Color.PrimaryBackground.ignoresSafeArea())
        .tabBarClearance()
        .scrollToTop(trigger: scrollToTopTrigger)
        .task(id: dashboardKey) {
            await computeDashboard()
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center) {
            Text("Insights.")
                .font(.app(.largeTitle, weight: .bold))
                .foregroundColor(Color.PrimaryText)

            Spacer()

            HStack(spacing: 2) {
                ForEach(InsightsTimeframe.allCases) { option in
                    let selected = timeframe == option
                    Button {
                        HapticsManager.impact(.light)
                        if reduceMotion {
                            timeframe = option
                        } else {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                timeframe = option
                            }
                        }
                    } label: {
                        Text(option.rawValue)
                            .font(.app(.caption, weight: selected ? .bold : .semibold))
                            .foregroundColor(selected ? Color.AccentLimeText : Color.SubtitleText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background {
                                if selected {
                                    Capsule()
                                        .fill(Color.SecondaryBackground)
                                        .matchedGeometryEffect(id: "timeframePill", in: timeframeNamespace)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Color.TertiaryBackground, in: Capsule())
            .overlay {
                Capsule().stroke(Color.Outline, lineWidth: 1)
            }
        }
    }

    private func summaryPair(_ model: InsightsDashboardModel) -> some View {
        HStack(spacing: 10) {
            InsightsSummaryBlockView(
                title: "\(timeframe.rawValue) Rate",
                value: "\(model.consistencyPercent)%",
                systemImage: "arrow.up.right",
                tint: Color.AccentLime
            )
            InsightsSummaryBlockView(
                title: "Best Streak",
                value: "\(model.bestStreak) days",
                systemImage: "flame.fill",
                tint: Color.WarningAmber
            )
        }
    }

    private func heatmapCard(_ cells: [HeatmapCell]) -> some View {
        let spacing: CGFloat = heatmapRange == .ninetyDays ? 4 : 6
        let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: heatmapRange.columnCount)
        let cornerRadius: CGFloat = heatmapRange == .ninetyDays ? 3 : (heatmapRange == .sevenDays ? 8 : 5)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("COMPLETION HEATMAP")
                    .font(.app(.caption2, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(Color.SubtitleText)

                Spacer()

                HStack(spacing: 2) {
                    ForEach(HeatmapRange.allCases) { option in
                        let selected = heatmapRange == option
                        Button {
                            HapticsManager.impact(.light)
                            if reduceMotion {
                                heatmapRange = option
                            } else {
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                    heatmapRange = option
                                }
                            }
                        } label: {
                            Text(option.rawValue)
                                .font(.app(size: 11, weight: selected ? .bold : .semibold))
                                .foregroundColor(selected ? Color.AccentLimeText : Color.SubtitleText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background {
                                    if selected {
                                        Capsule()
                                            .fill(Color.SecondaryBackground)
                                            .matchedGeometryEffect(id: "heatmapRangePill", in: heatmapRangeNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.PrimaryBackground.opacity(0.45), in: Capsule())
                .overlay {
                    Capsule().stroke(Color.Outline, lineWidth: 1)
                }
            }

            LazyVGrid(columns: columns, spacing: spacing) {
                ForEach(cells) { cell in
                    if heatmapRange == .sevenDays {
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(heatmapColor(for: cell.level))
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    Text("\(cell.date.day)")
                                        .font(.app(size: 11, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundColor(cell.level >= 3 ? Color.AccentLimeInk : Color.PrimaryText)
                                }
                            Text(shortWeekdaySymbol(for: cell.date))
                                .font(.app(size: 10, weight: .semibold))
                                .foregroundColor(Color.EvenLighterText)
                        }
                    } else {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(heatmapColor(for: cell.level))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }

            HStack(spacing: 4) {
                Text("Less")
                    .font(.app(size: 10, weight: .medium))
                    .foregroundColor(Color.EvenLighterText)
                ForEach(0...4, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(heatmapColor(for: level))
                        .frame(width: 10, height: 10)
                }
                Text("More")
                    .font(.app(size: 10, weight: .medium))
                    .foregroundColor(Color.EvenLighterText)
                Spacer()
                Text("Last \(heatmapRange.dayCount) days")
                    .font(.app(.caption2, weight: .medium))
                    .foregroundColor(Color.EvenLighterText)
            }
        }
        .padding(16)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
        }
    }

    private func shortWeekdaySymbol(for key: LocalDateKey) -> String {
        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        return letters[max(0, min(6, key.foundationWeekday - 1))]
    }

    private func trendChartCard(_ points: [TrendPoint]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DAILY COMPLETION TREND")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            Chart(points) { point in
                LineMark(
                    x: .value("Date", point.date.startOfDay()),
                    y: .value("Completion", point.percentage)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.AccentLime)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                AreaMark(
                    x: .value("Date", point.date.startOfDay()),
                    y: .value("Completion", point.percentage)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.AccentLime.opacity(0.25), Color.AccentLime.opacity(0.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .chartYScale(domain: 0...100)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: [0, 50, 100]) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                        .foregroundStyle(Color.Outline)
                    AxisValueLabel {
                        if let intVal = value.as(Int.self) {
                            Text("\(intVal)%")
                                .font(.app(.caption2))
                                .foregroundColor(Color.EvenLighterText)
                        }
                    }
                }
            }
            .frame(height: 120)
        }
        .padding(16)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.Outline, lineWidth: 1)
        }
    }

    private func habitBreakdownSection(_ performances: [HabitPerformance]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HABIT CONSISTENCY")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            ForEach(performances) { perf in
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color(hex: perf.habit.colorHex))
                        .frame(width: 10, height: 10)

                    Text(perf.habit.name)
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundColor(Color.PrimaryText)
                        .lineLimit(1)

                    Spacer()

                    let suffix = perf.streak.unit == .weeks ? "w" : "d"
                    Text("\(perf.consistencyPercent)% · \(perf.streak.currentStreak)\(suffix)")
                        .font(.app(.subheadline, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(perf.consistencyPercent >= 80 ? Color.AccentLimeText : Color.PrimaryText)
                }
                .padding(14)
                .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color.Outline, lineWidth: 1)
                }
            }
        }
    }

    private var activeGoals: [Goal] {
        store.snapshot.goals.filter { $0.status == .active || $0.status == .completed }
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GOALS")
                .font(.app(.caption2, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            ForEach(activeGoals) { goal in
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color(hex: goal.colorHex))
                            .frame(width: 10, height: 10)

                        Text(goal.name)
                            .font(.app(.subheadline, weight: .semibold))
                            .foregroundColor(Color.PrimaryText)
                            .lineLimit(1)

                        Spacer()

                        let daysLeft = goal.daysRemaining(from: store.todayKey)
                        let suffix = goal.status == .completed ? "Done" : (daysLeft >= 0 ? "\(daysLeft)d left" : "Ended")
                        Text("\(goal.progressPercent(on: store.todayKey))% · \(suffix)")
                            .font(.app(.subheadline, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.AccentLimeText)
                    }

                    LinearProgressBar(percent: goal.progressRatio(on: store.todayKey))
                }
                .padding(14)
                .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Color.Outline, lineWidth: 1)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar")
                .font(.system(size: 28))
                .foregroundColor(Color.SubtitleText)
            Text("No insights yet")
                .font(.app(.headline, weight: .semibold))
                .foregroundColor(Color.PrimaryText)
            Text("Add habits and log completions to track your consistency.")
                .font(.app(.subheadline))
                .foregroundColor(Color.SubtitleText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }

    private func heatmapColor(for level: Int) -> Color {
        switch level {
        case 1: return Color.AccentLime.opacity(0.32)
        case 2: return Color.AccentLime.opacity(0.58)
        case 3: return Color.AccentLime.opacity(0.82)
        case 4: return Color.AccentLime
        default: return Color.SecondaryBackground
        }
    }

    private func computeDashboard() async {
        let key = dashboardKey
        if dashboard != nil {
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
        guard !Task.isCancelled else { return }

        let today = key.todayKey
        let earliest = store.snapshot.habits.map(\.startDate).min() ?? today.addingDays(-29)
        let windowStart: LocalDateKey
        switch key.timeframe {
        case .week:
            windowStart = today.addingDays(-6)
        case .month:
            windowStart = today.addingDays(-29)
        case .ninety:
            windowStart = today.addingDays(-89)
        case .all:
            windowStart = earliest
        }

        let performances = AnalyticsEngine.habitPerformances(
            snapshot: store.snapshot,
            from: windowStart,
            to: today,
            today: today,
            firstWeekday: key.firstWeekday
        ).sorted { $0.consistencyRatio > $1.consistencyRatio }

        let rate = AnalyticsEngine.consistencyRate(
            snapshot: store.snapshot,
            from: windowStart,
            to: today,
            firstWeekday: key.firstWeekday
        )

        let heatmapStart = today.addingDays(-(key.heatmapRange.dayCount - 1))
        let heatmap = AnalyticsEngine.heatmap(
            snapshot: store.snapshot,
            from: heatmapStart,
            to: today,
            firstWeekday: key.firstWeekday
        )

        let trend = AnalyticsEngine.trendSeries(
            snapshot: store.snapshot,
            from: key.timeframe == .week ? today.addingDays(-6) : today.addingDays(-13),
            to: today,
            firstWeekday: key.firstWeekday
        )

        let nextDashboard = InsightsDashboardModel(
            consistencyPercent: Int((rate * 100).rounded()),
            bestStreak: performances.map(\.streak.longestStreak).max() ?? 0,
            totalCompleted: performances.map(\.streak.totalCompletedDays).reduce(0, +),
            heatmapCells: heatmap,
            trendPoints: trend,
            performances: performances
        )

        if reduceMotion {
            dashboard = nextDashboard
        } else {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                dashboard = nextDashboard
            }
        }
    }
}
