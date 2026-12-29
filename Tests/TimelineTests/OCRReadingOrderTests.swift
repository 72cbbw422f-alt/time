import XCTest
@testable import Timeline

final class OCRReadingOrderTests: XCTestCase {
    private func region(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat = 0.28) -> OCRTextRegion {
        OCRTextRegion(text: text, minX: x, maxX: x + width, minY: y, maxY: y + 0.04)
    }

    func testReadsTwoClearColumnsTopToBottomThenLeftToRight() {
        let input = [
            region("Höger nederst", x: 0.62, y: 0.18),
            region("Vänster nederst", x: 0.08, y: 0.18),
            region("Höger överst", x: 0.62, y: 0.78),
            region("Vänster överst", x: 0.08, y: 0.78)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Vänster överst", "Vänster nederst", "Höger överst", "Höger nederst"]
        )
    }

    func testKeepsSingleColumnInVerticalReadingOrder() {
        let input = [
            region("Rad tre", x: 0.12, y: 0.18),
            region("Rad ett", x: 0.12, y: 0.78),
            region("Rad två", x: 0.12, y: 0.48)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Rad ett", "Rad två", "Rad tre"]
        )
    }

    func testKeepsClearlySeparatedFullWidthHeadingBeforeTwoColumns() {
        let input = [
            region("Höger nederst", x: 0.62, y: 0.18),
            region("Vänster nederst", x: 0.08, y: 0.18),
            region("Höger överst", x: 0.62, y: 0.62),
            region("Vänster överst", x: 0.08, y: 0.62),
            region("Hela affischens rubrik", x: 0.08, y: 0.88, width: 0.84)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Hela affischens rubrik", "Vänster överst", "Vänster nederst", "Höger överst", "Höger nederst"]
        )
    }

    func testFallsBackWhenFullWidthHeadingIsBetweenColumnContent() {
        let input = [
            region("Höger nederst", x: 0.62, y: 0.18),
            region("Vänster nederst", x: 0.08, y: 0.18),
            region("Höger överst", x: 0.62, y: 0.78),
            region("Vänster överst", x: 0.08, y: 0.78),
            region("Mellanrubrik", x: 0.08, y: 0.43, width: 0.84)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Vänster överst", "Höger överst", "Mellanrubrik", "Vänster nederst", "Höger nederst"]
        )
    }

    func testDoesNotInventColumnsForSmallHorizontalGap() {
        let input = [
            region("Överst vänster", x: 0.08, y: 0.78, width: 0.32),
            region("Överst höger", x: 0.48, y: 0.78, width: 0.32),
            region("Nederst vänster", x: 0.08, y: 0.18, width: 0.32),
            region("Nederst höger", x: 0.48, y: 0.18, width: 0.32)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Överst vänster", "Överst höger", "Nederst vänster", "Nederst höger"]
        )
    }
    func testFallsBackToRowOrderForThreeClearColumnsUntilSupported() {
        let input = [
            region("Mitten nederst", x: 0.40, y: 0.18, width: 0.18),
            region("Vänster nederst", x: 0.05, y: 0.18, width: 0.18),
            region("Höger nederst", x: 0.75, y: 0.18, width: 0.18),
            region("Mitten överst", x: 0.40, y: 0.78, width: 0.18),
            region("Vänster överst", x: 0.05, y: 0.78, width: 0.18),
            region("Höger överst", x: 0.75, y: 0.78, width: 0.18)
        ]

        XCTAssertEqual(
            OCRReadingOrder.orderedTexts(from: input),
            ["Vänster överst", "Mitten överst", "Höger överst",
             "Vänster nederst", "Mitten nederst", "Höger nederst"]
        )
    }

}
