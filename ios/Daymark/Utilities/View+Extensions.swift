import SwiftUI

extension View {
    @ViewBuilder
    func glassBackground<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = true,
        fallback: Color = Color.SecondaryBackground
    ) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint), in: shape)
        } else {
            background(fallback, in: shape)
        }
    }

    /// Ensures scroll content clears the floating `CustomTabBar` cleanly.
    func tabBarClearance(_ extra: CGFloat = 104) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: extra)
                .allowsHitTesting(false)
        }
    }

    /// Scrolls an enclosed `ScrollView` containing `ScrollTopAnchor` back to top when `trigger` increments.
    func scrollToTop(trigger: Int) -> some View {
        modifier(ScrollToTopModifier(trigger: trigger))
    }
}

struct ScrollTopAnchor: View {
    static let id = "daymark.scrollTop"

    var body: some View {
        Color.clear
            .frame(height: 0)
            .id(Self.id)
    }
}

private struct ScrollToTopModifier: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onChange(of: trigger) { _, _ in
                    if reduceMotion {
                        proxy.scrollTo(ScrollTopAnchor.id, anchor: .top)
                    } else {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                            proxy.scrollTo(ScrollTopAnchor.id, anchor: .top)
                        }
                    }
                }
        }
    }
}

/// Centralized colour scheme mapping (0 = System, 1 = Light, 2 = OLED Dark).
enum AppThemeMode: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "OLED Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
