import XCTest
@testable import Timeline

final class CalendarSelectionResolutionTests: XCTestCase {
    private let available: Set<String> = ["personal", "work"]

    func testUsesExplicitlySelectedCalendarWhenAvailable() {
        XCTAssertEqual(
            CalendarSelectionResolution.resolve(
                selectedIdentifier: "work",
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .selected("work")
        )
    }

    func testRejectsUnavailableExplicitSelectionInsteadOfFallingBack() {
        XCTAssertEqual(
            CalendarSelectionResolution.resolve(
                selectedIdentifier: "removed-calendar",
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .selectedCalendarUnavailable
        )
    }

    func testUsesSystemDefaultOnlyWhenNoCalendarWasSelected() {
        XCTAssertEqual(
            CalendarSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .systemDefault("personal")
        )
    }

    func testRejectsUnavailableSystemDefault() {
        XCTAssertEqual(
            CalendarSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: "removed-default"
            ),
            .systemDefaultUnavailable
        )
    }

    func testRejectsMissingSystemDefault() {
        XCTAssertEqual(
            CalendarSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: nil
            ),
            .systemDefaultUnavailable
        )
    }
}
