import DaymarkCore
import SwiftUI

struct SettingsAuthenticationView: View {
    @Environment(AppLockManager.self) private var appLock
    @Namespace private var animation

    @State private var enabled: Bool = false
    @State private var gracePeriod: AppLockGracePeriod = .immediately

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                Toggle(isOn: $enabled.animation(.easeInOut(duration: 0.2))) {
                    Text("Lock with \(appLock.biometryLabel)")
                        .font(.app(.body, weight: .medium))
                        .foregroundColor(Color.PrimaryText)
                }
                .tint(Color.AccentLime)
                .frame(minHeight: .settingsRowHeight)
            }
            .settingsSectionRows()

            SettingsSectionFooter("Protect your personal habit history when opening DayMark or returning from background.")

            if enabled {
                VStack(alignment: .leading, spacing: 0) {
                    SettingsSectionTitle("Require Authentication")

                    VStack(spacing: 0) {
                        ForEach(AppLockGracePeriod.allCases) { period in
                            HStack {
                                Text(LocalizedStringKey(period.title))
                                    .font(.app(.body, weight: .medium))
                                    .foregroundColor(Color.PrimaryText)

                                Spacer()

                                if gracePeriod == period {
                                    Image(systemName: "checkmark")
                                        .font(.app(.subheadline, weight: .bold))
                                        .foregroundColor(Color.AccentLimeText)
                                        .matchedGeometryEffect(id: "authTick", in: animation)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                            .contentShape(Rectangle())
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAddTraits(gracePeriod == period ? .isSelected : [])
                            .onTapGesture {
                                HapticsManager.impact(.light)
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    gracePeriod = period
                                    appLock.gracePeriod = period
                                }
                            }
                            .overlay(alignment: .bottom) {
                                if period != AppLockGracePeriod.allCases.last {
                                    Divider().background(Color.Outline)
                                }
                            }
                        }
                    }
                    .settingsSectionRows()

                    SettingsSectionFooter("Choose how long DayMark remains unlocked after leaving the app.")
                }
                .padding(.top, 24)
            }
        }
        .settingsSubviewPage(title: "Authentication")
        .onAppear {
            enabled = appLock.isEnabled
            gracePeriod = appLock.gracePeriod
        }
        .onChange(of: enabled) { _, newValue in
            appLock.isEnabled = newValue
        }
    }
}
