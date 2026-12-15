import SwiftUI
import MapKit

private struct TimelinePlaceSuggestion: Identifiable, Sendable {
    let title: String
    let subtitle: String

    var id: String { "\(title)|\(subtitle)" }
    var query: String {
        [title, subtitle].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// MapKit's Objective-C delegate has no documented actor guarantee.
/// Keep its callbacks nonisolated and transfer only Sendable text snapshots.
private final class TimelinePlaceSearchDelegate: NSObject, MKLocalSearchCompleterDelegate {
    private let didUpdate: @MainActor @Sendable ([TimelinePlaceSuggestion]) -> Void
    private let didFail: @MainActor @Sendable () -> Void

    init(
        didUpdate: @escaping @MainActor @Sendable ([TimelinePlaceSuggestion]) -> Void,
        didFail: @escaping @MainActor @Sendable () -> Void
    ) {
        self.didUpdate = didUpdate
        self.didFail = didFail
        super.init()
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let snapshot = completer.results.prefix(6).map {
            TimelinePlaceSuggestion(title: $0.title, subtitle: $0.subtitle)
        }
        Task { @MainActor in
            didUpdate(snapshot)
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            didFail()
        }
    }
}

@MainActor
final class TimelinePlaceSearch: ObservableObject {
    @Published private(set) var results: [TimelinePlaceSuggestion] = []
    @Published private(set) var isSearching = false

    private let completer = MKLocalSearchCompleter()
    private let delegateProxy: TimelinePlaceSearchDelegate

    init() {
        delegateProxy = TimelinePlaceSearchDelegate(
            didUpdate: { [weak self] suggestions in
                self?.results = suggestions
                self?.isSearching = false
            },
            didFail: { [weak self] in
                self?.results = []
                self?.isSearching = false
            }
        )
        completer.delegate = delegateProxy
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            isSearching = false
            completer.queryFragment = ""
            return
        }
        isSearching = true
        completer.queryFragment = trimmed
    }

    func resolve(_ suggestion: TimelinePlaceSuggestion) async -> (String, MKMapItem)? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = suggestion.query
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first else { return nil }
            let name = item.name ?? suggestion.title
            let address = item.placemark.title
            let value = [name, address]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .reduce(into: [String]()) { values, part in
                    if !values.contains(part) { values.append(part) }
                }
                .joined(separator: ", ")
            return (value.isEmpty ? suggestion.query : value, item)
        } catch {
            return nil
        }
    }
}

struct TimelinePlacePickerField: View {
    @Binding var text: String
    @Binding var latitude: Double?
    @Binding var longitude: Double?
    @StateObject private var search = TimelinePlaceSearch()
    @State private var selectedMapItem: MKMapItem?
    @State private var selectedPlaceText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(.secondary)
                TextField("Plats", text: $text)
                    .focused($isFocused)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .onChange(of: text) { _, value in
                        if value != selectedPlaceText {
                            selectedMapItem = nil
                            latitude = nil
                            longitude = nil
                            selectedPlaceText = ""
                        }
                        search.update(query: value)
                    }
                if !text.isEmpty {
                    Button {
                        text = ""
                        selectedMapItem = nil
                        selectedPlaceText = ""
                        search.update(query: "")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Rensa plats")
                }
            }

            if isFocused && !search.results.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(search.results.enumerated()), id: \.offset) { _, result in
                        Button {
                            let queryAtSelection = text
                            Task {
                                let resolved = await search.resolve(result)
                                // A MapKit lookup can finish after the user has
                                // already edited the field again. Never let an
                                // older suggestion overwrite newer user input.
                                guard text == queryAtSelection else { return }
                                if let resolved {
                                    selectedPlaceText = resolved.0
                                    selectedMapItem = resolved.1
                                    latitude = resolved.1.placemark.coordinate.latitude
                                    longitude = resolved.1.placemark.coordinate.longitude
                                    text = resolved.0
                                } else {
                                    selectedMapItem = nil
                                    latitude = nil
                                    longitude = nil
                                    text = result.query
                                }
                                search.update(query: "")
                                isFocused = false
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "mappin")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 18)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(result.title)
                                        .foregroundStyle(.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    if !result.subtitle.isEmpty {
                                        Text(result.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if result.id != search.results.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 8)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if search.isSearching {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Söker i Kartor…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let latitude, let longitude {
                Button {
                    let item = selectedMapItem ?? MKMapItem(placemark: MKPlacemark(
                        coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                    ))
                    item.openInMaps()
                } label: {
                    Label("Visa i Kartor", systemImage: "map")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            if !text.isEmpty {
                search.update(query: text)
            }
        }
    }
}
