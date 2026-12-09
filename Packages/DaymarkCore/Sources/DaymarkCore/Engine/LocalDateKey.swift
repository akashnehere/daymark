import Foundation

/// A timezone-safe local calendar day represented as `"YYYY-MM-DD"`.
///
/// Using explicit year/month/day components rather than UTC timestamps ensures
/// daily logs and streaks never shift across midnight during travel or DST changes.
public struct LocalDateKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let rawValue: String
    public let year: Int
    public let month: Int
    public let day: Int

    public var description: String { rawValue }

    private static let utcGregorian: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    public init(date: Date = .now, calendar: Calendar = .current) {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        self.year = y
        self.month = m
        self.day = d
        self.rawValue = Self.format(year: y, month: m, day: d)
    }

    public init?(year: Int, month: Int, day: Int) {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else {
            return nil
        }
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        guard let date = Self.utcGregorian.date(from: comps) else {
            return nil
        }
        let roundTrip = Self.utcGregorian.dateComponents([.year, .month, .day], from: date)
        guard roundTrip.year == year, roundTrip.month == month, roundTrip.day == day else {
            return nil
        }
        self.year = year
        self.month = month
        self.day = day
        self.rawValue = Self.format(year: year, month: month, day: day)
    }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else {
            return nil
        }
        self.init(year: y, month: m, day: d)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = LocalDateKey(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid LocalDateKey string '\(raw)'; expected YYYY-MM-DD"
            )
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    /// Converts back to local `startOfDay` in `calendar`.
    public func startOfDay(in calendar: Calendar = .current) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        return calendar.date(from: comps) ?? Date()
    }

    /// Adds calendar days cleanly using UTC Gregorian noon to avoid DST 23h/25h drift.
    public func addingDays(_ delta: Int) -> LocalDateKey {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        let base = Self.utcGregorian.date(from: comps)!
        let shifted = Self.utcGregorian.date(byAdding: .day, value: delta, to: base)!
        let out = Self.utcGregorian.dateComponents([.year, .month, .day], from: shifted)
        return LocalDateKey(year: out.year!, month: out.month!, day: out.day!)!
    }

    /// ISO weekday: `1` = Monday ... `7` = Sunday.
    public var isoWeekday: Int {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        let date = Self.utcGregorian.date(from: comps)!
        let foundationWeekday = Self.utcGregorian.component(.weekday, from: date) // 1=Sun ... 7=Sat
        return ((foundationWeekday + 5) % 7) + 1
    }

    /// Foundation weekday (`1` = Sunday ... `7` = Saturday).
    public var foundationWeekday: Int {
        (isoWeekday % 7) + 1
    }

    /// Returns the first day of the week containing `self`.
    /// - Parameter firstWeekday: Foundation weekday (`1` = Sunday, `2` = Monday).
    public func startOfWeek(firstWeekday: Int = 2) -> LocalDateKey {
        let clamped = (1...7).contains(firstWeekday) ? firstWeekday : 2
        let offset = (foundationWeekday - clamped + 7) % 7
        return addingDays(-offset)
    }

    /// Signed integer calendar day difference (`to - from`).
    public static func daysBetween(_ from: LocalDateKey, _ to: LocalDateKey) -> Int {
        var fromComps = DateComponents(year: from.year, month: from.month, day: from.day, hour: 12)
        fromComps.calendar = utcGregorian
        var toComps = DateComponents(year: to.year, month: to.month, day: to.day, hour: 12)
        toComps.calendar = utcGregorian
        let start = utcGregorian.date(from: fromComps)!
        let end = utcGregorian.date(from: toComps)!
        return utcGregorian.dateComponents([.day], from: start, to: end).day ?? 0
    }

    public static func < (lhs: LocalDateKey, rhs: LocalDateKey) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    private static func format(year: Int, month: Int, day: Int) -> String {
        let y = String(format: "%04d", year)
        let m = String(format: "%02d", month)
        let d = String(format: "%02d", day)
        return "\(y)-\(m)-\(d)"
    }
}
