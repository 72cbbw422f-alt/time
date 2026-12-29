import SwiftUI
import EventKit
import UIKit

struct RemindersView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var items: [ReminderItem] = []
    @State private var isLoading = false
    @State private var refreshRevision = 0
    @State private var loadError: String?
    @State private var showingNewReminder = false
    @State private var editingReminder: ReminderItem?
    @State private var pendingDelete: ReminderItem?
    @State private var showingDeleteConfirmation = false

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
                        "Påminnelser kunde inte visas",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else if items.isEmpty {
                    ContentUnavailableView {
                        Label("Inga aktiva påminnelser", systemImage: "checkmark.circle")
                    } description: {
                        Text("Det finns inga ofärdiga påminnelser i dina listor.")
                    } actions: {
                        Button("Skapa påminnelse") { showingNewReminder = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 11) {
                            reminderSummary
                            ForEach(items) { item in
                                reminderRow(item)
                                    .contentShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                                    .onTapGesture { editingReminder = item }
                                    .contextMenu {
                                        Button("Redigera", systemImage: "pencil") { editingReminder = item }
                                        Button("Ta bort", systemImage: "trash", role: .destructive) {
                                            pendingDelete = item
                                            showingDeleteConfirmation = true
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, TimelineMetrics.pageHorizontal)
                        .padding(.top, 14)
                        .padding(.bottom, 28)
                        .frame(maxWidth: 760)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollIndicators(.hidden)
                    .refreshable { await refresh() }
                }
            }
            .background { TimelineAuroraBackground() }
            .navigationTitle("Påminnelser")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading || !service.accessState.canReadReminders)
                    .accessibilityLabel("Uppdatera påminnelser")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNewReminder = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .disabled(!service.accessState.canReadReminders)
                    .accessibilityLabel("Skapa påminnelse")
                }
            }
        }
        .task { await refresh() }
        .onChange(of: appState.eventStoreRevision) { _, _ in
            Task { await refresh() }
        }
        .sheet(isPresented: $showingNewReminder) {
            ReminderEditorSheet(
                availableLists: service.availableReminderLists(),
                selectedListIdentifier: appState.defaultReminderListIdentifier
            ) { title, notes, dueDate, hasTime, priority, listIdentifier in
                guard service.createReminder(title: title, notes: notes, dueDate: dueDate, hasTime: hasTime, priority: priority, preferredListIdentifier: listIdentifier) else {
                    loadError = service.lastError ?? "Påminnelsen kunde inte skapas."
                    return false
                }
                Task { await refresh() }
                return true
            }
        }
        .sheet(item: $editingReminder) { item in
            ReminderEditorSheet(reminder: item) { title, notes, dueDate, hasTime, priority, _ in
                guard service.updateReminder(item, title: title, notes: notes, dueDate: dueDate, hasTime: hasTime, priority: priority) else {
                    loadError = service.lastError ?? "Påminnelsen kunde inte uppdateras."
                    return false
                }
                Task { await refresh() }
                return true
            }
        }
        .confirmationDialog(
            "Ta bort påminnelsen?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Ta bort", role: .destructive) {
                guard let item = pendingDelete else { return }
                if service.deleteReminder(item) {
                    items.removeAll { $0.id == item.id }
                } else {
                    loadError = service.lastError ?? "Påminnelsen kunde inte tas bort."
                }
                pendingDelete = nil
            }
            Button("Avbryt", role: .cancel) { pendingDelete = nil }
        } message: {
            Text(pendingDelete?.title ?? "")
        }
    }

    private var reminderSummary: some View {
        TimelineSectionCard(tint: TimelineColor.sky, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("SMÅ SAKER · STOR SKILLNAD")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.7)
                            .foregroundStyle(TimelineColor.accent)
                        Text("Påminnelser")
                            .font(.system(size: 31, weight: .semibold, design: .serif, relativeTo: .largeTitle))
                        Text("Det du vill komma ihåg, samlat här.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "bell.badge.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(TimelineColor.accent, TimelineColor.accent.opacity(0.16))
                        .font(.system(size: 38, relativeTo: .largeTitle))
                }
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(items.count)")
                            .font(.system(size: 23, weight: .bold, design: .rounded, relativeTo: .title2).monospacedDigit())
                        Text("Aktiva påminnelser")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showingNewReminder = true
                    } label: {
                        Label("Ny påminnelse", systemImage: "plus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 10)
                            .background(TimelineColor.accent.gradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Skapa ny påminnelse")
                }
                Capsule().fill(TimelineColor.auroraGradient).frame(width: 92, height: 4)
            }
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
            } else if service.accessState == .denied ||
                        service.accessState == .writeOnly ||
                        service.accessState == .restricted ||
                        service.accessState == .unknown {
                Button {
                    openAppSettings()
                } label: {
                    Label("Öppna iOS-inställningar", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private var accessMessage: String {
        switch service.accessState {
        case .notDetermined:
            "Ge TIMELINE åtkomst för att visa och hantera dina påminnelser från Apple."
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
                guard service.completeReminder(item) else {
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
            .accessibilityLabel("Markera \(item.title) som klar")
            .accessibilityHint("Markerar påminnelsen som slutförd och tar bort den från listan.")

            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.body.weight(.medium))
                if let notes = item.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 7) {
                    Label(item.listTitle, systemImage: "list.bullet")
                        .lineLimit(1)
                    if let dueDate = item.dueDate {
                        Text("·")
                        Text(item.hasTime ? dueDate.formatted(date: .abbreviated, time: .shortened) : dueDate.formatted(date: .abbreviated, time: .omitted))
                            .fontWeight(.semibold)
                            .foregroundStyle(TimelineColor.sky)
                        Text(ISOWeek.label(for: dueDate))
                            .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(TimelineColor.violet)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(TimelineColor.violet.opacity(0.10), in: Capsule())
                            .accessibilityLabel(ISOWeek.label(for: dueDate))
                    } else {
                        Text("Utan förfallodatum")
                            .foregroundStyle(.tertiary)
                    }
                    if item.priority == 1 {
                        Label("Hög prioritet", systemImage: "flag.fill")
                            .foregroundStyle(TimelineColor.amber)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(.regularMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(LinearGradient(
                            colors: [TimelineColor.sky.opacity(0.09), .clear, TimelineColor.violet.opacity(0.035)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [TimelineColor.sky.opacity(0.34), Color.white.opacity(0.10), TimelineColor.violet.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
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
        loadError = nil
        let fetchedItems = await service.fetchIncompleteReminders()
        guard revision == refreshRevision else { return }
        guard let fetchedItems else {
            loadError = service.lastError
            isLoading = false
            return
        }
        items = fetchedItems
        loadError = service.lastError
        isLoading = false
    }
}

private struct ReminderEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let reminder: ReminderItem?
    let availableLists: [EKCalendar]
    let onSave: (String, String?, Date?, Bool, Int, String?) -> Bool

    @State private var title: String
    @State private var notes: String
    @State private var hasDueDate: Bool
    @State private var hasTime: Bool
    @State private var dueDate: Date
    @State private var priority: Int
    @State private var selectedListIdentifier: String?

    init(
        reminder: ReminderItem? = nil,
        availableLists: [EKCalendar] = [],
        selectedListIdentifier: String? = nil,
        onSave: @escaping (String, String?, Date?, Bool, Int, String?) -> Bool
    ) {
        self.reminder = reminder
        self.availableLists = availableLists
        self.onSave = onSave
        _selectedListIdentifier = State(initialValue: reminder?.listIdentifier ?? selectedListIdentifier ?? availableLists.first?.calendarIdentifier)
        _title = State(initialValue: reminder?.title ?? "")
        _notes = State(initialValue: reminder?.notes ?? "")
        _hasDueDate = State(initialValue: reminder?.dueDate != nil)
        _hasTime = State(initialValue: reminder?.hasTime ?? true)
        _dueDate = State(initialValue: reminder?.dueDate ?? .now)
        _priority = State(initialValue: reminder?.priority ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Påminnelse") {
                    TextField("Titel", text: $title)
                    TextField("Anteckningar", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                    Picker("Prioritet", selection: $priority) {
                        Text("Ingen").tag(0)
                        Text("Hög").tag(1)
                        Text("Medel").tag(5)
                        Text("Låg").tag(9)
                    }
                }
                if reminder == nil && !availableLists.isEmpty {
                    Section("Lista") {
                        Picker("Spara i", selection: $selectedListIdentifier) {
                            ForEach(availableLists, id: \.calendarIdentifier) { list in
                                Text(list.title).tag(list.calendarIdentifier as String?)
                            }
                        }
                    }
                }

                Section("Förfallodatum") {
                    Toggle("Ange datum", isOn: $hasDueDate)
                    if hasDueDate {
                        Toggle("Ange klockslag", isOn: $hasTime)
                        DatePicker("Förfaller", selection: $dueDate, displayedComponents: hasTime ? [.date, .hourAndMinute] : [.date])
                        HStack {
                            Text("Vecka")
                            Spacer()
                            Text("\(ISOWeek.label(for: dueDate)) · \(ISOWeek.weekYear(for: dueDate))")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let reminder {
                    Section {
                        LabeledContent("Lista", value: reminder.listTitle)
                    }
                } else {
                    Section {
                        Text("Den nya påminnelsen sparas i den valda standardlistan i Apple Påminnelser.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { TimelineAuroraBackground() }
            .navigationTitle(reminder == nil ? "Ny påminnelse" : "Redigera påminnelse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara") {
                        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard onSave(
                            title.trimmingCharacters(in: .whitespacesAndNewlines),
                            cleanNotes.isEmpty ? nil : cleanNotes,
                            hasDueDate ? dueDate : nil,
                            hasTime,
                            priority,
                            selectedListIdentifier
                        ) else { return }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
