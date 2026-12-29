import XCTest
@testable import Timeline

final class CalendarMonthEventCounterTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testMultiDayEventIsCountedInEveryMonthItIntersectsAcrossYearBoundary() {
        let event = AgendaItem(
            title: "Nyår",
            start: date(2026, 12, 30, 18),
            end: date(2027, 1, 2, 9),
            category: .personal
        )

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2026, 12, 1), calendar: calendar), 1)
        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 1)
        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 2, 1), calendar: calendar), 0)
    }

    func testEventEndingExactlyAtMonthStartIsNotCountedInFollowingMonth() {
        let event = AgendaItem(
            title: "December",
            start: date(2026, 12, 31, 12),
            end: date(2027, 1, 1),
            category: .personal
        )

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 0)
    }

    func testEventStartingExactlyAtMonthEndIsNotCountedInPreviousMonth() {
        let event = AgendaItem(
            title: "Januari",
            start: date(2027, 2, 1),
            end: date(2027, 2, 1, 1),
            category: .personal
        )

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 0)
    }

    func testEventStartingAtMonthStartIsCounted() {
        let event = AgendaItem(
            title: "Första dagen",
            start: date(2027, 1, 1),
            end: date(2027, 1, 1, 1),
            category: .personal
        )

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 1)
    }

    func testAllDayEventWithoutEndUsesCalendarDayFallback() {
        let event = AgendaItem(
            title: "Heldag",
            start: date(2027, 1, 31),
            category: .personal,
            isAllDay: true
        )

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 1)
        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: date(2027, 2, 1), calendar: calendar), 0)
    }

    func testEmptyMonthHasZeroEvents() {
        XCTAssertEqual(CalendarMonthEventCounter.count([], in: date(2027, 1, 1), calendar: calendar), 0)
    }

    func testAllDayEventOnSpringDSTMonthEndDoesNotLeakIntoNextMonth() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let start = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 31, hour: 0))!
        let april = stockholm.date(from: DateComponents(year: 2026, month: 4, day: 1))!
        let event = AgendaItem(title: "Heldag", start: start, category: .personal, isAllDay: true)

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: start, calendar: stockholm), 1)
        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: april, calendar: stockholm), 0)
    }

    func testAllDayEventOnAutumnDSTMonthEndDoesNotLeakIntoNextMonth() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let start = stockholm.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 0))!
        let november = stockholm.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let event = AgendaItem(title: "Heldag", start: start, category: .personal, isAllDay: true)

        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: start, calendar: stockholm), 1)
        XCTAssertEqual(CalendarMonthEventCounter.count([event], in: november, calendar: stockholm), 0)
    }
}
