import XCTest
@testable import Timeline

final class SmartAvailabilityCalculatorTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return value
    }

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: hour, minute: minute))!
    }

    private func event(_ start: Date, _ end: Date) -> AgendaItem {
        AgendaItem(title: "Test", start: start, end: end, category: .work)
    }

    func testFindsFirstGapLongerThanMinimum() {
        let events = [event(date(9), date(10)), event(date(11), date(12))]
        let result = SmartAvailabilityCalculator.nextWindow(events: events, now: date(8), calendar: calendar)

        XCTAssertEqual(result?.start, date(8))
        XCTAssertEqual(result?.end, date(9))
    }

    func testMergesOverlappingEventsBeforeFindingGap() {
        let events = [event(date(9), date(10, 30)), event(date(10), date(11)), event(date(12), date(13))]
        let result = SmartAvailabilityCalculator.nextWindow(events: events, now: date(9, 30), calendar: calendar)

        XCTAssertEqual(result?.start, date(11))
        XCTAssertEqual(result?.end, date(12))
    }

    func testIgnoresEventsThatHaveAlreadyEnded() {
        let events = [event(date(8), date(9))]
        let result = SmartAvailabilityCalculator.nextWindow(events: events, now: date(9, 15), calendar: calendar)

        XCTAssertEqual(result?.start, date(9, 15))
        XCTAssertEqual(result?.end, date(18))
    }

    func testDoesNotReturnShortGap() {
        let events = [event(date(9), date(10)), event(date(10, 30), date(11))]
        let result = SmartAvailabilityCalculator.nextWindow(events: events, now: date(9), calendar: calendar)

        XCTAssertEqual(result?.start, date(11))
        XCTAssertEqual(result?.end, date(18))
    }

    func testIncludesEventThatStartedPreviousDayAndContinuesToday() {
        let previousDay = calendar.date(byAdding: .day, value: -1, to: date(23))!
        let overnight = AgendaItem(title: "Övernattande", start: previousDay, end: date(9, 30), category: .work)
        let result = SmartAvailabilityCalculator.nextWindow(events: [overnight], now: date(8), calendar: calendar)

        XCTAssertEqual(result?.start, date(9, 30))
        XCTAssertEqual(result?.end, date(18))
    }

    func testReturnsNilWhenDayIsFullyBooked() {
        let events = [event(date(8), date(18))]
        XCTAssertNil(SmartAvailabilityCalculator.nextWindow(events: events, now: date(8), calendar: calendar))
    }

    func testAllDayWithoutEndBlocksSpringDSTCalendarDay() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let start = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 0))!
        let noon = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12))!
        let allDay = AgendaItem(title: "Heldag", start: start, category: .work, isAllDay: true)

        XCTAssertNil(SmartAvailabilityCalculator.nextWindow(events: [allDay], now: noon, calendar: stockholm))
    }
}
