import SwiftUI

extension CGFloat {
    static let settingsRowHeight: CGFloat = 48
    static let settingsPageInset: CGFloat = 18
    static let settingsRowInset: CGFloat = 14
    static let settingsSectionRadius: CGFloat = 18
}

struct SettingsSectionTitle: View {
    private let localizedTitle: LocalizedStringKey?
    private let verbatimTitle: String?

    init(_ title: LocalizedStringKey) {
        self.localizedTitle = title
        self.verbatimTitle = nil
    }

    init(verbatim title: String) {
        self.localizedTitle = nil
        self.verbatimTitle = title
    }

    var body: some View {
        Group {
            if let localizedTitle {
                Text(localizedTitle)
            } else {
                Text(verbatimTitle ?? "")
            }
        }
        .font(.app(.caption2, weight: .bold))
        .tracking(0.8)
        .foregroundColor(Color.SubtitleText)
        .textCase(.uppercase)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }
}

struct SettingsSectionFooter: View {
    private let localizedText: LocalizedStringKey?
    private let verbatimText: String?

    init(_ text: LocalizedStringKey) {
        self.localizedText = text
        self.verbatimText = nil
    }

    init(verbatim text: String) {
        self.localizedText = nil
        self.verbatimText = text
    }

    var body: some View {
        Group {
            if let localizedText {
                Text(localizedText)
            } else {
                Text(verbatimText ?? "")
            }
        }
        .font(.app(.caption, weight: .regular))
        .foregroundColor(Color.SubtitleText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
        .padding(.top, 8)
    }
}

extension View {
    func settingsSectionRows() -> some View {
        padding(.horizontal, .settingsRowInset)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background(
                Color.TertiaryBackground,
                in: RoundedRectangle(cornerRadius: .settingsSectionRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: .settingsSectionRadius, style: .continuous)
                    .stroke(Color.Outline, lineWidth: 1)
            }
    }

    func settingsSubviewPage(title: LocalizedStringKey) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                self
            }
            .padding(.horizontal, .settingsPageInset)
            .padding(.top, 14)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color.PrimaryBackground.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
