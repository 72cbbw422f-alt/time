import Foundation

/// Identifies one concrete EventKit event occurrence.
/// Recurring events can share an eventIdentifier, so occurrenceDate is part
/// of the identity whenever EventKit supplies it.
struct EventOccurrenceIdentity: Hashable {
    let eventIdentifier: String
    let occurrenceDate: Date?

    var stableID: String {
        guard let occurrenceDate else { return eventIdentifier }
        // Canonicalize EventKit's subsecond Date precision to the nearest second.
        let second = Int64(occurrenceDate.timeIntervalSince1970.rounded())
        return "\(eventIdentifier)::\(second)"
    }

    func matches(
        eventIdentifier candidateIdentifier: String,
        occurrenceDate candidateDate: Date?,
    ) -> Bool {
        guard candidateIdentifier == eventIdentifier else { return false }

        switch (self.occurrenceDate, candidateDate) {
        case let (expected?, candidate?):
            return Int64(expected.timeIntervalSince1970.rounded()) ==
                Int64(candidate.timeIntervalSince1970.rounded())
        case (nil, nil):
            return true
        default:
            return false
        }
    }
}
