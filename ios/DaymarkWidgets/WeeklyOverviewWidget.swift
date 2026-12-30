import AppIntents
import SwiftUI
import WidgetKit

struct WeeklyOverviewWidget: Widget {
    let kind: String = "WeeklyOverviewWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaymarkTimelineProvider()) { entry in
            WeeklyOverviewWidgetView(entry: entry)
                .containerBackground(Color.PrimaryBackground, for: .widget)
        }
        .configurationDisplayName("Weekly Overview")
        .description("Track weekly consistency, streaks, and today's habits.")
        .supportedFamilies([.systemLarge])
    }
}

struct WeeklyOverviewWidgetView: View {
    @Environment(\.locale) private var locale
    let entry: DaymarkWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("THIS WEEK")
                    .font(.app(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(Color.SubtitleText)
                Spacer()
                Text("\(entry.weeklyConsistency)% · \(entry.bestStreak)d streak")
                    .font(.app(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
            }

            HStack(spacing: 6) {
                ForEach(entry.weekStrip) { day in
                    VStack(spacing: 5) {
                        Text(day.letter)
                            .font(.app(size: 10.5, weight: day.isToday ? .bold : .semibold))
                            .foregroundColor(day.isToday ? Color.PrimaryText : Color.SubtitleText)

                        Circle()
                            .fill(day.isCompleted ? Color.AccentLime : Color.TertiaryBackground)
                            .frame(width: 22, height: 22)
                            .overlay {
                                if day.isToday && !day.isCompleted {
                                    Circle().stroke(Color.AccentLime, lineWidth: 2)
                                } else if !day.isCompleted {
                                    Circle().stroke(Color.Outline, lineWidth: 1)
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            Divider().background(Color.Outline)

            Text("TODAY · \(entry.completedCount) OF \(entry.scheduledCount)")
                .font(.app(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundColor(Color.SubtitleText)

            if entry.habits.isEmpty {
                Spacer()
                Text("No habits scheduled today.")
                    .font(.app(.subheadline))
                    .foregroundColor(Color.SubtitleText)
                Spacer()
            } else {
                VStack(spacing: 6) {
                    ForEach(entry.habits.prefix(5)) { habit in
                        largeWidgetRow(habit)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func largeWidgetRow(_ habit: WidgetHabitRow) -> some View {
        if habit.isCheckbox {
            Button(intent: ToggleHabitIntent(habitId: habit.id.uuidString)) {
                rowContent(habit)
            }
            .buttonStyle(.plain)
        } else {
            Link(destination: habit.deepLinkURL) {
                rowContent(habit)
            }
        }
    }

    private func rowContent(_ habit: WidgetHabitRow) -> some View {
        HStack(spacing: 10) {
            ZStack {
                if habit.isCompleted {
                    Circle().fill(Color.AccentLime)
                    Image(systemName: "checkmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(Color.AccentLimeInk)
                } else {
                    Circle().stroke(Color.SubtitleText.opacity(0.6), lineWidth: 1.5)
                }
            }
            .frame(width: 18, height: 18)

            Text(habit.name)
                .font(.app(size: 13, weight: .semibold))
                .foregroundColor(Color.PrimaryText)
                .lineLimit(1)

            Spacer()

            if !habit.isCheckbox {
                Text("\(formatVal(habit.currentValue))/\(formatVal(habit.targetValue))\(habit.unit)")
                    .font(.app(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
            } else if habit.streakCount > 0 {
                let suffix = L10n.tr(habit.streakUnit == .weeks ? "w" : "d")
                Text("\(habit.streakCount)\(suffix)")
                    .font(.app(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(Color.SubtitleText)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func formatVal(_ val: Double) -> String {
        L10n.formatNumber(val, maxFractionDigits: 1)
    }
}
