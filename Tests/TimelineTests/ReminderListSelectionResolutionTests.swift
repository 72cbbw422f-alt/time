import XCTest
@testable import Timeline

final class ReminderListSelectionResolutionTests: XCTestCase {
    private let available: Set<String> = ["personal", "work"]

    func testUsesExplicitlySelectedListWhenAvailable() {
        XCTAssertEqual(
            ReminderListSelectionResolution.resolve(
                selectedIdentifier: "work",
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .selected("work")
        )
    }

    func testRejectsUnavailableExplicitListInsteadOfFallingBack() {
        XCTAssertEqual(
            ReminderListSelectionResolution.resolve(
                selectedIdentifier: "deleted-list",
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .selectedListUnavailable
        )
    }

    func testUsesSystemDefaultOnlyWhenNoListWasSelected() {
        XCTAssertEqual(
            ReminderListSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: "personal"
            ),
            .systemDefault("personal")
        )
    }

    func testRejectsUnavailableSystemDefault() {
        XCTAssertEqual(
            ReminderListSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: "deleted-default"
            ),
            .systemDefaultUnavailable
        )
    }

    func testRejectsMissingSystemDefault() {
        XCTAssertEqual(
            ReminderListSelectionResolution.resolve(
                selectedIdentifier: nil,
                availableIdentifiers: available,
                defaultIdentifier: nil
            ),
            .systemDefaultUnavailable
        )
    }
}
