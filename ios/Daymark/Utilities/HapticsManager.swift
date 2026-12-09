import DaymarkCore
import UIKit

enum HapticIntensity: Int, CaseIterable, Identifiable {
    case none = 0
    case subtle = 1
    case crisp = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .none: return "None"
        case .subtle: return "Subtle"
        case .crisp: return "Crisp"
        }
    }
}

@MainActor
enum HapticsManager {
    private static var intensity: HapticIntensity {
        let raw = AppGroupConfig.sharedDefaults?.object(forKey: AppGroupConfig.DefaultsKey.haptics) as? Int ?? 1
        return HapticIntensity(rawValue: raw) ?? .subtle
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        switch intensity {
        case .none:
            return
        case .subtle:
            UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: 0.7)
        case .crisp:
            let stronger: UIImpactFeedbackGenerator.FeedbackStyle = (style == .light) ? .medium : .heavy
            UIImpactFeedbackGenerator(style: stronger).impactOccurred(intensity: 1.0)
        }
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard intensity != .none else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
