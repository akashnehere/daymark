import AppIntents
import SwiftUI
import WidgetKit

struct TodayHabitsWidget: Widget {
    let kind: String = "TodayHabitsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaymarkTimelineProvider()) { entry in
            TodayHabitsWidgetView(entry: entry)
                .containerBackground(Color.PrimaryBackground, for: .widget)
        }
        .configurationDisplayName("Today's Habits")
        .description("Check off today's habits right from your Home Screen.")
        .supportedFamilies([.systemMedium])
    }
}

struct TodayHabitsWidgetView: View {
    @Environment(\.locale) private var locale
    let entry: DaymarkWidgetEntry

    private var shortDateHeader: String {
        let formatted = L10n.formattedDate(entry.dateKey.startOfDay(), template: "EEEdMMM", locale: locale).uppercased(with: locale)
        return String(localized: "TODAY · \(formatted)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(shortDateHeader)
                    .font(.app(size: 11, weight: .bold))
                    .tracking(0.7)
                    .foregroundColor(Color.SubtitleText)

                Spacer()

                Text(L10n.formatPercent(entry.percentage, locale: locale))
                    .font(.app(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(Color.AccentLime.opacity(0.16), in: Capsule())
            }

            if entry.habits.isEmpty {
                Spacer()
                Text("Open DayMark to add your first habit.")
                    .font(.app(.subheadline, weight: .medium))
                    .foregroundColor(Color.SubtitleText)
                Spacer()
            } else {
                let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(entry.habits.prefix(4)) { habit in
                        widgetTile(for: habit)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func widgetTile(for habit: WidgetHabitRow) -> some View {
        let isHighlighted = entry.recentHabitId == habit.id.uuidString
        if habit.isCheckbox {
            Button(intent: ToggleHabitIntent(habitId: habit.id.uuidString)) {
                tileContent(habit: habit, highlighted: isHighlighted)
            }
            .buttonStyle(.plain)
        } else {
            Link(destination: habit.deepLinkURL) {
                tileContent(habit: habit, highlighted: isHighlighted)
            }
        }
    }

    private func tileContent(habit: WidgetHabitRow, highlighted: Bool) -> some View {
        HStack(spacing: 8) {
            ZStack {
                if habit.isCompleted || highlighted {
                    Circle().fill(Color.AccentLime)
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color.AccentLimeInk)
                } else {
                    Circle().stroke(Color.SubtitleText.opacity(0.55), lineWidth: 1.6)
                }
            }
            .frame(width: 20, height: 20)

            Text(habit.name)
                .font(.app(size: 12.5, weight: .semibold))
                .foregroundColor(Color.PrimaryText)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .background(
            habit.isCompleted ? Color.TertiaryBackground : Color.SecondaryBackground,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.Outline, lineWidth: 1)
        }
    }
}
