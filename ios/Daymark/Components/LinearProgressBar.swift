import SwiftUI

/// Smoothly animated horizontal progress capsule shared by habit rows and numeric steppers.
struct LinearProgressBar: View {
    var percent: Double
    var height: CGFloat = 4
    var activeColor: Color = Color.AccentLime
    var trackColor: Color = Color.PrimaryBackground.opacity(0.5)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clampedPercent: Double {
        min(1.0, max(0.0, percent))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)

                Capsule()
                    .fill(activeColor)
                    .frame(width: max(0, proxy.size.width * clampedPercent))
                    .opacity(clampedPercent > 0.001 ? 1 : 0)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.84),
                        value: clampedPercent
                    )
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
    }
}
