import DaymarkCore
import SwiftUI
import WidgetKit

struct SettingsAppearanceView: View {
    @AppStorage(
        AppGroupConfig.DefaultsKey.colourScheme,
        store: AppGroupConfig.sharedDefaults
    ) private var colourSchemeRaw: Int = AppThemeMode.dark.rawValue

    @Environment(\.dismiss) private var dismiss
    @Namespace private var animation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionTitle("Theme")

            VStack(spacing: 0) {
                ForEach(AppThemeMode.allCases) { mode in
                    HStack {
                        Text(LocalizedStringKey(mode.title))
                            .font(.app(.body, weight: .medium))
                            .foregroundColor(Color.PrimaryText)

                        Spacer()

                        if colourSchemeRaw == mode.rawValue {
                            Image(systemName: "checkmark")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AccentLimeText)
                                .matchedGeometryEffect(id: "themeTick", in: animation)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAddTraits(colourSchemeRaw == mode.rawValue ? .isSelected : [])
                    .onTapGesture {
                        HapticsManager.impact(.light)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            colourSchemeRaw = mode.rawValue
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            dismiss()
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if mode != AppThemeMode.allCases.last {
                            Divider().background(Color.Outline)
                        }
                    }
                }
            }
            .settingsSectionRows()

            SettingsSectionFooter("Dark uses true near-black (#08090B) surfaces paired with lime (#C4F36B); System follows your iPhone appearance.")
        }
        .settingsSubviewPage(title: "Theme")
    }
}

struct SettingsFontView: View {
    @AppStorage(
        AppGroupConfig.DefaultsKey.appFont,
        store: AppGroupConfig.sharedDefaults
    ) private var appFontRaw: Int = AppFont.sfProRounded.rawValue

    @Environment(\.dismiss) private var dismiss
    @Namespace private var animation

    private var currentSelection: AppFont {
        AppFont(rawValue: appFontRaw) ?? .sfProRounded
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionTitle("Typeface")

            VStack(spacing: 0) {
                ForEach(AppFont.allCases) { option in
                    let isSelected = currentSelection == option
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.displayName)
                                .font(.app(.body, weight: .semibold, font: option))
                                .foregroundColor(Color.PrimaryText)
                            Text(LocalizedStringKey(option.subtitle))
                                .font(.app(.caption, font: option))
                                .foregroundColor(Color.SubtitleText)
                        }

                        Spacer()

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AccentLimeText)
                                .matchedGeometryEffect(id: "fontTick", in: animation)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .onTapGesture {
                        HapticsManager.impact(.light)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            appFontRaw = option.rawValue
                        }
                        WidgetCenter.shared.reloadAllTimelines()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            dismiss()
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if option != AppFont.allCases.last {
                            Divider().background(Color.Outline)
                        }
                    }
                }
            }
            .settingsSectionRows()

            SettingsSectionFooter("Shared across DayMark and all Lock Screen / Home Screen widgets.")
        }
        .settingsSubviewPage(title: "Font")
    }
}
