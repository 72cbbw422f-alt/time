import Foundation

struct NaturalLanguageEventDraft: Equatable {
    let title: String
    let start: Date
    let end: Date
}

/// Local, deterministic Swedish/English quick-entry parser.
/// Ambiguous or unsupported phrases are left untouched for manual editing.
struct NaturalLanguageEventParser {
    var calendar: Calendar = .current
    var locale: Locale = Locale(identifier: "sv_SE")

    /// Extracts event drafts from OCR text. It first tries each line independently,
    /// then combines up to three adjacent lines for common poster layouts where the
    /// title, date and time are split across lines. Unrecognized lines are skipped.
    /// The bounded window avoids joining distant events into one draft.
    func parseMultiple(_ input: String, relativeTo referenceDate: Date = .now) -> [NaturalLanguageEventDraft] {
        let lines = input.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var drafts: [NaturalLanguageEventDraft] = []
        var seen = Set<String>()
        var index = 0

        while index < lines.count {
            var match: (draft: NaturalLanguageEventDraft, consumed: Int)?
            // Only join a title with immediately following date/time metadata.
            // Never concatenate arbitrary neighboring poster text: that can turn
            // venue names, prices, phone numbers or a second event into a false title.
            for length in 1...min(3, lines.count - index) {
                if length > 1 {
                    // A non-metadata line immediately before this candidate is
                    // an intervening poster detail, not a reason to reinterpret
                    // that detail as the event title for the following date.
                    if index > 0,
                       !Self.isStandaloneDateOrTimeLine(lines[index - 1]),
                       parse(lines[index - 1], relativeTo: referenceDate) == nil {
                        continue
                    }
                    let metadataLines = lines[(index + 1)..<(index + length)]
                    guard metadataLines.allSatisfy(Self.isStandaloneDateOrTimeLine) else {
                        continue
                    }
                }

                let containsIndependentEvent = (1..<length).contains { offset in
                    parse(lines[index + offset], relativeTo: referenceDate) != nil
                }
                guard !containsIndependentEvent else { continue }

                let candidate = lines[index..<(index + length)].joined(separator: " ")
                if let draft = parse(candidate, relativeTo: referenceDate) {
                    match = (draft, length)
                    break
                }
            }

            if let match {
                let key = "\(match.draft.title.lowercased())|\(match.draft.start.timeIntervalSince1970)"
                if seen.insert(key).inserted {
                    drafts.append(match.draft)
                }
                index += match.consumed
            } else {
                index += 1
            }
        }
        return drafts
    }

    private static func isStandaloneDateOrTimeLine(_ input: String) -> Bool {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ". ,:;–—-"))
        let patterns = [
            #"(?:\d{4}-\d{1,2}-\d{1,2}|\d{1,2}[./-]\d{1,2}(?:[./-]\d{4})?)(?:\s+(?:[01]?\d|2[0-3])[:.][0-5]\d)?"#,
            #"(?:[01]?\d|2[0-3])[:.][0-5]\d"#,
            #"(?i)(?:idag|today|imorgon|i morgon|tomorrow|i övermorgon|day after tomorrow)"#,
            #"(?i)(?:måndag|mån|monday|tisdag|tis|tuesday|onsdag|ons|wednesday|torsdag|tors|thursday|fredag|fre|friday|lördag|lör|saturday|söndag|sönd|sunday)"#
        ]
        return patterns.contains { pattern in
            value.range(of: "^" + pattern + "$", options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    /// Matches a date token only when it is not embedded in a larger word.
    /// Unicode letter boundaries keep Swedish abbreviations such as "mån"
    /// from matching the beginning of ordinary titles such as "månadsmöte".
    private func wordBoundedRange(of token: String, in text: String) -> Range<String.Index>? {
        let pattern = "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: token) + "(?![\\p{L}])"
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive]
        ),
        let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
            return nil
        }
        return Range(match.range, in: text)
    }

    func parse(_ input: String, relativeTo referenceDate: Date = .now) -> NaturalLanguageEventDraft? {
        var remaining = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !remaining.isEmpty else { return nil }

        var targetDay = calendar.startOfDay(for: referenceDate)
        var didFindDate = false

        // Require an explicit year for numeric dates. A date without a year is
        // intentionally left for the user to confirm instead of guessing one.
        let explicitDatePatterns = [
            (#"(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)"#, true),
            (#"(?<!\d)(\d{1,2})[./-](\d{1,2})[./-](\d{4})(?!\d)"#, false)
        ]

        for (pattern, isISO) in explicitDatePatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: remaining, range: NSRange(remaining.startIndex..., in: remaining)),
                  let firstRange = Range(match.range(at: 1), in: remaining),
                  let secondRange = Range(match.range(at: 2), in: remaining),
                  let thirdRange = Range(match.range(at: 3), in: remaining),
                  let fullRange = Range(match.range, in: remaining),
                  let first = Int(remaining[firstRange]),
                  let second = Int(remaining[secondRange]),
                  let third = Int(remaining[thirdRange]) else { continue }

            let year = isISO ? first : third
            let month = second
            let day = isISO ? third : first
            var components = DateComponents()
            components.calendar = calendar
            components.timeZone = calendar.timeZone
            components.year = year
            components.month = month
            components.day = day
            guard let parsedDate = calendar.date(from: components),
                  calendar.component(.year, from: parsedDate) == year,
                  calendar.component(.month, from: parsedDate) == month,
                  calendar.component(.day, from: parsedDate) == day else { return nil }
            targetDay = calendar.startOfDay(for: parsedDate)
            remaining.removeSubrange(fullRange)
            didFindDate = true
            break
        }

        let yearlessDatePattern = #"(?<!\d)\d{1,2}[./-]\d{1,2}(?![./-]\d)"#
        let timePattern = #"(?<!\d)([01]?\d|2[0-3])[:.]([0-5]\d)(?!\d)"#
        let searchRange = NSRange(remaining.startIndex..., in: remaining)
        let yearlessMatch = (try? NSRegularExpression(pattern: yearlessDatePattern))?
            .firstMatch(in: remaining, range: searchRange)
        let clockMatches = (try? NSRegularExpression(pattern: timePattern))?
            .matches(in: remaining, range: searchRange) ?? []

        // A time range (for example 10:00–12:00) contains two valid clock
        // tokens. Until range parsing is explicit, reject it rather than
        // silently using the first time and leaving the second in the title.
        guard clockMatches.count == 1 else { return nil }

        // A dotted clock such as 12.30 also matches the broad yearless-date
        // pattern. It is a clock only when it is the sole time-like token.
        // If another clock token follows (for example 15.12 08:45), the first
        // token is an ambiguous yearless date and must not be reinterpreted.
        if let yearlessMatch {
            let matchingClockTokens = clockMatches.filter { $0.range == yearlessMatch.range }
            let hasSeparateClock = clockMatches.contains { $0.range != yearlessMatch.range }
            if matchingClockTokens.isEmpty || hasSeparateClock {
                return nil
            }
        }

        let dateTokens: [(String, Int)] = [
            ("i övermorgon", 2), ("day after tomorrow", 2),
            ("imorgon", 1), ("i morgon", 1), ("tomorrow", 1),
            ("idag", 0), ("today", 0)
        ]
        if !didFindDate {
            for (token, offset) in dateTokens {
                guard let tokenRange = wordBoundedRange(of: token, in: remaining) else { continue }
                targetDay = calendar.date(byAdding: .day, value: offset, to: targetDay) ?? targetDay
                remaining.removeSubrange(tokenRange)
                didFindDate = true
                break
            }
        }

        guard let regex = try? NSRegularExpression(pattern: timePattern),
              let match = regex.firstMatch(in: remaining, range: NSRange(remaining.startIndex..., in: remaining)),
              let hourRange = Range(match.range(at: 1), in: remaining),
              let minuteRange = Range(match.range(at: 2), in: remaining),
              let fullRange = Range(match.range, in: remaining),
              let hour = Int(remaining[hourRange]),
              let minute = Int(remaining[minuteRange]) else { return nil }
        remaining.removeSubrange(fullRange)

        // Swedish and English weekday words resolve to the next matching weekday.
        if !didFindDate {
            let weekdayNames = [
                "söndag": 1, "sönd": 1, "sunday": 1,
                "måndag": 2, "mån": 2, "monday": 2,
                "tisdag": 3, "tis": 3, "tuesday": 3,
                "onsdag": 4, "ons": 4, "wednesday": 4,
                "torsdag": 5, "tors": 5, "thursday": 5,
                "fredag": 6, "fre": 6, "friday": 6,
                "lördag": 7, "lör": 7, "saturday": 7
            ]
            for (word, weekday) in weekdayNames.sorted(by: { $0.key.count > $1.key.count }) {
                guard let wordRange = wordBoundedRange(of: word, in: remaining) else { continue }
                let currentWeekday = calendar.component(.weekday, from: referenceDate)
                let delta = (weekday - currentWeekday + 7) % 7
                targetDay = calendar.date(byAdding: .day, value: delta == 0 ? 7 : delta, to: calendar.startOfDay(for: referenceDate)) ?? targetDay
                remaining.removeSubrange(wordRange)
                break
            }
        }

        guard let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: targetDay) else { return nil }
        // Do not let Calendar silently normalize a nonexistent local wall-clock
        // time (for example 02:30 during the spring DST jump) into another time.
        let resolvedTime = calendar.dateComponents([.hour, .minute], from: start)
        guard resolvedTime.hour == hour, resolvedTime.minute == minute else { return nil }
        let title = remaining
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.-")))
        guard !title.isEmpty else { return nil }
        let end = calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3600)
        return NaturalLanguageEventDraft(title: title, start: start, end: end)
    }
}
