import SwiftUI

struct TimelineSearchView: View {
    @Environment(TimelineAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let onSelectEvent: (AgendaItem) -> Void

    @State private var query = ""
    @State private var events: [AgendaItem] = []
    @State private var reminders: [ReminderItem] = []
    @State private var isLoading = true
    @State private var loadRevision = 0

    private var normalizedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingEvents: [AgendaItem] {
        guard !normalizedQuery.isEmpty else { return [] }
        return events.filter {
            $0.title.localizedCaseInsensitiveContains(normalizedQuery) ||
            ($0.detail?.localizedCaseInsensitiveContains(normalizedQuery) ?? false)
        }
    }

    private var matchingReminders: [ReminderItem] {
        guard !normalizedQuery.isEmpty else { return [] }
        return reminders.filter {
            $0.title.localizedCaseInsensitiveContains(normalizedQuery) ||
            ($0.notes?.localizedCaseInsensitiveContains(normalizedQuery) ?? false) ||
            $0.listTitle.localizedCaseInsensitiveContains(normalizedQuery)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Hämtar kalender och påminnelser…")
                } else if normalizedQuery.isEmpty {
                    ContentUnavailableView(
                        "Sök i TIMELINE",
                        systemImage: "magnifyingglass",
                        description: Text("Sök efter händelser, platser, anteckningar eller påminnelser.")
                    )
                } else if matchingEvents.isEmpty && matchingReminders.isEmpty {
                    ContentUnavailableView.search(text: normalizedQuery)
                } else {
                    List {
                        if !matchingEvents.isEmpty {
                            Section("Kalender · \(matchingEvents.count)") {
                                ForEach(matchingEvents) { item in
                                    Button {
                                        onSelectEvent(item)
                                        dismiss()
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.title)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            HStack(spacing: 6) {
                                                Text(item.start.formatted(date: .complete, time: item.isAllDay ? .omitted : .shortened))
                                                Text(ISOWeek.label(for: item.start))
                                            }
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            if let detail = item.detail, !detail.isEmpty {
                                                Text(detail)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.vertical, 3)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(
                                        "Händelse: \(item.title), \(item.start.formatted(date: .complete, time: item.isAllDay ? .omitted : .shortened)), \(ISOWeek.label(for: item.start))"
                                    )
                                    .accessibilityHint("Öppnar händelsen i kalendern.")
                                }
                            }
                        }

                        if !matchingReminders.isEmpty {
                            Section("Påminnelser · \(matchingReminders.count)") {
                                ForEach(matchingReminders) { item in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Label(item.title, systemImage: "checklist")
                                            .font(.body.weight(.semibold))
                                        HStack(spacing: 6) {
                                            Text(item.listTitle)
                                            if let dueDate = item.dueDate {
                                                Text("·")
                                                Text(dueDate.formatted(date: .abbreviated, time: .omitted))
                                                Text(ISOWeek.label(for: dueDate))
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        if let notes = item.notes, !notes.isEmpty {
                                            Text(notes)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    .padding(.vertical, 3)
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Sök")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Händelse, plats eller påminnelse")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Stäng") { dismiss() }
                }
            }
        }
        .task {
            await loadSearchData()
        }
        .onChange(of: appState.calendarDataRevision) { _, _ in
            Task { await loadSearchData() }
        }
    }

    @MainActor
    private func loadSearchData() async {
        loadRevision &+= 1
        let revision = loadRevision
        isLoading = true
        appState.calendarAccess.refreshAuthorizationStatus()
        if appState.isCalendarConnected {
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .year, value: -1, to: .now) ?? .now
            let end = calendar.date(byAdding: .year, value: 2, to: .now) ?? .now
            events = appState.calendarAccess.fetchEvents(
                from: start,
                to: end,
                calendarIdentifiers: appState.visibleCalendarIdentifiers
            )
        } else {
            events = []
        }

        appState.reminderAccess.refreshAuthorizationStatus()
        if appState.reminderAccess.accessState.canReadReminders {
            let fetchedReminders = await appState.reminderAccess.fetchIncompleteReminders()
            guard revision == loadRevision else { return }
            if let fetchedReminders {
                reminders = fetchedReminders
            }
        } else {
            reminders = []
        }
        guard revision == loadRevision else { return }
        isLoading = false
    }
}
