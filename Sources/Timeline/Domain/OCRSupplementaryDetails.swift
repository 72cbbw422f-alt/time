import Foundation

/// Extracts only explicitly labelled supporting details from OCR text.
/// Conflicting duplicate labels are treated as ambiguous and are not selected.
struct OCRSupplementaryDetails: Equatable {
    let location: String?
    let notes: String?

    static func extract(from text: String) -> OCRSupplementaryDetails {
        let location = uniqueValue(
            in: text,
            labels: ["plats", "adress", "location", "address"]
        )
        let notes = uniqueValue(
            in: text,
            labels: ["anteckning", "anteckningar", "notes", "info"]
        )
        return OCRSupplementaryDetails(location: location, notes: notes)
    }

    private static func uniqueValue(in text: String, labels: [String]) -> String? {
        let escapedLabels = labels.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        // Use horizontal whitespace only: \\s also matches newlines and can
        // accidentally consume the next labelled OCR row as this row's value.
        let pattern = #"(?im)^[ \\t]*(?:"# + escapedLabels + #")[ \\t]*:[ \\t]*(.*?)[ \\t]*$"#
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
