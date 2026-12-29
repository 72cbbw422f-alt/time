import Foundation

/// Resolves a requested calendar without silently substituting another destination.
enum CalendarSelectionResolution: Equatable {
    case selected(String)
    case systemDefault(String)
    case selectedCalendarUnavailable
    case systemDefaultUnavailable

    static func resolve(
        selectedIdentifier: String?,
        availableIdentifiers: Set<String>,
        defaultIdentifier: String?
    ) -> Self {
        if let selectedIdentifier {
            guard availableIdentifiers.contains(selectedIdentifier) else {
                return .selectedCalendarUnavailable
            }
            return .selected(selectedIdentifier)
        }

        guard let defaultIdentifier,
              availableIdentifiers.contains(defaultIdentifier) else {
            return .systemDefaultUnavailable
        }
        return .systemDefault(defaultIdentifier)
    }
}
