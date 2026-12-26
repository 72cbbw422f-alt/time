import Foundation

/// Extracts only explicitly labelled supporting details from OCR text.
/// Conflicting duplicate labels are treated as ambiguous and are not selected.
struct OCRSupplementaryDetails: Equatable {
    let location: String?
    let notes: String?

    static func extract(from text: String) -> OCRSupplementaryDetails {
        let labelledLocation = uniqueValue(
            in: text,
            labels: ["plats", "adress", "location", "address"]
        )
        // Appointment confirmations commonly identify the venue as "hos [clinic]".
        // Use this only when no explicit location label exists and one unambiguous phrase is found.
        let inferredLocation = hasExplicitLocationLabel(in: text)
            ? nil
            : uniqueValueAfterHos(in: text)
        let location = labelledLocation ?? inferredLocation
        let notes = uniqueValue(
            in: text,
            labels: ["anteckning", "anteckningar", "notes", "info"]
        )
        return OCRSupplementaryDetails(location: location, notes: notes)
    }

    private static func hasExplicitLocationLabel(in text: String) -> Bool {
        let labels = ["plats", "adress", "location", "address"]
        let escapedLabels = labels.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        let pattern = #"(?im)^[ \t]*(?:"# + escapedLabels + #")[ \t]*:"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func uniqueValueAfterHos(in text: String) -> String? {
        let pattern = #"(?im)\bhos\s+([^.!?\n]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let values = regex.matches(in: text, range: range).compactMap { match -> String? in
            guard let valueRange = Range(match.range(at: 1), in: text) else { return nil }
            let value = text[valueRange].trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        let uniqueValues = Array(Set(values))
        guard uniqueValues.count == 1 else { return nil }
        return uniqueValues[0]
    }

    private static func uniqueValue(in text: String, labels: [String]) -> String? {
        let escapedLabels = labels.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        // Horizontal whitespace only: a generic whitespace token can cross OCR line boundaries.
        let pattern = #"(?im)^[ \t]*(?:"# + escapedLabels + #")[ \t]*:[ \t]*(.*?)[ \t]*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }

        let range = NSRange(text.startIndex..., in: text)
        let values = regex.matches(in: text, range: range).compactMap { match -> String? in
            guard let valueRange = Range(match.range(at: 1), in: text) else { return nil }
            let value = text[valueRange].trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        let uniqueValues = Array(Set(values))
        guard uniqueValues.count == 1 else { return nil }
        return uniqueValues[0]
    }
}
