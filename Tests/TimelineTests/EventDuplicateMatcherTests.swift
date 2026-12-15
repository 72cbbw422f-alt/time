import XCTest
@testable import Timeline

final class EventDuplicateMatcherTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testMatchesSameTitleAndStartTime() {
        XCTAssertTrue(EventDuplicateMatcher.matches(
            candidateTitle: "Planeringsmöte", candidateStart: start, candidateIsAllDay: false,
            existingTitle: "Planeringsmöte", existingStart: start, existingIsAllDay: false,
            calendar: calendar
        ))
    }

    func testNormalizesCaseDiacriticsAndWhitespace() {
        XCTAssertTrue(EventDuplicateMatcher.matches(
            candidateTitle: "  Café   med Sara ", candidateStart: start, candidateIsAllDay: false,
            existingTitle: "cafe med sara", existingStart: start, existingIsAllDay: false,
            calendar: calendar
        ))
    }

    func testTimedEventsMustBeWithinFiveMinutes() {
        XCTAssertFalse(EventDuplicateMatcher.matches(
            candidateTitle: "Möte", candidateStart: start, candidateIsAllDay: false,
            existingTitle: "Möte", existingStart: start.addingTimeInterval(301), existingIsAllDay: false,
            calendar: calendar
        ))
    }

    func testAllDayEventsMatchOnlyOnSameCalendarDay() {
        let nextDay = calendar.date(byAdding: .day, value: 1, to: start)!
        XCTAssertTrue(EventDuplicateMatcher.matches(
            candidateTitle: "Konferens", candidateStart: start, candidateIsAllDay: true,
            existingTitle: "Konferens", existingStart: start.addingTimeInterval(3600), existingIsAllDay: true,
            calendar: calendar
        ))
        XCTAssertFalse(EventDuplicateMatcher.matches(
            candidateTitle: "Konferens", candidateStart: start, candidateIsAllDay: true,
            existingTitle: "Konferens", existingStart: nextDay, existingIsAllDay: true,
            calendar: calendar
        ))
    }

    func testDifferentTitlesAndAllDayModesDoNotMatch() {
        XCTAssertFalse(EventDuplicateMatcher.matches(
            candidateTitle: "Möte", candidateStart: start, candidateIsAllDay: false,
            existingTitle: "Annat möte", existingStart: start, existingIsAllDay: false,
            calendar: calendar
        ))
        XCTAssertFalse(EventDuplicateMatcher.matches(
            candidateTitle: "Möte", candidateStart: start, candidateIsAllDay: true,
            existingTitle: "Möte", existingStart: start, existingIsAllDay: false,
            calendar: calendar
        ))
    }
}
