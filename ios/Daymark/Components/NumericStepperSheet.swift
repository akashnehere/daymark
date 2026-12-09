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

    private var quickIncrements: [Double] {
        if habit.trackingType == .duration {
            return [5, 10, 15]
        }
        if habit.targetValue <= 5 {
            return [0.25, 0.5, 1.0]
        }
        return [1, 5, 10]
    }

    private var ratio: Double {
        guard habit.targetValue > 0 else { return 0 }
        return min(1.0, max(0, currentValue / habit.targetValue))
    }

    private var percentage: Int {
        Int((ratio * 100).rounded())
    }

    var body: some View {
        VStack(spacing: 18) {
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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Self.formatNumber(currentValue))
                        .font(.app(size: 42, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Color.PrimaryText)
                        .contentTransition(.numericText(value: currentValue))

                    Text("/ \(Self.formatNumber(habit.targetValue)) \(habit.unit)")
                        .font(.app(.title3, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(Color.SubtitleText)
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
                        let nextValue = ((currentValue + delta) * 100).rounded() / 100
                        if reduceMotion {
                            currentValue = nextValue
                        } else {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                currentValue = nextValue
                            }
                        }
                    } label: {
                        Text("+\(Self.formatNumber(delta)) \(habit.unit)")
                            .font(.app(.subheadline, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color.PrimaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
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

            HStack(spacing: 10) {
                Button {
                    HapticsManager.impact(.light)
                    currentValue = 0
                    onSave(0, .pending)
                    dismiss()
                } label: {
                    Text("Reset")
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundColor(Color.SubtitleText)
                        .frame(width: 96, height: 48)
                        .background(
                            Color.SecondaryBackground,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    HapticsManager.notify(.success)
                    let finalValue = max(currentValue, habit.targetValue)
                    onSave(finalValue, .completed)
                    dismiss()
                } label: {
                    Text(currentValue >= habit.targetValue ? "Save (\(Self.formatNumber(currentValue)))" : "Mark Complete")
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
        }
        .padding(20)
        .background(Color.TertiaryBackground.ignoresSafeArea())
        .onDisappear {
            // Save partial progress automatically if user adjusted the stepper and swiped down
            if currentValue != initialValue && currentValue < habit.targetValue {
                onSave(currentValue, currentValue > 0 ? .partial : .pending)
            }
        }
    }

    static func formatNumber(_ value: Double) -> String {
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.2f", value)
            .replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
    }
}
