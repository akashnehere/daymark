import SwiftUI
import WidgetKit

struct LockSummaryWidget: Widget {
    let kind: String = "LockSummaryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaymarkTimelineProvider()) { entry in
            LockSummaryEntryView(entry: entry)
                .containerBackground(.clear, for: .widget)
                .widgetURL(URL(string: "daymark://today"))
        }
        .configurationDisplayName("Daily Progress")
        .description("Glanceable completion percentage and next habits on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct LockSummaryEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.locale) private var locale
    let entry: DaymarkWidgetEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Gauge(value: entry.ratio) {
                    Text("\(entry.completedCount)/\(entry.scheduledCount)")
                } currentValueLabel: {
                    Text(L10n.formatPercent(entry.percentage, locale: locale))
                        .font(.app(size: 13, weight: .bold))
                        .monospacedDigit()
                }
                .gaugeStyle(.accessoryCircularCapacity)
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("DayMark · \(entry.completedCount)/\(entry.scheduledCount)")
                    .font(.app(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)

                if entry.privacyEnabled {
                    Text("\(entry.percentage)% complete today")
                        .font(.app(size: 13, weight: .semibold))
                } else if entry.scheduledCount == 0 {
                    Text("Rest day · No habits due")
                        .font(.app(size: 12, weight: .medium))
                } else {
                    let pending = entry.habits.filter { !$0.isCompleted }
                    if pending.isEmpty {
                        Text("All habits complete ✓")
                            .font(.app(size: 12, weight: .semibold))
                    } else {
                        ForEach(pending.prefix(2)) { habit in
                            Text("• \(habit.name)")
                                .font(.app(size: 12, weight: .semibold))
                                .lineLimit(1)
                        }
                        if pending.count > 2 {
                            Text("+\(pending.count - 2) more")
                                .font(.app(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        default:
            EmptyView()
        }
    }
}
