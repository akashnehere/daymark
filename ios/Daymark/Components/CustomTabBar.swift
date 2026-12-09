import DaymarkCore
import SwiftUI

enum DaymarkTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case insights = "Insights"
    case history = "History"
    case settings = "Settings"

    var id: String { rawValue }

    var index: Int {
        switch self {
        case .today: return 0
        case .insights: return 1
        case .history: return 2
        case .settings: return 3
        }
    }

    var systemImage: String {
        switch self {
        case .today: return "checkmark.circle.fill"
        case .insights: return "chart.bar.fill"
        case .history: return "calendar"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Floating 4-tab bar with central `+` capsule inspired by `dimeApp/Views/CustomTabBar.swift`.
struct CustomTabBar: View {
    @Binding var currentTab: DaymarkTab
    var onTapPlus: () -> Void
    var onReselectTab: (DaymarkTab) -> Void

    @Namespace private var tabIndicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(
        AppGroupConfig.DefaultsKey.appFont,
        store: AppGroupConfig.sharedDefaults
    ) private var appFontRaw: Int = AppFont.sfProRounded.rawValue

    var body: some View {
        HStack(spacing: 4) {
            tabButton(.today)
            tabButton(.insights)

            Button {
                HapticsManager.impact(.light)
                onTapPlus()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color.PlusButtonIcon)
                    .frame(width: 65, height: 38)
                    .background(Color.PlusButtonBackground, in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                    .contentShape(Capsule())
            }
            .buttonStyle(HabitRowButtonStyle())
            .padding(.horizontal, 10)
            .accessibilityLabel("Add New Habit")

            tabButton(.history)
            tabButton(.settings)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color.PrimaryBackground.opacity(0), location: 0),
                    .init(color: Color.PrimaryBackground.opacity(0.88), location: 0.4),
                    .init(color: Color.PrimaryBackground, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .padding(.top, -28)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    private func tabButton(_ tab: DaymarkTab) -> some View {
        let isSelected = currentTab == tab
        return Button {
            if isSelected {
                HapticsManager.impact(.light)
                onReselectTab(tab)
            } else {
                HapticsManager.impact(.light)
                if reduceMotion {
                    currentTab = tab
                } else {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        currentTab = tab
                    }
                }
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? Color.PrimaryText : Color.EvenLighterText)
                    .scaleEffect(isSelected ? 1.08 : 1.0)
                    .symbolEffect(.bounce.down, value: isSelected)
                    .frame(height: 22)

                Text(tab.rawValue)
                    .font(.app(size: 10.5, weight: isSelected ? .bold : .medium, font: AppFont(rawValue: appFontRaw) ?? .sfProRounded))
                    .foregroundColor(isSelected ? Color.PrimaryText : Color.EvenLighterText)
                    .lineLimit(1)

                ZStack {
                    Capsule()
                        .fill(Color.clear)
                        .frame(width: 14, height: 3.5)

                    if isSelected {
                        Capsule()
                            .fill(Color.AccentLime)
                            .frame(width: 14, height: 3.5)
                            .matchedGeometryEffect(id: "activeTabIndicator", in: tabIndicator)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
