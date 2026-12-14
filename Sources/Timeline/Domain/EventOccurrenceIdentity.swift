import Foundation

/// Identifies one concrete EventKit event occurrence.
/// Recurring events can share an eventIdentifier, so occurrenceDate is part
/// of the identity whenever EventKit supplies it.
struct EventOccurrenceIdentity: Hashable {
    let eventIdentifier: String
    let occurrenceDate: Date?

    var stableID: String {
        guard let occurrenceDate else { return eventIdentifier }
        // EventKit may round occurrence dates slightly between fetches.\n        // Match the one-second identity tolerance used by `matches`.\n        let second = Int64(occurrenceDate.timeIntervalSince1970.rounded())\n        return "\(eventIdentifier)::\(second)"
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
