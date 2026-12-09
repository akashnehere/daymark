import DaymarkCore
import SwiftUI

/// Typeface preference stored in shared defaults so both app and widgets match.
/// Raw values are persisted; keep existing integer values stable.
enum AppFont: Int, CaseIterable, Identifiable {
    case sfProRounded = 0
    case sfPro = 1
    case newYork = 2
    case sfMono = 3
    case avenirNext = 4
    case georgia = 5

    var id: Int { rawValue }

    static var current: AppFont {
        let raw = AppGroupConfig.sharedDefaults?.integer(forKey: AppGroupConfig.DefaultsKey.appFont) ?? 0
        return AppFont(rawValue: raw) ?? .sfProRounded
    }

    var displayName: String {
        switch self {
        case .sfProRounded: return "SF Pro Rounded"
        case .sfPro: return "SF Pro"
        case .newYork: return "New York"
        case .sfMono: return "SF Mono"
        case .avenirNext: return "Avenir Next"
        case .georgia: return "Georgia"
        }
    }

    var subtitle: String {
        switch self {
        case .sfProRounded: return "Soft rounded Apple system"
        case .sfPro: return "Clean native iOS sans"
        case .newYork: return "Editorial Apple serif"
        case .sfMono: return "Crisp monospaced digits"
        case .avenirNext: return "Geometric humanist sans"
        case .georgia: return "Classic book serif"
        }
    }

    var systemDesign: Font.Design? {
        switch self {
        case .sfProRounded: return .rounded
        case .sfPro: return .default
        case .newYork: return .serif
        case .sfMono: return .monospaced
        case .avenirNext, .georgia: return nil
        }
    }

    fileprivate func customFaceName(for weight: Font.Weight) -> String? {
        switch self {
        case .avenirNext:
            switch weight {
            case .bold, .heavy, .black: return "AvenirNext-Bold"
            case .semibold: return "AvenirNext-DemiBold"
            case .medium: return "AvenirNext-Medium"
            default: return "AvenirNext-Regular"
            }
        case .georgia:
            switch weight {
            case .semibold, .bold, .heavy, .black: return "Georgia-Bold"
            default: return "Georgia"
            }
        case .sfProRounded, .sfPro, .newYork, .sfMono:
            return nil
        }
    }

    fileprivate static func basePointSize(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline: return 17
        case .subheadline: return 15
        case .body: return 17
        case .callout: return 16
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        @unknown default: return 17
        }
    }
}

extension Font {
    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        app(style, weight: weight, font: .current)
    }

    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil, font appFont: AppFont) -> Font {
        if let design = appFont.systemDesign {
            let base = Font.system(style, design: design)
            return weight.map { base.weight($0) } ?? base
        }
        let resolvedWeight = weight ?? (style == .headline ? .semibold : .regular)
        if let face = appFont.customFaceName(for: resolvedWeight) {
            return .custom(face, size: AppFont.basePointSize(for: style), relativeTo: style)
        }
        return Font.system(style, design: .default)
    }

    static func app(size: CGFloat, weight: Font.Weight = .regular, font appFont: AppFont = .current) -> Font {
        if let design = appFont.systemDesign {
            return .system(size: size, weight: weight, design: design)
        }
        if let face = appFont.customFaceName(for: weight) {
            return .custom(face, size: size)
        }
        return .system(size: size, weight: weight, design: .default)
    }
}
