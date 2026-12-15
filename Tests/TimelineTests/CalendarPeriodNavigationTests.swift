import XCTest
@testable import Timeline

final class CalendarPeriodNavigationTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }


    func testDecemberToJanuaryNavigationPreservesDayAndTime() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 14, minute: 25, second: 30)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: result)

        XCTAssertEqual(components.year, 2027)
        XCTAssertEqual(components.month, 1)
        XCTAssertEqual(components.day, 15)
        XCTAssertEqual(components.hour, 14)
        XCTAssertEqual(components.minute, 25)
        XCTAssertEqual(components.second, 30)
    }

    func testJanuaryToDecemberNavigationPreservesDayAndTime() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 15, hour: 14, minute: 25, second: 30)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(-1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: result)

        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 15)
        XCTAssertEqual(components.hour, 14)
        XCTAssertEqual(components.minute, 25)
        XCTAssertEqual(components.second, 30)
    }

    func testAddingOneMonthFromJanuary31ClampsToFebruary29InLeapYear() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2028, month: 1, day: 31, hour: 9)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: result)

        XCTAssertEqual(components.year, 2028)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 29)
        XCTAssertEqual(components.hour, 9)
    }

    func testAddingOneMonthFromJanuary31ClampsToLastDayOfFebruary() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 31, hour: 9)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: result)

        XCTAssertEqual(components.year, 2027)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 28)
        XCTAssertEqual(components.hour, 9)
    }

    func testAddingOneMonthFromMarch31MovesToFebruaryNotMarch() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 3, day: 31)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(-1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day], from: result)

        XCTAssertEqual(components.year, 2027)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 28)
    }

    func testAddingOneYearFromLeapDayClampsToFebruary28() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 9)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingYears(1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: result)

        XCTAssertEqual(components.year, 2025)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 28)
        XCTAssertEqual(components.hour, 9)
    }
}
