import Foundation
import Testing
@testable import DaymarkCore

@Suite("LocalDateKey")
struct LocalDateKeyTests {
    @Test("Validates leap years and rejects invalid calendar dates")
    func validation() {
        #expect(LocalDateKey(rawValue: "2024-02-29") != nil)
        #expect(LocalDateKey(rawValue: "2025-02-29") == nil)
        #expect(LocalDateKey(rawValue: "2026-13-01") == nil)
        #expect(LocalDateKey(rawValue: "2026-12-9") == nil)
        #expect(LocalDateKey(rawValue: "bad-date") == nil)
    }

    @Test("Steps cleanly across month and year boundaries")
    func stepping() throws {
        let dec31 = try #require(LocalDateKey(rawValue: "2026-12-31"))
        let jan1 = dec31.addingDays(1)
        #expect(jan1.rawValue == "2027-01-01")
        #expect(jan1.addingDays(-1) == dec31)
        #expect(LocalDateKey.daysBetween(dec31, jan1) == 1)

        let leap = try #require(LocalDateKey(rawValue: "2024-02-28"))
        #expect(leap.addingDays(1).rawValue == "2024-02-29")
        #expect(leap.addingDays(2).rawValue == "2024-03-01")
    }

    @Test("Computes ISO weekday and week start accurately")
    func weekdaysAndWeekStart() throws {
        // 2026-12-09 is Wednesday (ISO weekday 3)
        let wed = try #require(LocalDateKey(rawValue: "2026-12-09"))
        #expect(wed.isoWeekday == 3)
        #expect(wed.startOfWeek(firstWeekday: 2).rawValue == "2026-12-07") // Monday
        #expect(wed.startOfWeek(firstWeekday: 1).rawValue == "2026-12-06") // Sunday

        let sun = try #require(LocalDateKey(rawValue: "2026-12-13"))
        #expect(sun.isoWeekday == 7)
        #expect(sun.startOfWeek(firstWeekday: 2).rawValue == "2026-12-07")
        #expect(sun.startOfWeek(firstWeekday: 1).rawValue == "2026-12-13")
    }

    @Test("Encodes and decodes as YYYY-MM-DD JSON string")
    func codableRoundTrip() throws {
        let key = try #require(LocalDateKey(rawValue: "2026-12-09"))
        let data = try JSONEncoder().encode(key)
        #expect(String(data: data, encoding: .utf8) == "\"2026-12-09\"")
        let decoded = try JSONDecoder().decode(LocalDateKey.self, from: data)
        #expect(decoded == key)
    }
}
