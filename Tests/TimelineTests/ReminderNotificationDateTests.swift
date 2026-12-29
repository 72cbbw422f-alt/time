import XCTest
@testable import Timeline

final class ReminderNotificationDateTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testDateOnlyReminderSchedulesAtNineInTheMorning() throws {
        let dueDate = date(2026, 12, 12, 0)
        let result = try XCTUnwrap(ReminderNotificationDate.resolve(dueDate: dueDate, hasTime: false, calendar: calendar))
        XCTAssertEqual(result, date(2026, 12, 12, 9))
    }

    func testTimedMidnightReminderKeepsMidnight() throws {
        let dueDate = date(2026, 12, 12, 0)
        let result = try XCTUnwrap(ReminderNotificationDate.resolve(dueDate: dueDate, hasTime: true, calendar: calendar))
        XCTAssertEqual(result, dueDate)
    }

    func testTimedReminderKeepsItsExactTime() throws {
        let dueDate = date(2026, 12, 12, 14, 35)
        let result = try XCTUnwrap(ReminderNotificationDate.resolve(dueDate: dueDate, hasTime: true, calendar: calendar))
        XCTAssertEqual(result, dueDate)
    }

    func testDateOnlyDueDateComponentsOmitClockTime() {
        let components = ReminderDueDateComponents.make(
            from: date(2026, 12, 12, 0),
            hasTime: false,
            calendar: calendar
        )
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 12)
        XCTAssertNil(components.hour)
        XCTAssertNil(components.minute)
    }

    func testTimedMidnightDueDateComponentsPreserveExplicitMidnight() {
        let components = ReminderDueDateComponents.make(
            from: date(2026, 12, 12, 0),
            hasTime: true,
            calendar: calendar
        )
        XCTAssertEqual(components.hour, 0)
        XCTAssertEqual(components.minute, 0)
    }


    func testDateOnlyReminderDueTodayIsNotOverdue() {
        let now = date(2026, 12, 12, 15)
        let due = date(2026, 12, 12, 0)
        XCTAssertEqual(ReminderDueDateGroup.classify(dueDate: due, hasTime: false, now: now, calendar: calendar), .today)
    }

    func testTimedReminderEarlierTodayIsOverdue() {
        let now = date(2026, 12, 12, 15)
        let due = date(2026, 12, 12, 14)
        XCTAssertEqual(ReminderDueDateGroup.classify(dueDate: due, hasTime: true, now: now, calendar: calendar), .overdue)
    }

    func testTimedReminderLaterTodayRemainsToday() {
        let now = date(2026, 12, 12, 15)
        let due = date(2026, 12, 12, 16)
        XCTAssertEqual(ReminderDueDateGroup.classify(dueDate: due, hasTime: true, now: now, calendar: calendar), .today)
    }

    func testDateOnlyReminderFromPreviousDayIsOverdue() {
        let now = date(2026, 12, 12, 0)
        let due = date(2026, 12, 11, 0)
        XCTAssertEqual(ReminderDueDateGroup.classify(dueDate: due, hasTime: false, now: now, calendar: calendar), .overdue)
    }

    func testUndatedReminderHasItsOwnGroup() {
        XCTAssertEqual(ReminderDueDateGroup.classify(dueDate: nil, hasTime: false, now: date(2026, 12, 12, 15), calendar: calendar), .undated)
    }

    func testDateOnlyReminderSchedulesAtNineOnSpringDstTransition() throws {
        let dueDate = date(2026, 3, 29, 0)
        let result = try XCTUnwrap(ReminderNotificationDate.resolve(
            dueDate: dueDate,
            hasTime: false,
            calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 3, 29, 9))
        XCTAssertEqual(calendar.timeZone.secondsFromGMT(for: result), 2 * 60 * 60)
    }

    func testDateOnlyReminderSchedulesAtNineOnAutumnDstTransition() throws {
        let dueDate = date(2026, 10, 25, 0)
        let result = try XCTUnwrap(ReminderNotificationDate.resolve(
            dueDate: dueDate,
            hasTime: false,
            calendar: calendar
        ))
        XCTAssertEqual(result, date(2026, 10, 25, 9))
        XCTAssertEqual(calendar.timeZone.secondsFromGMT(for: result), 1 * 60 * 60)
    }

}
