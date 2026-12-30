import DaymarkCore
import SwiftUI
import WidgetKit

struct SettingsWeekStartView: View {
    @AppStorage(
        AppGroupConfig.DefaultsKey.firstWeekday,
        store: AppGroupConfig.sharedDefaults
    ) private var firstWeekday: Int = 2

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Namespace private var animation

    private let weekdayIndices: [Int] = Array(1...7)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSectionTitle("Start of Week")

            VStack(spacing: 0) {
                ForEach(weekdayIndices, id: \.self) { day in
                    HStack {
                        Text(L10n.foundationWeekdayFullName(day, locale: locale))
                            .font(.app(.body, weight: .medium))
                            .foregroundColor(Color.PrimaryText)

                        Spacer()

                        if firstWeekday == day {
                            Image(systemName: "checkmark")
                                .font(.app(.subheadline, weight: .bold))
                                .foregroundColor(Color.AccentLimeText)
                                .matchedGeometryEffect(id: "weekTick", in: animation)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAddTraits(firstWeekday == day ? .isSelected : [])
                    .onTapGesture {
                        HapticsManager.impact(.light)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            firstWeekday = day
                        }
                        WidgetCenter.shared.reloadAllTimelines()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            dismiss()
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if day < 7 {
                            Divider().background(Color.Outline)
                        }
                    }
                }
            }
            .settingsSectionRows()

            SettingsSectionFooter("Sets the first column in your History calendar, weekly quota streaks, and the Large Home Screen widget.")
        }
        .settingsSubviewPage(title: "Week Starts On")
    }
}
