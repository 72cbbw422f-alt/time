import XCTest
@testable import Timeline

final class AgendaItemLocationTests: XCTestCase {
    func testStoresSelectedMapPlaceAndCoordinates() {
        let item = AgendaItem(
            title: "Möte",
            start: Date(timeIntervalSince1970: 1_800_000_000),
            detail: nil,
            locationTitle: "Hudiksvalls bibliotek, Hudiksvall",
            locationLatitude: 61.7282,
            locationLongitude: 17.1057,
            category: .work
        )

        XCTAssertEqual(item.locationTitle, "Hudiksvalls bibliotek, Hudiksvall")
        XCTAssertEqual(item.locationLatitude, 61.7282)
        XCTAssertEqual(item.locationLongitude, 17.1057)
    }

    func testLegacyDetailRemainsAvailableWithoutStructuredCoordinates() {
        let item = AgendaItem(
            title: "Äldre händelse",
            start: Date(timeIntervalSince1970: 1_800_000_000),
            detail: "Gamla platsuppgiften",
            category: .personal
        )

        XCTAssertEqual(item.detail, "Gamla platsuppgiften")
        XCTAssertNil(item.locationTitle)
        XCTAssertNil(item.locationLatitude)
        XCTAssertNil(item.locationLongitude)
    }
}
