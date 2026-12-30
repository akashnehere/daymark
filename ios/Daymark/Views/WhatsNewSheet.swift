import DaymarkCore
import SwiftUI

struct WhatsNewFeature: Hashable {
    let icon: String
    let title: String
    let subtitle: String
}

struct WhatsNewRelease: Hashable {
    let version: String
    let features: [WhatsNewFeature]
}

enum WhatsNew {
    static let historical: [WhatsNewRelease] = [
        WhatsNewRelease(version: "1.0", features: [
            WhatsNewFeature(
                icon: "checkmark.circle.fill",
                title: "Build Your Everyday",
                subtitle: "Track checkbox, numeric, and duration habits with daily, specific weekday, interval, and weekly target schedules."
            ),
            WhatsNewFeature(
                icon: "bell.badge.fill",
                title: "Smart Habit Reminders",
                subtitle: "Schedule fixed daily alerts or repeating interval reminders within custom active windows."
            ),
            WhatsNewFeature(
                icon: "chart.bar.xaxis",
                title: "7D, 30D & 90D Heatmaps",
                subtitle: "Visualize your consistency streaks, trends, and completion heatmaps across flexible timeframes."
            ),
            WhatsNewFeature(
                icon: "apps.iphone",
                title: "Home & Lock Screen Widgets",
                subtitle: "Check off habits right from Today's widget or glance at daily progress on your Lock Screen."
            ),
            WhatsNewFeature(
                icon: "textformat",
                title: "Themes & Custom Fonts",
                subtitle: "Choose Dark, Light, or System themes paired with multiple rounded, serif, and monospace typefaces."
            ),
            WhatsNewFeature(
                icon: "lock.shield.fill",
                title: "Zero-Server Privacy",
                subtitle: "No servers or developer access. Everything stays strictly on your device or in your private iCloud."
            )
        ])
    ]

    private static let lastSeenKey = "daymarkWhatsNewLastSeenRelease"
    private static var defaults: UserDefaults {
        AppGroupConfig.sharedDefaults ?? .standard
    }

    private static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        func normalized(_ value: String) -> String {
            var parts = value.components(separatedBy: ".")
            while parts.count > 1 && parts.last == "0" { parts.removeLast() }
            return parts.joined(separator: ".")
        }
        return normalized(lhs).compare(normalized(rhs), options: .numeric)
    }

    static var latest: [WhatsNewRelease] {
        Array(historical.prefix(1))
    }

    static var unseenReleases: [WhatsNewRelease] {
        let seen = defaults.string(forKey: lastSeenKey)
        return historical.filter { release in
            compare(release.version, currentVersion) != .orderedDescending &&
            (seen.map { compare(release.version, $0) == .orderedDescending } ?? true)
        }
    }

    static func markSeen() {
        if let previous = defaults.string(forKey: lastSeenKey),
           compare(previous, currentVersion) == .orderedDescending {
            return
        }
        defaults.set(currentVersion, forKey: lastSeenKey)
    }
}

struct WhatsNewSheet: View {
    var releases: [WhatsNewRelease] = WhatsNew.latest

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.PrimaryBackground.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 32) {
                    VStack(spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color(hex: "#08090B"))
                                .frame(width: 78, height: 78)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .stroke(Color.Outline, lineWidth: 1)
                                }
                                .shadow(color: Color.black.opacity(0.24), radius: 14, y: 7)

                            Circle()
                                .trim(from: 0.08, to: 0.88)
                                .stroke(Color(hex: "#C4F36B"), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                .frame(width: 46, height: 46)
                                .rotationEffect(.degrees(-90))

                            Image(systemName: "checkmark")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(Color(hex: "#C4F36B"))
                        }
                        .padding(.bottom, 12)
                        .accessibilityHidden(true)

                        Text("What's New in DayMark")
                            .font(.app(.largeTitle, weight: .bold))
                            .foregroundColor(Color.PrimaryText)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)

                        if let newest = releases.first {
                            Text("Version \(newest.version)")
                                .font(.app(.callout, weight: .medium))
                                .foregroundColor(Color.SubtitleText)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    ForEach(releases.indices, id: \.self) { releaseIndex in
                        VStack(alignment: .leading, spacing: 22) {
                            if releaseIndex > 0 {
                                Text("Version \(releases[releaseIndex].version)")
                                    .font(.app(.callout, weight: .medium))
                                    .foregroundColor(Color.SubtitleText)
                                    .accessibilityAddTraits(.isHeader)
                            }

                            ForEach(releases[releaseIndex].features.indices, id: \.self) { index in
                                let order = min(releases.prefix(releaseIndex).reduce(0) { $0 + $1.features.count + 1 } + index, 10)
                                featureRow(releases[releaseIndex].features[index])
                                    .opacity(appeared ? 1 : 0)
                                    .offset(y: appeared || reduceMotion ? 0 : 14)
                                    .animation(
                                        reduceMotion ? nil : .easeOut(duration: 0.4).delay(0.12 + 0.05 * Double(order)),
                                        value: appeared
                                    )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 40)
                .padding(.bottom, 104)
                .padding(.horizontal, 26)
            }

            VStack(spacing: 0) {
                Button {
                    HapticsManager.impact(.light)
                    WhatsNew.markSeen()
                    dismiss()
                } label: {
                    Text("Continue")
                        .font(.app(.headline, weight: .bold))
                        .foregroundColor(Color.AccentLimeInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.AccentLime, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 26)
                .padding(.top, 12)
                .padding(.bottom, 18)
            }
            .background(
                LinearGradient(
                    colors: [Color.PrimaryBackground.opacity(0), Color.PrimaryBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            appeared = true
        }
        .onDisappear {
            WhatsNew.markSeen()
        }
    }

    private func featureRow(_ feature: WhatsNewFeature) -> some View {
        HStack(alignment: .top, spacing: 15) {
            Image(systemName: feature.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Color.AccentLimeText)
                .frame(width: 48, height: 48)
                .background(Color.TertiaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.Outline, lineWidth: 1)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizedStringKey(feature.title))
                    .font(.app(.headline, weight: .semibold))
                    .foregroundColor(Color.PrimaryText)

                Text(LocalizedStringKey(feature.subtitle))
                    .font(.app(.subheadline))
                    .foregroundColor(Color.SubtitleText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
