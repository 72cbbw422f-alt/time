import SwiftUI
import EventKit

struct TasksView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var items: [ReminderItem] = []
    @State private var isLoading = false
    @State private var refreshRevision = 0
    @State private var errorMessage: String?

    private var service: ReminderAccessService { appState.reminderAccess }
    private var calendar: Calendar { Calendar.current }

    private var overdue: [ReminderItem] {
        items.filter { item in
            ReminderDueDateGroup.classify(
                dueDate: item.dueDate,
                hasTime: item.hasTime,
                now: .now,
                calendar: calendar
            ) == .overdue
        }
    }

    private var dueToday: [ReminderItem] {
        items.filter { item in
            ReminderDueDateGroup.classify(
                dueDate: item.dueDate,
                hasTime: item.hasTime,
                now: .now,
                calendar: calendar
            ) == .today
        }
    }

    private var upcoming: [ReminderItem] {
        items.filter { item in
            ReminderDueDateGroup.classify(
                dueDate: item.dueDate,
                hasTime: item.hasTime,
                now: .now,
                calendar: calendar
            ) == .upcoming
        }
    }

    private var withoutDate: [ReminderItem] {
        items.filter { item in
            ReminderDueDateGroup.classify(
                dueDate: item.dueDate,
                hasTime: item.hasTime,
                now: .now,
                calendar: calendar
            ) == .undated
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !service.accessState.canReadReminders {
                    accessPrompt
                } else if isLoading {
                    ProgressView("Hämtar uppgifter…")
                } else if let errorMessage {
                    ContentUnavailableView(
                        "Uppgifterna kunde inte visas",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else if items.isEmpty {
                    ContentUnavailableView {
                        Label("Allt är klart", systemImage: "checkmark.circle")
                    } description: {
                        Text("Du har inga aktiva uppgifter i Apple Påminnelser.")
                    } actions: {
                        Button("Skapa uppgift") { appState.selectedTab = .reminders }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        if !overdue.isEmpty {
                            taskSection("Försenade", items: overdue, color: .red)
                        }
                        if !dueToday.isEmpty {
                            taskSection("Idag", items: dueToday, color: TimelineColor.accent)
                        }
                        if !upcoming.isEmpty {
                            taskSection("Kommande", items: upcoming, color: .secondary)
                        }
                        if !withoutDate.isEmpty {
                            taskSection("Utan datum", items: withoutDate, color: .secondary)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .refreshable { await refresh() }
                }
            }
            .background { TimelineAuroraBackground() }
            .navigationTitle("Uppgifter")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading || !service.accessState.canReadReminders)
                    .accessibilityLabel("Uppdatera uppgifter")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Hantera") { appState.selectedTab = .reminders }
                }
            }
        }
        .task { await refresh() }
        .onChange(of: appState.eventStoreRevision) { _, _ in
            Task { await refresh() }
        }
    }

    private var accessPrompt: some View {
        ContentUnavailableView {
            Label("Anslut Apple Påminnelser", systemImage: "checklist")
        } description: {
            Text("Uppgifter hämtas från dina ofärdiga påminnelser. Ge TIMELINE åtkomst för att visa dem här.")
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
            } else if service.accessState == .denied {
                Text("Ändra behörigheten för Påminnelser i iOS-inställningarna.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func taskSection(_ title: String, items sectionItems: [ReminderItem], color: Color) -> some View {
        Section {
            ForEach(sectionItems) { item in
                HStack(spacing: 12) {
                    Button {
                        guard service.completeReminder(item) else {
                            errorMessage = service.lastError ?? "Uppgiften kunde inte slutföras."
                            return
                        }
                        items.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "circle")
                            .font(.title3)
                            .foregroundStyle(color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Markera \(item.title) som klar")

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.body.weight(.medium))
                        HStack(spacing: 6) {
                            Text(item.listTitle)
                            if let due = item.dueDate {
                                Text("·")
                                Text(due.formatted(date: .abbreviated, time: .omitted))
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
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(color.opacity(0.16), lineWidth: 0.8)
                        }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        } header: {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(sectionItems.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(color)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(color.opacity(0.12), in: Capsule())
            }
            .textCase(nil)
            .padding(.vertical, 7)
        }
    }

    @MainActor
    private func refresh() async {
        refreshRevision &+= 1
        let revision = refreshRevision
        service.refreshAuthorizationStatus()
        guard service.accessState.canReadReminders else {
            items = []
            isLoading = false
            return
        }
        isLoading = true
        errorMessage = nil
        let fetchedItems = await service.fetchIncompleteReminders()
        guard revision == refreshRevision else { return }
        items = fetchedItems
        errorMessage = service.lastError
        isLoading = false
    }
}
