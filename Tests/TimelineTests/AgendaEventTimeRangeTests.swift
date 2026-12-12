import XCTest
@testable import Timeline

final class AgendaEventTimeRangeTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testBuildsSameDayEventRange() throws {
        let range = try XCTUnwrap(AgendaEventTimeRange.make(
            date: date(12, 0),
            startTime: date(12, 9),
            endTime: date(12, 10, 30),
            calendar: calendar
        ))
        XCTAssertEqual(range.start, date(12, 9))
        XCTAssertEqual(range.end, date(12, 10, 30))
    }

    func testEarlierEndTimeCreatesOvernightRange() throws {
        let range = try XCTUnwrap(AgendaEventTimeRange.make(
            date: date(12, 0),
            startTime: date(12, 23),
            endTime: date(12, 1, 30),
            calendar: calendar
        ))
        XCTAssertEqual(range.start, date(12, 23))
        XCTAssertEqual(range.end, date(13, 1, 30))
    }

    func testEqualClockTimesAreRejectedAsAmbiguous() {
        XCTAssertNil(AgendaEventTimeRange.make(
            date: date(12, 0),
            startTime: date(12, 9),
            endTime: date(12, 9),
            calendar: calendar
        ))
    }
}
