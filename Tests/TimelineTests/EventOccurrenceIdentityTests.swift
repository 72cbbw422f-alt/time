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

    func testStableIDIgnoresSubsecondEventKitPrecisionChanges() {\n        let first = EventOccurrenceIdentity(\n            eventIdentifier: "event-123",\n            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000.1)\n        )\n        let second = EventOccurrenceIdentity(\n            eventIdentifier: "event-123",\n            occurrenceDate: Date(timeIntervalSince1970: 1_800_000_000.4)\n        )\n\n        XCTAssertEqual(first.stableID, second.stableID)\n    }\n\n    func testMatchesSameOccurrenceWithinTolerance() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let identity = EventOccurrenceIdentity(eventIdentifier: "event-123", occurrenceDate: date)

        XCTAssertTrue(identity.matches(
            eventIdentifier: "event-123",
            occurrenceDate: date.addingTimeInterval(0.5)
        ))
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

