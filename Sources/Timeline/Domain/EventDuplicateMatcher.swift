import Foundation

/// Conservative duplicate matching for events in one already-selected calendar.
/// It only identifies likely duplicates; callers must always let the user decide.
enum EventDuplicateMatcher {
    static func matches(
        candidateTitle: String,
        candidateStart: Date,
        candidateIsAllDay: Bool,
        existingTitle: String?,
        existingStart: Date,
        existingIsAllDay: Bool,
        calendar: Calendar = .current,
        timeTolerance: TimeInterval = 5 * 60
    ) -> Bool {
        guard normalized(candidateTitle) == normalized(existingTitle ?? ""),
              !normalized(candidateTitle).isEmpty,
              candidateIsAllDay == existingIsAllDay else {
            return false
        }

        if candidateIsAllDay {
            return calendar.isDate(candidateStart, inSameDayAs: existingStart)
        }
        return abs(candidateStart.timeIntervalSince(existingStart)) <= timeTolerance
    }

    private static func normalized(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
