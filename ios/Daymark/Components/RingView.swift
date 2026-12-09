import SwiftUI

/// Progress ring adapted from `dimeApp/Views/Shapes/Ring.swift`.
struct RingView: View {
    var percent: Double
    var lineWidth: CGFloat
    var activeColor: Color
    var trackColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completionScale: CGFloat = 1.0

    private var clampedPercent: Double {
        min(1.0, max(0.0, percent))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clampedPercent)
                .stroke(
                    activeColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .opacity(clampedPercent > 0.001 ? 1 : 0)
                .shadow(
                    color: activeColor.opacity(clampedPercent >= 1.0 ? 0.32 : 0),
                    radius: clampedPercent >= 1.0 ? 6 : 0
                )
                .animation(
                    reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.82),
                    value: clampedPercent
                )
        }
        .scaleEffect(completionScale)
        .onChange(of: clampedPercent) { oldValue, newValue in
            guard !reduceMotion, oldValue < 1.0, newValue >= 1.0 else { return }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.56)) {
                completionScale = 1.08
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                    completionScale = 1.0
                }
            }
        }
    }
}
