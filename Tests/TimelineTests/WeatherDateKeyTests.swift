import XCTest
@testable import Timeline

final class WeatherDateKeyTests: XCTestCase {
    func testISODateUsesStableUTCKey() throws {
        let key = try XCTUnwrap(WeatherDateKey.key(from: "2026-12-13"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = utc.dateComponents([.year, .month, .day, .hour], from: key)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 13)
        XCTAssertEqual(components.hour, 0)
    }

    func testLookupKeyUsesCalendarLocalDay() throws {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let localDate = try XCTUnwrap(stockholm.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 23)))
        let key = try XCTUnwrap(WeatherDateKey.key(for: localDate, calendar: stockholm))
        XCTAssertEqual(key, try XCTUnwrap(WeatherDateKey.key(from: "2026-12-13")))
    }

    func testInvalidISODateIsRejected() {
        let invalidDates = [
            "2026-99-99",
            "not-a-date",
            "2026--12-13",
            "2026-2-03",
            "2026-12-3",
            "2026-12-13x",
            "2026/12/13",
            " 2026-12-13",
            "2026-12-13 "
        ]
        for value in invalidDates {
            XCTAssertNil(WeatherDateKey.key(from: value), "Expected \(value) to be rejected")
        }
    }
}
