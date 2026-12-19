import XCTest
@testable import Timeline

final class EventOccurrenceIdentityTests: XCTestCase {
    func testRecurringOccurrencesHaveDifferentStableIDs() {
        let identifier = "event-123"
        let first = EventOccurrenceIdentity(
            eventIdentifier: identifier,
            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let second = EventOccurrenceIdentity(
            eventIdentifier: identifier,
            occurrenceDate: Date(timeIntervalSince1970: 1_800_086_400)
        )

        XCTAssertNotEqual(first.stableID, second.stableID)
    }

    func testNonRecurringEventUsesEventIdentifierAsStableID() {
        let identity = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: nil)

        XCTAssertEqual(identity.stableID, "event-123")
    }

    func testStableIDIgnoresSubsecondEventKitPrecisionChanges() {
        let first = EventOccurrenceIdentity(
            eventIdentifier: "event-123",
            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000.1)
        )
        let second = EventOccurrenceIdentity(
            eventIdentifier: "event-123",
            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000.4)
        )

        XCTAssertEqual(first.stableID, second.stableID)
    }

    func testMatchingUsesSameCanonicalSecondAsStableID() {
        let firstDate = Date(timeIntervalSince1970: 1_800_000_000.6)
        let secondDate = Date(timeIntervalSince1970: 1_800_000_000.9)
        let identity = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: firstDate)
        let candidate = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: secondDate)

        XCTAssertEqual(identity.stableID, candidate.stableID)
        XCTAssertTrue(identity.matches(eventIdentifier: "event-123", occurrenceDate: secondDate))
    }

    func testMatchingRejectsDatesInDifferentCanonicalSeconds() {
        let firstDate = Date(timeIntervalSince1970: 1_800_000_000.4)
        let secondDate = Date(timeIntervalSince1970: 1_800_000_000.6)
        let identity = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: firstDate)
        let candidate = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: secondDate)

        XCTAssertNotEqual(identity.stableID, candidate.stableID)
        XCTAssertFalse(identity.matches(eventIdentifier: "event-123", occurrenceDate: secondDate))
    }

    func testDoesNotMatchDifferentOccurrenceOrDifferentEvent() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let identity = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: date)

        XCTAssertFalse(identity.matches(
            eventIdentifier: "event-123",
            occurrenceDate: date.addingTimeInterval(2)
        ))
        XCTAssertFalse(identity.matches(
            eventIdentifier: "event-other",
            occurrenceDate: date
        ))
    }

    func testDoesNotTreatRecurringAndNonRecurringIdentityAsEquivalent() {
        let recurring = EventOccurrenceIdentity(
            eventIdentifier: "event-123",
            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000)
        )

        XCTAssertFalse(recurring.matches(eventIdentifier: "event-123", occurrenceDate: nil))
    }
    func testDetachedOccurrenceIsStillRecognizedAsRecurring() {
        let item = AgendaItem(
            title: "Flyttat möte",
            start: Date(timeIntervalSince1970: 1_800_000_000),
            end: Date(timeIntervalSince1970: 1_800_003_600),
            category: .work,
            isDetachedOccurrence: true
        )
        XCTAssertTrue(item.isRecurringOccurrence)
    }

    func testOrdinaryEventIsNotRecognizedAsRecurring() {
        let item = AgendaItem(
            title: "Engångsmöte",
            start: Date(timeIntervalSince1970: 1_800_000_000),
            end: Date(timeIntervalSince1970: 1_800_003_600),
            category: .work
        )
        XCTAssertFalse(item.isRecurringOccurrence)
    }
}

