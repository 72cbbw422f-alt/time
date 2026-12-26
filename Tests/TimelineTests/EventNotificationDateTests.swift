import XCTest
@testable import Timeline

final class EventNotificationDateTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testTimedEventUsesConfiguredLeadTime() throws {
        let start = date(2026, 12, 13, 14, 30)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start, isAllDay: false, leadTimeMinutes: 15, calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 12, 13, 14, 15))
    }

    func testTimedEventSupportsSixtyMinuteLeadTime() throws {
        let start = date(2026, 12, 13, 14, 30)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start, isAllDay: false, leadTimeMinutes: 60, calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 12, 13, 13, 30))
    }

    func testTimedEventRejectsNegativeLeadTime() {
        let start = date(2026, 12, 13, 14, 30)
        XCTAssertNil(EventNotificationDate.resolve(
            start: start, isAllDay: false, leadTimeMinutes: -1, calendar: calendar
        ))
    }

    func testAllDayEventSchedulesAtNineLocalTime() throws {
        let start = date(2026, 12, 13, 0)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start, isAllDay: true, leadTimeMinutes: 15, calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 12, 13, 9))
    }

    func testAllDayEventUsesItsCalendarDayEvenWhenStartContainsTime() throws {
        let start = date(2026, 12, 13, 18, 45)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start, isAllDay: true, leadTimeMinutes: 30, calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 12, 13, 9))
    }

    func testAllDayNotificationRespectsStockholmSpringDstOffset() throws {
        let start = date(2026, 3, 29, 0)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start, isAllDay: true, leadTimeMinutes: 15, calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 3, 29, 9))
        XCTAssertEqual(calendar.timeZone.secondsFromGMT(for: result), 2 * 60 * 60)
    }
    func testAllDayNotificationRespectsStockholmAutumnDstOffset() throws {
        let start = date(2026, 10, 25, 0)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start,
            isAllDay: true,
            leadTimeMinutes: 15,
            calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 10, 25, 9))
        XCTAssertEqual(calendar.timeZone.secondsFromGMT(for: result), 1 * 60 * 60)
    }

    func testTimedEventAllowsZeroMinuteLeadTime() throws {
        let start = date(2026, 12, 13, 14, 30)
        let result = try XCTUnwrap(EventNotificationDate.resolve(
            start: start,
            isAllDay: false,
            leadTimeMinutes: 0,
            calendar: calendar
        ))
        XCTAssertEqual(result, start)
    }

}
