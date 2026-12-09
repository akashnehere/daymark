import SwiftUI

/// Inset summary tile inspired by `dimeApp/Components/Buttons/InsightsSummaryBlock.swift`.
struct InsightsSummaryBlockView: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color
    var isSelected: Bool = false
    var action: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.20), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.app(.caption, weight: .semibold))
                    .foregroundColor(Color.SubtitleText)
                    .lineLimit(1)

                Text(value)
                    .font(.app(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(Color.PrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86),
                        value: value
                    )
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isSelected ? Color.SubtitleText.opacity(0.7) : Color.Outline, lineWidth: isSelected ? 1.4 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            action?()
        }
    }
}
