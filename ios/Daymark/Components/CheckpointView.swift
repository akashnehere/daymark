import SwiftUI

/// Circular habit completion checkpoint with spring fill, checkmark pop, and subtle completion burst.
struct CheckpointView: View {
    var isCompleted: Bool
    var size: CGFloat = 26
    var strokeWidth: CGFloat = 2
    var checkmarkSize: CGFloat = 12
    var accentColor: Color = Color.AccentLime
    var checkmarkColor: Color = Color.AccentLimeInk

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounceScale: CGFloat = 1.0
    @State private var burstScale: CGFloat = 0.85
    @State private var burstOpacity: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(accentColor, lineWidth: strokeWidth)
                .scaleEffect(burstScale)
                .opacity(burstOpacity)

            Circle()
                .stroke(Color.Outline, lineWidth: strokeWidth)
                .opacity(isCompleted ? 0 : 1)

            Circle()
                .fill(accentColor)
                .scaleEffect(isCompleted ? 1 : 0.25)
                .opacity(isCompleted ? 1 : 0)

            Image(systemName: "checkmark")
                .font(.system(size: checkmarkSize, weight: .bold))
                .foregroundColor(checkmarkColor)
                .scaleEffect(isCompleted ? 1 : 0.25)
                .opacity(isCompleted ? 1 : 0)
        }
        .frame(width: size, height: size)
        .scaleEffect(bounceScale)
        .animation(
            reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.68),
            value: isCompleted
        )
        .onChange(of: isCompleted) { wasCompleted, nowCompleted in
            guard !reduceMotion, !wasCompleted, nowCompleted else { return }
            burstScale = 0.9
            burstOpacity = 0.55
            withAnimation(.spring(response: 0.22, dampingFraction: 0.54)) {
                bounceScale = 1.15
            }
            withAnimation(.easeOut(duration: 0.42)) {
                burstScale = 1.65
                burstOpacity = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
                    bounceScale = 1.0
                }
            }
        }
    }
}

/// Subtle tactile press compression for habit row cards.
struct HabitRowButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1.0)
            .animation(
                reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.78),
                value: configuration.isPressed
            )
    }
}
