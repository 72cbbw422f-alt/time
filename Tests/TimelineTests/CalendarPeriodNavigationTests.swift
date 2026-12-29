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

    func testPlanningIntervalIncludesEventThatStartedBeforeInterval() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 22)))
        let end = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 2)))
        let intervalStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let intervalEnd = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 16)))
        let event = AgendaItem(title: "Nattpass", start: start, end: end, category: .work)

        XCTAssertTrue(PlanningEventInterval.overlaps(event, intervalStart: intervalStart, intervalEnd: intervalEnd, calendar: calendar))
    }

    func testPlanningIntervalExcludesEventEndingExactlyAtIntervalStart() throws {
        let intervalStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let eventStart = intervalStart.addingTimeInterval(-3600)
        let event = AgendaItem(title: "Tidigare", start: eventStart, end: intervalStart, category: .work)

        XCTAssertFalse(PlanningEventInterval.overlaps(event, intervalStart: intervalStart, intervalEnd: intervalStart.addingTimeInterval(86400), calendar: calendar))
    }

    func testPlanningIntervalExcludesEventStartingExactlyAtIntervalEnd() throws {
        let intervalStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let intervalEnd = intervalStart.addingTimeInterval(86400)
        let event = AgendaItem(title: "Nästa dag", start: intervalEnd, end: intervalEnd.addingTimeInterval(3600), category: .work)

        XCTAssertFalse(PlanningEventInterval.overlaps(event, intervalStart: intervalStart, intervalEnd: intervalEnd, calendar: calendar))
    }

    func testPlanningIntervalRejectsEmptyOrReversedInterval() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let event = AgendaItem(title: "Möte", start: start, end: start.addingTimeInterval(3600), category: .work)

        XCTAssertFalse(PlanningEventInterval.overlaps(event, intervalStart: start, intervalEnd: start, calendar: calendar))
        XCTAssertFalse(PlanningEventInterval.overlaps(event, intervalStart: start.addingTimeInterval(3600), intervalEnd: start, calendar: calendar))
    }


    func testSmartAvailabilityIncludesOvernightEventThatEndsToday() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let overnightStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 23)))
        let overnightEnd = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8, minute: 30)))
        let event = AgendaItem(title: "Nattpass", start: overnightStart, end: overnightEnd, category: .work)

        let window = SmartAvailabilityCalculator.nextWindow(events: [event], now: now, calendar: calendar)

        XCTAssertEqual(window?.start, overnightEnd)
    }

    func testSmartAvailabilityTreatsAllDayEventAsBusyForTheWholeDay() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let dayEnd = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 16)))
        let event = AgendaItem(
            title: "Heldag",
            start: try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15))),
            end: dayEnd,
            category: .work,
            isAllDay: true
        )

        let window = SmartAvailabilityCalculator.nextWindow(events: [event], now: now, calendar: calendar)

        XCTAssertNil(window)
    }

    func testSmartAvailabilityUsesFullDayFallbackWhenAllDayEventHasNoEnd() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let eventStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let event = AgendaItem(title: "Heldag utan sluttid", start: eventStart, category: .work, isAllDay: true)

        let window = SmartAvailabilityCalculator.nextWindow(events: [event], now: now, calendar: calendar)

        XCTAssertNil(window)
    }

    func testSmartAvailabilityAcceptsExactlyMinimumDurationBeforeNextEvent() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let nextEventStart = now.addingTimeInterval(45 * 60)
        let event = AgendaItem(title: "Möte", start: nextEventStart, end: nextEventStart.addingTimeInterval(3600), category: .work)

        let window = SmartAvailabilityCalculator.nextWindow(events: [event], now: now, calendar: calendar)

        XCTAssertEqual(window?.start, now)
        XCTAssertEqual(window?.end, nextEventStart)
    }

    func testSmartAvailabilityReturnsNilWhenDayIsFullyBooked() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let dayEnd = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 18)))
        let event = AgendaItem(title: "Heldag", start: now, end: dayEnd, category: .work)

        let window = SmartAvailabilityCalculator.nextWindow(events: [event], now: now, calendar: calendar)

        XCTAssertNil(window)
    }


    func testSmartAvailabilityMergesOverlappingEventsWithoutInventingFreeTime() throws {
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        let firstStart = now.addingTimeInterval(30 * 60)
        let firstEnd = now.addingTimeInterval(90 * 60)
        let secondStart = now.addingTimeInterval(60 * 60)
        let secondEnd = now.addingTimeInterval(120 * 60)
        let first = AgendaItem(title: "Möte 1", start: firstStart, end: firstEnd, category: .work)
        let second = AgendaItem(title: "Möte 2", start: secondStart, end: secondEnd, category: .work)

        let window = SmartAvailabilityCalculator.nextWindow(
            events: [second, first],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(window?.start, now.addingTimeInterval(120 * 60))
    }

    func testAddingOneMonthAcrossDecember31PreservesDayAndAdvancesYear() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 9)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: result)

        XCTAssertEqual(components.year, 2027)
        XCTAssertEqual(components.month, 1)
        XCTAssertEqual(components.day, 31)
        XCTAssertEqual(components.hour, 9)
    }

    func testAddingOneMonthBackwardsAcrossJanuary31PreservesDayAndYearBoundary() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 31, hour: 9)))
        let result = try XCTUnwrap(CalendarPeriodNavigation.addingMonths(-1, to: start, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: result)

        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 31)
        XCTAssertEqual(components.hour, 9)
    }
}
