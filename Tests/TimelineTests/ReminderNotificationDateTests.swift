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

}
