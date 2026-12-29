import XCTest
@testable import Timeline

final class NaturalLanguageEventParserTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func referenceDate() -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 10))!
    }

    func testParsesSwedishTomorrowAndTime() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Fika med Sara imorgon 16:00", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Fika med Sara")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 16)))
        XCTAssertEqual(draft.end, calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 17)))
    }

    func testParsesTodayAndDotSeparatedTime() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Lunch idag 12.30", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Lunch")
        XCTAssertEqual(calendar.component(.hour, from: draft.start), 12)
        XCTAssertEqual(calendar.component(.minute, from: draft.start), 30)
    }

    func testParsesEnglishTomorrow() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar, locale: Locale(identifier: "en_US"))
        let draft = try XCTUnwrap(parser.parse("Coffee tomorrow 09:15", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Coffee")
        XCTAssertEqual(calendar.component(.day, from: draft.start), 14)
    }

    func testParsesSwedishNumericDateWithExplicitYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Tandläkare 15/12/2026 08:45", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Tandläkare")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8, minute: 45)))
    }

    func testParsesISODateWithExplicitYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Möte 2027-01-08 13:00", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Möte")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 8, hour: 13)))
    }

    func testRejectsNumericDateWithoutYearForManualConfirmation() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("Tandläkare 15/12 08:45", relativeTo: referenceDate()))
        XCTAssertNil(parser.parse("Tandläkare 15.12 08:45", relativeTo: referenceDate()))
        XCTAssertNil(parser.parse("Tandläkare 15-12 08:45", relativeTo: referenceDate()))
    }

    func testRejectsInvalidExplicitDate() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("Möte 31/02/2026 13:00", relativeTo: referenceDate()))
    }

    func testParsesDotSeparatedSwedishDateWithExplicitYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Utvecklingssamtal 08.01.2027 09:30", relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Utvecklingssamtal")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 8, hour: 9, minute: 30)))
    }

    func testRejectsInvalidISODate() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("Möte 2027-02-29 13:00", relativeTo: referenceDate()))
    }

    func testParsesLeapDayWithExplicitYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Planering 2028-02-29 13:00", relativeTo: referenceDate()))
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2028, month: 2, day: 29, hour: 13)))
    }

    func testParsesMultipleIndependentOCRLinesAndIgnoresUnrecognizedText() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let drafts = parser.parseMultiple(
            "Planeringsmöte imorgon 09:00\nAdress: Storgatan 4\nLunch med Anna 15/12/2026 12:30\nPlaneringsmöte imorgon 09:00",
            relativeTo: referenceDate()
        )
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts.map(\.title), ["Planeringsmöte", "Lunch med Anna"])
        XCTAssertEqual(calendar.component(.hour, from: drafts[0].start), 9)
        XCTAssertEqual(calendar.component(.hour, from: drafts[1].start), 12)
    }

    func testGroupsTitleDateAndTimeAcrossAdjacentOCRLines() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let drafts = parser.parseMultiple(
            "Föräldramöte\n15/12/2026\n18:30\nLuciatåg\n16/12/2026 17:00",
            relativeTo: referenceDate()
        )
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts.map(\.title), ["Föräldramöte", "Luciatåg"])
        XCTAssertEqual(drafts[0].start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 18, minute: 30)))
        XCTAssertEqual(drafts[1].start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 17)))
    }

    func testDoesNotMergeTitleLineWithFollowingCompleteEvent() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let drafts = parser.parseMultiple(
            "Föräldramöte\nLuciatåg 16/12/2026 17:00",
            relativeTo: referenceDate()
        )
        XCTAssertEqual(drafts.count, 1)
        XCTAssertEqual(drafts[0].title, "Luciatåg")
        XCTAssertEqual(drafts[0].start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 17)))
    }

    func testParsesWeekdayAsNextOccurrenceIncludingFollowingWeekWhenTodayMatches() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
        let draft = try XCTUnwrap(parser.parse("Tandläkare måndag 08:30", relativeTo: monday))

        XCTAssertEqual(draft.title, "Tandläkare")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 8, minute: 30)))
    }

    func testRejectsNonexistentLocalTimeDuringSpringDSTTransition() {
        var stockholm = Calendar(identifier: .gregorian)
        stockholm.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let parser = NaturalLanguageEventParser(calendar: stockholm)
        let reference = stockholm.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 10))!

        XCTAssertNil(parser.parse("Möte 29/03/2026 02:30", relativeTo: reference))
        XCTAssertNotNil(parser.parse("Möte 29/03/2026 03:30", relativeTo: reference))
    }

    func testRejectsTimeRangeUntilExplicitRangeParsingIsSupported() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("Konsert 15/12/2026 10:00–12:00", relativeTo: referenceDate()))
        XCTAssertNil(parser.parse("Konsert 15/12/2026 10:00-12:00", relativeTo: referenceDate()))
    }

    func testRejectsInputWithoutTime() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("Fika med Sara imorgon", relativeTo: referenceDate()))
    }

    func testRejectsInputWithoutTitle() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("imorgon 16:00", relativeTo: referenceDate()))
    }

    func testWeekdayAbbreviationDoesNotMatchInsideOrdinarySwedishWords() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)

        let monthMeeting = try XCTUnwrap(parser.parse("Månadsmöte 15:00", relativeTo: referenceDate()))
        let frequencyMeeting = try XCTUnwrap(parser.parse("Frekvensmöte 15:00", relativeTo: referenceDate()))

        XCTAssertEqual(monthMeeting.title, "Månadsmöte")
        XCTAssertEqual(frequencyMeeting.title, "Frekvensmöte")
        XCTAssertEqual(monthMeeting.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 15)))
        XCTAssertEqual(frequencyMeeting.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 15)))
    }

    func testWeekdayTokenStillParsesWhenSeparatedByPunctuation() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Tandläkare, mån. 08:30", relativeTo: referenceDate()))

        XCTAssertEqual(draft.title, "Tandläkare")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 8, minute: 30)))
    }

    func testDoesNotCombineTitleWithUnrelatedPosterLine() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let drafts = parser.parseMultiple(
            "Sommarkonsert\nFri entré\n15/12/2026\n18:30",
            relativeTo: referenceDate()
        )
        XCTAssertTrue(drafts.isEmpty)
    }

    func testCombinesTitleOnlyWithAdjacentDateAndTimeMetadata() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let drafts = parser.parseMultiple(
            "Föräldramöte\n15/12/2026\n18:30",
            relativeTo: referenceDate()
        )
        XCTAssertEqual(drafts.count, 1)
        XCTAssertEqual(drafts[0].title, "Föräldramöte")
        XCTAssertEqual(drafts[0].start, calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 18, minute: 30)))
    }

    func testParsesSwedishMonthNameDateFromAppointmentSMSAndInfersNextYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let sms = "Du har tid 13:15 den 11 januari hos Folktandvården Hudiksvall."
        let draft = try XCTUnwrap(parser.parse(sms, relativeTo: referenceDate()))

        XCTAssertEqual(draft.title, "Besök")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 13, minute: 15)))
    }

    func testIncludesRecipientNameFromAppointmentSMSGreetingInTitle() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let sms = "Hej Alva!\nDu har tid 13:15 den 11 januari hos Folktandvården Hudiksvall."
        let draft = try XCTUnwrap(parser.parse(sms, relativeTo: referenceDate()))
        XCTAssertEqual(draft.title, "Besök – Alva")
    }

    func testDoesNotTreatYesterdayTimestampAsAnEventWhenParsingAppointmentScreenshot() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        XCTAssertNil(parser.parse("i förrgår 08:47", relativeTo: referenceDate()))
    }

    func testParsesAppointmentFromScreenshotWithoutCreatingMessageTimestampEvent() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let screenshotOCR = "i förrgår 08:47\nHej Alva!\nDu har tid 13:15 den 11 januari hos Folktandvården Hudiksvall.\nBoka om senast 24h innan på tel 0650-928 90.\nUteblivande/sent återbud debiteras.\nVälkommen"
        let drafts = parser.parseMultiple(screenshotOCR, relativeTo: referenceDate())
        XCTAssertEqual(drafts.count, 1)
        guard let draft = drafts.first else { return }
        XCTAssertEqual(draft.title, "Besök – Alva")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 13, minute: 15)))
        let details = OCRSupplementaryDetails.extract(from: screenshotOCR)
        XCTAssertEqual(details.location, "Folktandvården Hudiksvall")
    }


    func testDoesNotApplyFirstGreetingToMultipleAppointmentConfirmations() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let ocr = """
        Hej Alva!
        Du har tid 13:15 den 11 januari hos Folktandvården.
        Hej Charlie!
        Du har tid 09:00 den 12 januari hos Vårdcentralen.
        """
        let drafts = parser.parseMultiple(ocr, relativeTo: referenceDate())
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts.map(\.title), ["Besök", "Besök"])
        XCTAssertEqual(drafts[0].start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 13, minute: 15)))
        XCTAssertEqual(drafts[1].start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 12, hour: 9)))
    }



    func testDoesNotApplySingleGreetingToMultipleAppointmentConfirmations() {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let ocr = """
        Hej Alva!
        Du har tid 13:15 den 11 januari hos Folktandvården.
        Du har tid 09:00 den 12 januari hos Vårdcentralen.
        """
        let drafts = parser.parseMultiple(ocr, relativeTo: referenceDate())
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts.map(\.title), ["Besök", "Besök"])
        XCTAssertEqual(drafts[0].start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 13, minute: 15)))
        XCTAssertEqual(drafts[1].start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 12, hour: 9)))
    }

    func testParsesSwedishMonthNameDateWithExplicitYear() throws {
        let parser = NaturalLanguageEventParser(calendar: calendar)
        let draft = try XCTUnwrap(parser.parse("Tandläkare den 11 januari 2027 13:15", relativeTo: referenceDate()))

        XCTAssertEqual(draft.title, "Tandläkare")
        XCTAssertEqual(draft.start, calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 13, minute: 15)))
    }

}
