import SwiftUI
import EventKit
import UIKit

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

    private var taskSummary: some View {
        TimelineSectionCard(tint: TimelineColor.violet, padding: 18) {
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("DIN DAG I BALANS")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(2.0)
                            .foregroundStyle(TimelineColor.accent)
                        Text("Uppgifter")
                            .font(.system(size: 31, weight: .semibold, design: .serif))
                        Text("\(items.count) aktiva · \(dueToday.count) att göra idag")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(TimelineColor.mint, TimelineColor.mint.opacity(0.16))
                        .font(.system(size: 39))
                }
                HStack(spacing: 8) {
                    taskHeroMetric(value: "\(overdue.count)", label: "Försenade", tint: TimelineColor.rose, symbol: "exclamationmark")
                    taskHeroMetric(value: "\(dueToday.count)", label: "Idag", tint: TimelineColor.accent, symbol: "sun.max.fill")
                    taskHeroMetric(value: "\(upcoming.count)", label: "Kommande", tint: TimelineColor.sky, symbol: "calendar")
                }
                Capsule().fill(TimelineColor.auroraGradient).frame(width: 92, height: 4)
            }
        }
    }

    private func taskHeroMetric(value: String, label: String, tint: Color, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(label, systemImage: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(tint.opacity(0.14), lineWidth: 1))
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
                                Text(ISOWeek.label(for: due))
                                    .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(TimelineColor.violet)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(TimelineColor.violet.opacity(0.10), in: Capsule())
                                    .accessibilityLabel(ISOWeek.label(for: due))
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
                        .fill(.regularMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .fill(LinearGradient(
                                    colors: [color.opacity(0.10), .clear, TimelineColor.violet.opacity(0.035)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [color.opacity(0.38), Color.white.opacity(0.10), color.opacity(0.12)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.9
                                )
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
        guard let fetchedItems else {
            errorMessage = service.lastError
            isLoading = false
            return
        }
        items = fetchedItems
        errorMessage = service.lastError
        isLoading = false
    }
}
