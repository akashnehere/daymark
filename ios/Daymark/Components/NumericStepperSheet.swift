import DaymarkCore
import SwiftUI

/// Compact bottom sheet for numeric and duration habits (`Drink 3L water`, `Morning workout 45 min`).
struct NumericStepperSheet: View {
    let habit: Habit
    let date: LocalDateKey
    let initialValue: Double
    let onSave: (Double, LogStatus?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var currentValue: Double

    init(
        habit: Habit,
        date: LocalDateKey,
        initialValue: Double,
        onSave: @escaping (Double, LogStatus?) -> Void
    ) {
        self.habit = habit
        self.date = date
        self.initialValue = initialValue
        self.onSave = onSave
        _currentValue = State(initialValue: initialValue)
    }

    private var defaultStep: Double {
        habit.resolvedDefaultIncrement
    }

    private var quickIncrements: [Double] {
        habit.quickIncrementOptions
    }

    private var ratio: Double {
        guard habit.targetValue > 0 else { return 0 }
        return min(1.0, max(0, currentValue / habit.targetValue))
    }

    private var percentage: Int {
        Int((ratio * 100).rounded())
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: habit.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: habit.colorHex))
                    .frame(width: 36, height: 36)
                    .background(
                        Color(hex: habit.colorHex).opacity(0.20),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.app(.headline, weight: .bold))
                        .foregroundColor(Color.PrimaryText)
                    Text("Target: \(Self.formatNumber(habit.targetValue)) \(habit.unit)")
                        .font(.app(.caption, weight: .medium))
                        .foregroundColor(Color.SubtitleText)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color.SubtitleText)
                        .frame(width: 30, height: 30)
                        .background(Color.SecondaryBackground, in: Circle())
                }
                .accessibilityLabel("Close")
            }

            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    Button {
                        HapticsManager.impact(.light)
                        adjust(by: -defaultStep)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(currentValue > 0 ? Color.PrimaryText : Color.EvenLighterText)
                            .frame(width: 36, height: 36)
                            .background(Color.SecondaryBackground, in: Circle())
                            .overlay { Circle().stroke(Color.Outline, lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                    .disabled(currentValue <= 0)
                    .accessibilityLabel("Decrease")

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Self.formatNumber(currentValue))
                            .font(.app(size: 40, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.PrimaryText)
                            .contentTransition(.numericText(value: currentValue))

                        Text("/ \(Self.formatNumber(habit.targetValue)) \(habit.unit)")
                            .font(.app(.title3, weight: .semibold))
                            .monospacedDigit()
                            .foregroundColor(Color.SubtitleText)
                    }

                    Button {
                        HapticsManager.impact(.light)
                        adjust(by: defaultStep)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color.AccentLimeText)
                            .frame(width: 36, height: 36)
                            .background(Color.AccentLime.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Increase")
                }

                LinearProgressBar(
                    percent: ratio,
                    height: 10,
                    trackColor: Color.SecondaryBackground
                )

                Text("\(percentage)% of goal")
                    .font(.app(.caption, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(Color.AccentLimeText)
                    .contentTransition(.numericText(value: Double(percentage)))
            }
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: currentValue)

            HStack(spacing: 10) {
                ForEach(quickIncrements, id: \.self) { delta in
                    Button {
                        HapticsManager.impact(.light)
                        adjust(by: delta)
                    } label: {
                        Text("+\(Self.formatNumber(delta)) \(habit.unit)")
                            .font(.app(.subheadline, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.PrimaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(
                                Color.SecondaryBackground,
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(Color.Outline, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Button {
                    HapticsManager.impact(.light)
                    onSave(0, .skipped)
                    dismiss()
                } label: {
                    Text("Skip Today")
                        .font(.app(.caption, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            Color.SecondaryBackground,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    HapticsManager.impact(.light)
                    currentValue = 0
                    onSave(0, .pending)
                    dismiss()
                } label: {
                    Text("Reset")
                        .font(.app(.caption, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            Color.SecondaryBackground,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                if currentValue < habit.targetValue {
                    Button {
                        HapticsManager.notify(.success)
                        let finalValue = max(currentValue, habit.targetValue)
                        onSave(finalValue, .completed)
                        dismiss()
                    } label: {
                        Text("Mark Complete")
                            .font(.app(.caption, weight: .bold))
                            .foregroundColor(Color.AccentLimeText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(
                                Color.AccentLime.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                let derived: LogStatus = if currentValue >= habit.targetValue {
                    .completed
                } else if currentValue > 0 {
                    .partial
                } else {
                    .pending
                }
                if derived == .completed {
                    HapticsManager.notify(.success)
                } else {
                    HapticsManager.impact(.medium)
                }
                onSave(currentValue, derived)
                dismiss()
            } label: {
                Text("Save (\(Self.formatNumber(currentValue)))")
                    .font(.app(.subheadline, weight: .bold))
                    .foregroundColor(Color.AccentLimeInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        Color.AccentLime,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(Color.TertiaryBackground.ignoresSafeArea())
    }

    private func adjust(by delta: Double) {
        let nextValue = max(0, ((currentValue + delta) * 100).rounded() / 100)
        if reduceMotion {
            currentValue = nextValue
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                currentValue = nextValue
            }
        }
    }

    static func formatNumber(_ value: Double) -> String {
        L10n.formatNumber(value)
    }
}
