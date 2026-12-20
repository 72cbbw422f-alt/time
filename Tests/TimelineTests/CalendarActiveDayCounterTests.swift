import XCTest
@testable import Timeline

final class CalendarActiveDayCounterTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testCountsOnlyDaysInsideSelectedMonthForLongRunningEvent() {
        let event = AgendaItem(
            title: "Långt intervall",
            start: date(1900, 1, 1),
            end: date(2100, 1, 1),
            category: .personal
        )

        XCTAssertEqual(CalendarActiveDayCounter.count([event], in: date(2026, 12, 1), calendar: calendar), 31)
    }

    func testDoesNotCountMonthWhenEventEndsAtItsStart() {
        let event = AgendaItem(
            title: "December",
            start: date(2026, 12, 1),
            end: date(2027, 1, 1),
            category: .personal
        )

        XCTAssertEqual(CalendarActiveDayCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 0)
    }

    func testCountsOverlappingEventsAsDistinctActiveDays() {
        let first = AgendaItem(
            title: "Första",
            start: date(2026, 12, 2),
            end: date(2026, 12, 5),
            category: .personal
        )
        let second = AgendaItem(
            title: "Andra",
            start: date(2026, 12, 4),
            end: date(2026, 12, 7),
            category: .personal
        )

        XCTAssertEqual(CalendarActiveDayCounter.count([first, second], in: date(2026, 12, 1), calendar: calendar), 5)
    }

    func testAllDayEventWithoutEndCountsOneDay() {
        let event = AgendaItem(
            title: "Heldag",
            start: date(2026, 12, 31),
            category: .personal,
            isAllDay: true
        )

        XCTAssertEqual(CalendarActiveDayCounter.count([event], in: date(2026, 12, 1), calendar: calendar), 1)
        XCTAssertEqual(CalendarActiveDayCounter.count([event], in: date(2027, 1, 1), calendar: calendar), 0)
    }
}
