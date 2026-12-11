import Foundation

/// Identifies one concrete EventKit event occurrence.
/// Recurring events can share an eventIdentifier, so occurrenceDate is part
/// of the identity whenever EventKit supplies it.
struct EventOccurrenceIdentity: Hashable {
    let eventIdentifier: String
    let occurrenceDate: Date?

    var stableID: String {
        guard let occurrenceDate else { return eventIdentifier }
        return "\(eventIdentifier)::\(occurrenceDate.timeIntervalSince1970)"
    }

    func matches(
        eventIdentifier candidateIdentifier: String,
        occurrenceDate candidateDate: Date?,
        tolerance: TimeInterval = 1
    ) -> Bool {
        guard candidateIdentifier == eventIdentifier else { return false }

        switch (self.occurrenceDate, candidateDate) {
        case let (expected?, candidate?):
            return abs(expected.timeIntervalSince(candidate)) < tolerance
        case (nil, nil):
            return true
        default:
            return false
        }
    }
}
