import DaymarkCore
import SwiftUI

/// Typeface preference stored in the shared App Group so both app and widgets match.
enum AppFont: Int, CaseIterable, Identifiable {
    case sfProRounded = 0
    case sfPro = 1

    var id: Int { rawValue }

    static var current: AppFont {
        let raw = AppGroupConfig.sharedDefaults?.integer(forKey: AppGroupConfig.DefaultsKey.appFont) ?? 0
        return AppFont(rawValue: raw) ?? .sfProRounded
    }

    var displayName: String {
        switch self {
        case .sfProRounded: return "SF Pro Rounded"
        case .sfPro: return "SF Pro"
        }
    }

    var design: Font.Design {
        switch self {
        case .sfProRounded: return .rounded
        case .sfPro: return .default
        }
    }
}

extension Font {
    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        app(style, weight: weight, font: .current)
    }

    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil, font appFont: AppFont) -> Font {
        let base = Font.system(style, design: appFont.design)
        return weight.map { base.weight($0) } ?? base
    }

    static func app(size: CGFloat, weight: Font.Weight = .regular, font appFont: AppFont = .current) -> Font {
        .system(size: size, weight: weight, design: appFont.design)
    }
}
