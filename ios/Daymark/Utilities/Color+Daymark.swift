import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = (int >> 16, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0)
    }

    static func adaptive(light: String, dark: String) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(Color(hex: hex))
        })
    }

    // MARK: - Semantic Palette (ChatGPT OLED Dark + dimeApp Light Simplicity)

    static let PrimaryBackground = adaptive(light: "#FFFFFF", dark: "#08090B")
    static let SecondaryBackground = adaptive(light: "#FFFFFF", dark: "#24272D")
    static let TertiaryBackground = adaptive(light: "#F6F6F6", dark: "#16181D")
    static let Outline = adaptive(light: "#E5E7EB", dark: "#2E313A")

    static let PrimaryText = adaptive(light: "#010101", dark: "#FFFFFF")
    static let SubtitleText = adaptive(light: "#6B7280", dark: "#8E8E93")
    static let EvenLighterText = adaptive(light: "#9CA3AF", dark: "#6B7280")

    static let AccentLime = adaptive(light: "#5B8F00", dark: "#C4F36B")
    static let AccentLimeText = adaptive(light: "#4D7C0F", dark: "#C4F36B")
    static let AccentLimeInk = adaptive(light: "#FFFFFF", dark: "#08090B")

    static let PlusButtonBackground = adaptive(light: "#3C3C3C", dark: "#FFFFFF")
    static let PlusButtonIcon = adaptive(light: "#FFFFFF", dark: "#08090B")

    static let AlertRed = Color(hex: "#FE473A")
    static let WarningAmber = Color(hex: "#F59E0B")
}
