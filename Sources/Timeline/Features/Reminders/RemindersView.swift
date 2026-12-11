import SwiftUI
import EventKit

struct RemindersView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var items: [ReminderItem] = []
    @State private var isLoading = false
    @State private var loadError: String?

    private var service: ReminderAccessService { appState.reminderAccess }

    var body: some View {
        NavigationStack {
            Group {
                if !service.accessState.canReadReminders {
                    accessPrompt
                } else if isLoading {
                    ProgressView("Hämtar påminnelser…")
                } else if let loadError {
                    ContentUnavailableView(
                        "Kunde inte hämta påminnelser",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else if items.isEmpty {
                    ContentUnavailableView(
                        "Inga aktiva påminnelser",
                        systemImage: "checkmark.circle",
                        description: Text("Det finns inga ofärdiga påminnelser i dina listor.")
                    )
                } else {
                    List {
                        ForEach(items) { item in
                            reminderRow(item)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .refreshable { await refresh() }
                }
            }
            .navigationTitle("Påminnelser")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading || !service.accessState.canReadReminders)
                    .accessibilityLabel("Uppdatera påminnelser")
                }
            }
        }
        .task { await refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            Task { await refresh() }
        }
    }

    private var accessPrompt: some View {
        ContentUnavailableView {
            Label("Anslut Apple Påminnelser", systemImage: "checklist")
        } description: {
            Text(accessMessage)
        } actions: {
            if service.accessState == .notDetermined {
                Button {
                    Task {
                        isLoading = true
                        let granted = await service.requestFullAccess()
                        if granted { await refresh() }
                        isLoading = false
                    }
                } label: {
                    if isLoading { ProgressView() } else { Text("Anslut") }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoading)
            }
        }
    }

    private var accessMessage: String {
        switch service.accessState {
        case .notDetermined:
            "Ge TIMELINE åtkomst för att visa dina aktiva påminnelser från Apple."
        case .writeOnly:
            "Åtkomsten tillåter endast skrivning. Full åtkomst krävs för att läsa listorna."
        case .denied:
            "Åtkomst nekad. Ändra behörigheten för Påminnelser i iOS-inställningarna."
        case .restricted:
            "Påminnelser är begränsade på den här enheten."
        case .unknown:
            "Behörighetsstatus kunde inte fastställas."
        case .fullAccess:
            ""
        }
    }

    @ViewBuilder
    private func reminderRow(_ item: ReminderItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                guard service.completeReminder(withIdentifier: item.id) else {
                    loadError = service.lastError ?? "Påminnelsen kunde inte slutföras."
                    return
                }
                items.removeAll { $0.id == item.id }
            } label: {
                Image(systemName: "circle")
                    .font(.title3)
                    .foregroundStyle(TimelineColor.accent)
                    .padding(.top, 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Markera som klar")
            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.body.weight(.medium))
                if let notes = item.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 8) {
                    Text(item.listTitle)
                    if let dueDate = item.dueDate {
                        Text("·")
                        Text(dueDate.formatted(date: .abbreviated, time: .shortened))
                    } else {
                        Text("· Utan förfallodatum")
                    }
                    if item.priority == 1 {
                        Text("· Hög prioritet")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    @MainActor
    private func refresh() async {
        service.refreshAuthorizationStatus()
        guard service.accessState.canReadReminders else {
            items = []
            return
        }
        isLoading = true
        loadError = nil
        items = await service.fetchIncompleteReminders()
        loadError = service.lastError
        isLoading = false
    }
}
