import DaymarkCore
import Foundation
import SwiftUI

/// Locale-aware formatting and dynamic string lookup helpers backed by Apple's `Localizable.xcstrings`.
enum L10n {
    /// Resolves a dynamic localization key (such as an enum title) from `Localizable.xcstrings`.
    static func tr(_ key: String) -> String {
        String(localized: String.LocalizationValue(key))
    }

    /// Formats a date using a locale-aware template (for example `"EEEEdMMMM"`, `"MMMMyyyy"`).
    static func formattedDate(_ date: Date, template: String, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func abbreviatedDate(_ date: Date, locale: Locale = .current) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
    }

    static func abbreviatedDateTime(_ date: Date, locale: Locale = .current) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale))
    }

    static func relativeDate(_ date: Date, locale: Locale = .current) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: .now)
    }

    /// Locale-aware number formatting (uses `.` vs `,` decimal separators matching `locale`).
    static func formatNumber(_ value: Double, maxFractionDigits: Int = 2, locale: Locale = .current) -> String {
        value.formatted(
            FloatingPointFormatStyle<Double>.number
                .precision(.fractionLength(0...maxFractionDigits))
                .locale(locale)
        )
    }

    /// Parses user-entered decimal text supporting both the current locale decimal separator and `.` / `,`.
    static func parseDecimal(_ raw: String, locale: Locale = .current) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        if let parsed = formatter.number(from: trimmed)?.doubleValue {
            return parsed
        }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
    }

    /// Locale-aware percentage formatting (`75%`, `75 %`, etc.).
    static func formatPercent(_ integerPercent: Int, locale: Locale = .current) -> String {
        (Double(integerPercent) / 100.0).formatted(
            FloatingPointFormatStyle<Double>.Percent.percent
                .precision(.fractionLength(0))
                .locale(locale)
        )
    }

    /// Very short standalone weekday symbols indexed by Foundation weekday (`0 = Sun ... 6 = Sat`).
    static func weekdayLetters(locale: Locale = .current) -> [String] {
        var cal = Calendar.current
        cal.locale = locale
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        return symbols.count == 7 ? symbols : ["S", "M", "T", "W", "T", "F", "S"]
    }

    /// Short standalone weekday names indexed by Foundation weekday (`0 = Sun ... 6 = Sat`).
    static func shortWeekdayNames(locale: Locale = .current) -> [String] {
        var cal = Calendar.current
        cal.locale = locale
        let symbols = cal.shortStandaloneWeekdaySymbols
        return symbols.count == 7 ? symbols : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    }

    /// Full standalone weekday names indexed by Foundation weekday (`0 = Sun ... 6 = Sat`).
    static func fullWeekdayNames(locale: Locale = .current) -> [String] {
        var cal = Calendar.current
        cal.locale = locale
        let symbols = cal.standaloneWeekdaySymbols
        return symbols.count == 7 ? symbols : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    }

    /// Converts ISO weekday (`1 = Mon ... 7 = Sun`) into Foundation 0-based index (`0 = Sun ... 6 = Sat`).
    static func foundationZeroIndex(forISOWeekday iso: Int) -> Int {
        iso == 7 ? 0 : max(0, min(6, iso))
    }

    static func isoWeekdayLetter(_ iso: Int, locale: Locale = .current) -> String {
        weekdayLetters(locale: locale)[foundationZeroIndex(forISOWeekday: iso)]
    }

    static func isoWeekdayShortName(_ iso: Int, locale: Locale = .current) -> String {
        shortWeekdayNames(locale: locale)[foundationZeroIndex(forISOWeekday: iso)]
    }

    static func isoWeekdayFullName(_ iso: Int, locale: Locale = .current) -> String {
        fullWeekdayNames(locale: locale)[foundationZeroIndex(forISOWeekday: iso)]
    }

    /// Resolves full localized weekday name from a Foundation weekday (`1 = Sun ... 7 = Sat`).
    static func foundationWeekdayFullName(_ weekday: Int, locale: Locale = .current) -> String {
        let index = (1...7).contains(weekday) ? (weekday - 1) : 1
        return fullWeekdayNames(locale: locale)[index].localizedCapitalized
    }

    static func joinList(_ items: [String], locale: Locale = .current) -> String {
        let formatter = ListFormatter()
        formatter.locale = locale
        return formatter.string(from: items) ?? items.joined(separator: ", ")
    }

    static func formatInterval(minutes: Int) -> String {
        let clamped = max(5, minutes)
        let hours = clamped / 60
        let mins = clamped % 60
        if hours == 0 {
            return String(localized: "\(mins)m")
        }
        if mins == 0 {
            return String(localized: "\(hours)h")
        }
        return String(localized: "\(hours)h \(mins)m")
    }
}
