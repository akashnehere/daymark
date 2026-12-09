import SwiftUI

struct SettingsAboutView: View {
    private var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    private let highlights: [(icon: String, color: String, title: String, subtitle: String)] = [
        ("checklist", "#5B8F00", "Habits & Schedules", "Daily, specific weekdays, interval, and weekly quota routines."),
        ("bell.badge.fill", "#F59E0B", "Smart Reminders", "Fixed-time alerts and repeating interval reminders for your day."),
        ("chart.bar.xaxis", "#279AF4", "Insights & Heatmaps", "Streaks, completion trends, and 7D / 30D / 90D activity heatmaps."),
        ("rectangle.stack.fill", "#C56AF7", "Widgets & Lock Screen", "Interactive Home Screen check-ins and Lock Screen progress widgets.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            heroCard

            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle("App Info")

                VStack(spacing: 0) {
                    infoRow(title: "Developer", value: "Akash Nehere")
                    Divider().background(Color.Outline)
                    infoRow(title: "Version", value: "\(shortVersion) (\(buildNumber))")
                    Divider().background(Color.Outline)
                    infoRow(title: "Data & Privacy", value: "Stored on your device")
                }
                .settingsSectionRows()
            }

            VStack(alignment: .leading, spacing: 0) {
                SettingsSectionTitle("What's Included")

                VStack(spacing: 0) {
                    ForEach(Array(highlights.enumerated()), id: \.offset) { index, item in
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: item.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 28, height: 28)
                                .background(Color(hex: item.color), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.app(.subheadline, weight: .semibold))
                                    .foregroundColor(Color.PrimaryText)
                                Text(item.subtitle)
                                    .font(.app(.caption))
                                    .foregroundColor(Color.SubtitleText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)

                        if index < highlights.count - 1 {
                            Divider()
                                .background(Color.Outline)
                                .padding(.leading, 40)
                        }
                    }
                }
                .settingsSectionRows()
            }

            if let repoURL = URL(string: "https://github.com/akashnehere/daymark") {
                VStack(alignment: .leading, spacing: 0) {
                    SettingsSectionTitle("Project")

                    Link(destination: repoURL) {
                        HStack(spacing: 12) {
                            Image(systemName: "chevron.left.forwardslash.chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 28, height: 28)
                                .background(Color(hex: "#6E7BF1"), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                            Text("Source Code on GitHub")
                                .font(.app(.subheadline, weight: .medium))
                                .foregroundColor(Color.PrimaryText)

                            Spacer()

                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color.EvenLighterText)
                        }
                        .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
                        .contentShape(Rectangle())
                    }
                    .settingsSectionRows()

                    SettingsSectionFooter("made with ❤️ by Akash from 🇮🇳 · BUILD YOUR EVERYDAY. Your daily habits and routines.")
                }
            }
        }
        .settingsSubviewPage(title: "About")
    }

    private var heroCard: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: "#08090B"))
                    .frame(width: 68, height: 68)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.Outline, lineWidth: 1)
                    }

                Circle()
                    .trim(from: 0.08, to: 0.88)
                    .stroke(Color(hex: "#C4F36B"), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    .frame(width: 40, height: 40)
                    .rotationEffect(.degrees(-90))

                Image(systemName: "checkmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color(hex: "#C4F36B"))
            }
            .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text("DayMark")
                    .font(.app(.title2, weight: .bold))
                    .foregroundColor(Color.PrimaryText)

                Text("BUILD YOUR EVERYDAY.")
                    .font(.app(.caption, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(Color.AccentLimeText)

                Text("Your daily habits and routines.")
                    .font(.app(.subheadline))
                    .foregroundColor(Color.SubtitleText)
                    .multilineTextAlignment(.center)
            }

            Text("Version \(shortVersion) (\(buildNumber))")
                .font(.app(.caption, weight: .semibold))
                .foregroundColor(Color.AccentLimeText)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.AccentLime.opacity(0.14), in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: .settingsSectionRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: .settingsSectionRadius, style: .continuous)
                .stroke(Color.Outline, lineWidth: 1)
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.app(.body, weight: .medium))
                .foregroundColor(Color.PrimaryText)
            Spacer()
            Text(value)
                .font(.app(.subheadline))
                .foregroundColor(Color.SubtitleText)
        }
        .frame(maxWidth: .infinity, minHeight: .settingsRowHeight)
        .accessibilityElement(children: .combine)
    }
}
