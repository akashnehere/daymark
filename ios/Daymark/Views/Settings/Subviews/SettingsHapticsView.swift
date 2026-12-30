import DaymarkCore
import SwiftUI

struct SettingsHapticsView: View {
    @AppStorage(
        AppGroupConfig.DefaultsKey.haptics,
        store: AppGroupConfig.sharedDefaults
    ) private var hapticsRaw: Int = HapticIntensity.subtle.rawValue

    @Environment(\.dismiss) private var dismiss
    @Namespace private var animation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionTitle("Tactile Feedback")

            VStack(spacing: 0) {
                ForEach(HapticIntensity.allCases) { level in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(LocalizedStringKey(level.title))
                                .font(.app(.body, weight: .medium))
                                .foregroundColor(Color.PrimaryText)
                            Text(description(for: level))
                                .font(.app(.caption))
                                .foregroundColor(Color.SubtitleText)
                        }

                        Spacer()

                        if hapticsRaw == level.rawValue {
                            Image(systemName: "checkmark")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AccentLimeText)
                                .matchedGeometryEffect(id: "hapticsTick", in: animation)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAddTraits(hapticsRaw == level.rawValue ? .isSelected : [])
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            hapticsRaw = level.rawValue
                        }
                        HapticsManager.impact(.light)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            dismiss()
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if level != HapticIntensity.allCases.last {
                            Divider().background(Color.Outline)
                        }
                    }
                }
            }
            .settingsSectionRows()
        }
        .settingsSubviewPage(title: "Haptics")
    }

    private func description(for level: HapticIntensity) -> LocalizedStringKey {
        switch level {
        case .none: return "Disable tactile feedback across check-ins."
        case .subtle: return "Gentle pulse on habit toggles and steppers."
        case .crisp: return "Stronger tactile confirmation for every action."
        }
    }
}
