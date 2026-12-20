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
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            taskSummary
                            if !overdue.isEmpty { taskSection("Försenade", items: overdue, color: TimelineColor.rose) }
                            if !dueToday.isEmpty { taskSection("Idag", items: dueToday, color: TimelineColor.accent) }
                            if !upcoming.isEmpty { taskSection("Kommande", items: upcoming, color: TimelineColor.sky) }
                            if !withoutDate.isEmpty { taskSection("Utan datum", items: withoutDate, color: TimelineColor.violet) }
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

    private var taskSummary: some View {
        TimelineSectionCard(tint: TimelineColor.violet, padding: 18) {
            HStack(spacing: 14) {
                Image(systemName: "checkmark")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(TimelineColor.auroraGradient)
                    .frame(width: 52, height: 52)
                    .background(TimelineColor.violet.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text("Din plan i fokus").font(.headline.weight(.bold))
                    Text("\(items.count) aktiva uppgifter").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(dueToday.count)")
                        .font(.system(size: 29, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(TimelineColor.accent)
                    Text("idag").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func taskSection(_ title: String, items sectionItems: [ReminderItem], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4, height: 19)
                Text(title).font(.title3.weight(.bold))
                Spacer()
                Text("\(sectionItems.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(color)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(color.opacity(0.12), in: Capsule())
            }
            ForEach(sectionItems) { item in
                HStack(spacing: 13) {
                    Button {
                        guard service.completeReminder(item) else {
                            errorMessage = service.lastError ?? "Uppgiften kunde inte slutföras."
                            return
                        }
                        items.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "circle")
                            .font(.system(size: 23))
                            .foregroundStyle(color)
                            .frame(width: 30, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Markera \(item.title) som klar")
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Image(systemName: "list.bullet")
                            Text(item.listTitle)
                            if let due = item.dueDate {
                                Text("·")
                                Text(due.formatted(date: .abbreviated, time: .omitted))
                            }
                            if item.priority == 1 {
                                Label("Hög prioritet", systemImage: "flag.fill")
                                    .foregroundStyle(TimelineColor.amber)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background {
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .strokeBorder(color.opacity(0.22), lineWidth: 1)
                        }
                }
            }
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
