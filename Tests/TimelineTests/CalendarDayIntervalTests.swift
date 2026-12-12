import XCTest
@testable import Timeline

final class CalendarDayIntervalTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testEventEndingAtMidnightDoesNotOverlapFollowingDay() {
        let followingDay = CalendarDayInterval(containing: date(13, 12), calendar: calendar)
        XCTAssertFalse(followingDay.overlaps(start: date(12, 23), end: date(13, 0)))
    }

    func testEventStartingAtMidnightOverlapsFollowingDay() {
        let interval = CalendarDayInterval(containing: date(13, 12), calendar: calendar)
        XCTAssertTrue(interval.overlaps(start: date(13, 0), end: date(13, 1)))
    }

    func testEventSpanningMidnightOverlapsBothDays() {
        let previous = CalendarDayInterval(containing: date(12, 12), calendar: calendar)
        let following = CalendarDayInterval(containing: date(13, 12), calendar: calendar)
        let start = date(12, 23)
        let end = date(13, 1)
        XCTAssertTrue(previous.overlaps(start: start, end: end))
        XCTAssertTrue(following.overlaps(start: start, end: end))
    }

    func testZeroLengthEventAtMidnightDoesNotOverlapPreviousDay() {
        let previous = CalendarDayInterval(containing: date(12, 12), calendar: calendar)
        XCTAssertFalse(previous.overlaps(start: date(13, 0), end: date(13, 0)))
    }

    func testDayIntervalUses23HoursAcrossSpringDSTTransition() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let date = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12))!
        let interval = CalendarDayInterval(containing: date, calendar: stockholm)

        XCTAssertEqual(interval.start, stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 0)))
        XCTAssertEqual(interval.end, stockholm.date(from: DateComponents(year: 2026, month: 3, day: 30, hour: 0)))
        XCTAssertEqual(interval.end.timeIntervalSince(interval.start), 23 * 60 * 60)
    }

    func testDayIntervalUses25HoursAcrossAutumnDSTTransition() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let date = stockholm.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!
        let interval = CalendarDayInterval(containing: date, calendar: stockholm)

        XCTAssertEqual(interval.start, stockholm.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 0)))
        XCTAssertEqual(interval.end, stockholm.date(from: DateComponents(year: 2026, month: 10, day: 26, hour: 0)))
        XCTAssertEqual(interval.end.timeIntervalSince(interval.start), 25 * 60 * 60)
    }
}
