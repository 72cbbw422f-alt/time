import XCTest
@testable import Timeline

final class ISOWeekTests: XCTestCase {
    func testNewYearsDayCanBelongToPreviousISOWeekYear() throws {
        let formatter = ISOWeek.calendar
        let date = try XCTUnwrap(formatter.date(from: DateComponents(year: 2021, month: 1, day: 1)))

        XCTAssertEqual(ISOWeek.number(for: date), 53)
        XCTAssertEqual(ISOWeek.weekYear(for: date), 2020)
    }

    func testFirstMondayOf2021StartsWeekOne() throws {
        let date = try XCTUnwrap(ISOWeek.calendar.date(from: DateComponents(year: 2021, month: 1, day: 4)))

        XCTAssertEqual(ISOWeek.number(for: date), 1)
        XCTAssertEqual(ISOWeek.weekYear(for: date), 2021)
    }

    func testWeekStartsOnMonday() throws {
        let sunday = try XCTUnwrap(ISOWeek.calendar.date(from: DateComponents(year: 2026, month: 12, day: 13)))
        let start = ISOWeek.startDate(containing: sunday)

        XCTAssertEqual(ISOWeek.calendar.component(.weekday, from: start), 2)
    }

    func testLastDayOf2026BelongsToISOWeek53Of2026() throws {
        let date = try XCTUnwrap(ISOWeek.calendar.date(from: DateComponents(year: 2026, month: 12, day: 31)))

        XCTAssertEqual(ISOWeek.number(for: date), 53)
        XCTAssertEqual(ISOWeek.weekYear(for: date), 2026)
    }

    func testNewYearsDay2027StillBelongsToISOWeek53Of2026() throws {
        let date = try XCTUnwrap(ISOWeek.calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))

        XCTAssertEqual(ISOWeek.number(for: date), 53)
        XCTAssertEqual(ISOWeek.weekYear(for: date), 2026)
    }

    func testFirstMondayOf2027StartsISOWeekOne() throws {
        let date = try XCTUnwrap(ISOWeek.calendar.date(from: DateComponents(year: 2027, month: 1, day: 4)))

        XCTAssertEqual(ISOWeek.number(for: date), 1)
        XCTAssertEqual(ISOWeek.weekYear(for: date), 2027)
    }

    func test2016NewYearBoundaryUsesISOWeekYear2015() throws {
        let calendar = ISOWeek.calendar
        let newYearsEve = try XCTUnwrap(calendar.date(from: DateComponents(year: 2015, month: 12, day: 31)))
        let newYearsDay = try XCTUnwrap(calendar.date(from: DateComponents(year: 2016, month: 1, day: 1)))
        let firstMonday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2016, month: 1, day: 4)))

        XCTAssertEqual(ISOWeek.number(for: newYearsEve), 53)
        XCTAssertEqual(ISOWeek.weekYear(for: newYearsEve), 2015)
        XCTAssertEqual(ISOWeek.number(for: newYearsDay), 53)
        XCTAssertEqual(ISOWeek.weekYear(for: newYearsDay), 2015)
        XCTAssertEqual(ISOWeek.number(for: firstMonday), 1)
        XCTAssertEqual(ISOWeek.weekYear(for: firstMonday), 2016)
    }
}
