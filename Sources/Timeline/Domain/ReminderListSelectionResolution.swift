import Foundation

/// Resolves a requested reminder list without silently saving into another list.
enum ReminderListSelectionResolution: Equatable {
    case selected(String)
    case systemDefault(String)
    case selectedListUnavailable
    case systemDefaultUnavailable

    static func resolve(
        selectedIdentifier: String?,
        availableIdentifiers: Set<String>,
        defaultIdentifier: String?
    ) -> Self {
        if let selectedIdentifier {
            guard availableIdentifiers.contains(selectedIdentifier) else {
                return .selectedListUnavailable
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
