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

    func testAllDayRangeCoversOneLocalCalendarDay() throws {
        let range = try XCTUnwrap(AgendaEventTimeRange.allDay(on: date(12, 14), calendar: calendar))
        XCTAssertEqual(range.start, date(12, 0))
        XCTAssertEqual(range.end, date(13, 0))
    }

    func testAllDayRangeUses23HoursOnSpringDSTDay() throws {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let selectedDay = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12))!
        let range = try XCTUnwrap(AgendaEventTimeRange.allDay(on: selectedDay, calendar: stockholm))
        XCTAssertEqual(range.end.timeIntervalSince(range.start), 23 * 60 * 60)
    }

    func testAllDayRangeUses25HoursOnAutumnDSTDay() throws {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let selectedDay = stockholm.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!
        let range = try XCTUnwrap(AgendaEventTimeRange.allDay(on: selectedDay, calendar: stockholm))
        XCTAssertEqual(range.end.timeIntervalSince(range.start), 25 * 60 * 60)
    }

    func testEqualClockTimesAreRejectedAsAmbiguous() {
        XCTAssertNil(AgendaEventTimeRange.make(
            date: date(12, 0),
            startTime: date(12, 9),
            endTime: date(12, 9),
            calendar: calendar
        ))
    }
    func testNonexistentSpringDSTTimeMovesForwardPreservingMinutes() throws {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let selectedDay = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12))!
        let startTime = stockholm.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 2, minute: 30))!
        let endTime = stockholm.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 4))!

        let range = try XCTUnwrap(AgendaEventTimeRange.make(
            date: selectedDay,
            startTime: startTime,
            endTime: endTime,
            calendar: stockholm
        ))
        let components = stockholm.dateComponents([.hour, .minute], from: range.start)
        XCTAssertEqual(components.hour, 3)
        XCTAssertEqual(components.minute, 30)
    }

    func testRepeatedAutumnDSTTimeUsesFirstOccurrence() throws {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let selectedDay = stockholm.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!
        let startTime = stockholm.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 2, minute: 30))!
        let endTime = stockholm.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 3, minute: 30))!

        let range = try XCTUnwrap(AgendaEventTimeRange.make(
            date: selectedDay,
            startTime: startTime,
            endTime: endTime,
            calendar: stockholm
        ))
        XCTAssertEqual(stockholm.timeZone.secondsFromGMT(for: range.start), 2 * 60 * 60)
        XCTAssertEqual(stockholm.timeZone.secondsFromGMT(for: range.end), 60 * 60)
        XCTAssertEqual(range.end.timeIntervalSince(range.start), 2 * 60 * 60)
    }
}

