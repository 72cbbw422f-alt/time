import XCTest
@testable import Timeline

final class OCRSupplementaryDetailsTests: XCTestCase {
    func testExtractsExplicitSwedishLocationAndNotes() {
        let details = OCRSupplementaryDetails.extract(
            from: "Sommarkonsert\nPlats: Hudiksvalls kulturhus\nAnteckningar: Ta med biljett"
        )

        XCTAssertEqual(details.location, "Hudiksvalls kulturhus")
        XCTAssertEqual(details.notes, "Ta med biljett")
    }

    func testExtractsEnglishLabelsCaseInsensitively() {
        let details = OCRSupplementaryDetails.extract(
            from: "Meeting\nLOCATION: Main office\nNotes: Bring the signed form"
        )

        XCTAssertEqual(details.location, "Main office")
        XCTAssertEqual(details.notes, "Bring the signed form")
    }

    func testDoesNotInferUnlabelledLocationOrNotes() {
        let details = OCRSupplementaryDetails.extract(
            from: "Möte\nStorgatan 4\nTa med papper"
        )

        XCTAssertNil(details.location)
        XCTAssertNil(details.notes)
    }

    func testConflictingLocationLabelsAreRejectedAsAmbiguous() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats: Kulturhuset\nAdress: Storgatan 4"
        )

        XCTAssertNil(details.location)
    }

    func testRepeatedIdenticalLabelsRemainUnambiguous() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats: Kulturhuset\nLocation: Kulturhuset"
        )

        XCTAssertEqual(details.location, "Kulturhuset")
    }

    func testEmptyLabelValuesAreIgnored() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats:\nAnteckningar:   "
        )

        XCTAssertNil(details.location)
        XCTAssertNil(details.notes)
    }

    func testEmptyLabelDoesNotConsumeFollowingOCRLine() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats:\nHudiksvall\nAnteckningar:\nTa med biljett"
        )

        XCTAssertNil(details.location)
        XCTAssertNil(details.notes)
    }

    func testAcceptsHorizontalTabsAroundExplicitLabels() {
        let details = OCRSupplementaryDetails.extract(
            from: "\tPlats\t: \tKulturhuset\t"
        )

        XCTAssertEqual(details.location, "Kulturhuset")
    }

    func testPreservesPunctuationAndInternalSpacing() {
        let details = OCRSupplementaryDetails.extract(
            from: "Adress: Storgatan 4, 824 30 Hudiksvall"
        )

        XCTAssertEqual(details.location, "Storgatan 4, 824 30 Hudiksvall")
    }

    func testExtractsClinicLocationFromAppointmentPhrase() {
        let details = OCRSupplementaryDetails.extract(
            from: "Du har tid 13:15 den 11 januari hos Folktandvården Hudiksvall. Boka om senast 24h innan."
        )

        XCTAssertEqual(details.location, "Folktandvården Hudiksvall")
    }


    func testConflictingExplicitLocationsAreNotReplacedByInferredHosLocation() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats: Kulturhuset\\nAdress: Storgatan 4\\nMöte hos Folktandvården Hudiksvall."
        )

        XCTAssertNil(details.location)
    }

    func testEmptyExplicitLocationLabelDoesNotFallBackToInferredHosLocation() {
        let details = OCRSupplementaryDetails.extract(
            from: "Plats:\\nBesök hos Folktandvården Hudiksvall."
        )

        XCTAssertNil(details.location)
    }

}
