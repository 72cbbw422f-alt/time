import SwiftUI
import MapKit

@MainActor
final class TimelinePlaceSearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published private(set) var results: [MKLocalSearchCompletion] = []
    @Published private(set) var isSearching = false

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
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

    // MapKit's current sample uses nonisolated delegate callbacks and hops
    // back to MainActor before publishing the completer's latest results.
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        Task { @MainActor [weak self] in
            self?.results = Array(completer.results.prefix(6))
            self?.isSearching = false
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.results = []
            self?.isSearching = false
        }
    }

    func resolve(_ completion: MKLocalSearchCompletion) async -> (String, MKMapItem)? {
        // Preserve the selected MapKit completion so MapKit can resolve the
        // exact suggestion rather than running a new text-only search.
        let request = MKLocalSearch.Request(completion: completion)
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first else { return nil }
            let name = item.name ?? completion.title
            let address = item.placemark.title
            let value = [name, address]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .reduce(into: [String]()) { values, part in
                    if !values.contains(part) { values.append(part) }
                }
                .joined(separator: ", ")
            return (value.isEmpty ? completion.title : value, item)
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
                                    text = [result.title, result.subtitle]
                                        .filter { !$0.isEmpty }
                                        .joined(separator: ", ")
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
                        if result.title != search.results.last?.title {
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
