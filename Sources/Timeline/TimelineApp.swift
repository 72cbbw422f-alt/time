import SwiftUI
import Observation
import EventKit

@main
struct TimelineApp: App {
    @State private var appState = TimelineAppState()

    var body: some Scene {
        WindowGroup {
            TimelineRootView()
                .environment(appState)
                .preferredColorScheme(appState.appearance.colorScheme)
        }
    }
}

@MainActor
@Observable
final class TimelineAppState {
    var appearance: TimelineAppearance = TimelineAppearance(rawValue: UserDefaults.standard.string(forKey: "timeline.appearance") ?? "system") ?? .system
    var selectedTab: TimelineTab = .today
    var selectedDate: Date = .now
    var hiddenCalendarIdentifiers: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "timeline.hiddenCalendarIdentifiers") ?? [])
    var defaultCalendarIdentifier: String? = UserDefaults.standard.string(forKey: "timeline.defaultCalendarIdentifier")
    var defaultReminderListIdentifier: String? = UserDefaults.standard.string(forKey: "timeline.defaultReminderListIdentifier")

    var visibleCalendarIdentifiers: Set<String>? {
        let all = Set(calendarAccess.availableCalendars().map(\.calendarIdentifier))
        let visible = all.subtracting(hiddenCalendarIdentifiers)
        return hiddenCalendarIdentifiers.isEmpty ? nil : visible
    }
    let calendarAccess = CalendarAccessService()
    let reminderAccess = ReminderAccessService()
    let notificationService = LocalNotificationService()
    private(set) var calendarItems: [AgendaItem] = []
    private(set) var isLoadingCalendar = false
    private(set) var eventStoreRevision = 0
    private(set) var calendarDataRevision = 0
    private var eventStoreObserver: NSObjectProtocol?
    private var reminderRefreshRevision = 0
    private var eventNotificationRefreshRevision = 0

    init() {
        eventStoreObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.eventStoreRevision &+= 1
                self.refreshCalendarEvents()
                await self.refreshReminderNotifications()
            }
        }
    }

    var isCalendarConnected: Bool {
        calendarAccess.accessState.canReadEvents
    }

    func connectCalendar() async {
        guard !isLoadingCalendar else { return }
        isLoadingCalendar = true
        _ = await calendarAccess.requestFullAccess()
        refreshCalendarEvents()
        isLoadingCalendar = false
    }

    func refreshCalendarEvents(refreshNotifications: Bool = true) {
        calendarAccess.refreshAuthorizationStatus()
        guard isCalendarConnected else {
            calendarItems = []
            calendarDataRevision &+= 1
            if refreshNotifications {
                Task { await refreshEventNotifications() }
            }
            return
        }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: selectedDate)
        let end = calendar.date(byAdding: .day, value: 15, to: start) ?? start
        isLoadingCalendar = true
        calendarItems = calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: visibleCalendarIdentifiers)
        calendarDataRevision &+= 1
        isLoadingCalendar = false
        if refreshNotifications {
            Task { await refreshEventNotifications() }
        }
    }

    @discardableResult
    func saveCalendarEvent(_ item: AgendaItem) -> Bool {
        guard calendarAccess.createEvent(item, preferredCalendarIdentifier: defaultCalendarIdentifier) else { return false }
        selectedDate = item.start
        refreshCalendarEvents()
        return true
    }

    @discardableResult
    func updateCalendarEvent(_ item: AgendaItem, originalItem: AgendaItem) -> Bool {
        guard calendarAccess.updateEvent(item, originalItem: originalItem) else { return false }
        selectedDate = item.start
        refreshCalendarEvents()
        return true
    }

    @discardableResult
    func deleteCalendarEvent(_ item: AgendaItem) -> Bool {
        guard calendarAccess.deleteEvent(item) else { return false }
        refreshCalendarEvents()
        return true
    }

    func setDefaultCalendar(_ identifier: String?) {
        defaultCalendarIdentifier = identifier
        if let identifier { UserDefaults.standard.set(identifier, forKey: "timeline.defaultCalendarIdentifier") }
        else { UserDefaults.standard.removeObject(forKey: "timeline.defaultCalendarIdentifier") }
    }

    func setDefaultReminderList(_ identifier: String?) {
        defaultReminderListIdentifier = identifier
        if let identifier { UserDefaults.standard.set(identifier, forKey: "timeline.defaultReminderListIdentifier") }
        else { UserDefaults.standard.removeObject(forKey: "timeline.defaultReminderListIdentifier") }
    }

    func setAppearance(_ value: TimelineAppearance) {
        appearance = value
        UserDefaults.standard.set(value.rawValue, forKey: "timeline.appearance")
    }

    func setCalendarVisible(_ identifier: String, isVisible: Bool) {
        setCalendarsVisible([identifier], isVisible: isVisible)
    }

    func setCalendarsVisible(_ identifiers: [String], isVisible: Bool) {
        guard !identifiers.isEmpty else { return }
        if isVisible {
            hiddenCalendarIdentifiers.subtract(identifiers)
        } else {
            hiddenCalendarIdentifiers.formUnion(identifiers)
        }
        UserDefaults.standard.set(Array(hiddenCalendarIdentifiers), forKey: "timeline.hiddenCalendarIdentifiers")
        refreshCalendarEvents()
    }

    func makePreferencesBackup() -> TimelinePreferencesBackup {
        TimelinePreferencesBackup(
            appearance: appearance.rawValue,
            hiddenCalendarIdentifiers: hiddenCalendarIdentifiers.sorted(),
            defaultCalendarIdentifier: defaultCalendarIdentifier,
            defaultReminderListIdentifier: defaultReminderListIdentifier,
            reminderNotificationsEnabled: notificationService.isEnabled,
            eventNotificationsEnabled: notificationService.eventNotificationsEnabled,
            eventLeadTimeMinutes: notificationService.eventLeadTimeMinutes
        )
    }

    func restorePreferences(from backup: TimelinePreferencesBackup) async {
        guard let restoredAppearance = TimelineAppearance(rawValue: backup.appearance) else { return }
        setAppearance(restoredAppearance)
        hiddenCalendarIdentifiers = Set(backup.hiddenCalendarIdentifiers)
        setDefaultCalendar(backup.defaultCalendarIdentifier)
        setDefaultReminderList(backup.defaultReminderListIdentifier)
        await notificationService.restorePreferences(
            remindersEnabled: backup.reminderNotificationsEnabled,
            eventsEnabled: backup.eventNotificationsEnabled,
            leadTimeMinutes: backup.eventLeadTimeMinutes
        )
        // The explicit notification refresh below owns this restore cycle.
        // Avoid scheduling a second 60-day EventKit fetch from the calendar refresh.
        refreshCalendarEvents(refreshNotifications: false)
        await refreshReminderNotifications()
        await refreshEventNotifications()
    }

    func refreshReminderNotifications() async {
        reminderRefreshRevision &+= 1
        let revision = reminderRefreshRevision
        reminderAccess.refreshAuthorizationStatus()
        // A missing EventKit read grant is not an empty reminder list.
        // Keep the last known schedule until a successful fetch can replace it.
        guard reminderAccess.accessState.canReadReminders else { return }
        let reminders = await reminderAccess.fetchIncompleteReminders()
        guard revision == reminderRefreshRevision else { return }
        guard let reminders else { return }
        await notificationService.refreshScheduledReminders(reminders)
    }

    func refreshEventNotifications() async {
        eventNotificationRefreshRevision &+= 1
        let revision = eventNotificationRefreshRevision
        // A temporarily unavailable calendar store must not be interpreted as
        // an empty event list; retain the last successfully scheduled reminders.
        guard notificationService.eventNotificationsEnabled, isCalendarConnected else { return }
        let events = calendarAccess.fetchEvents(from: .now, to: Calendar.current.date(byAdding: .day, value: 60, to: .now) ?? .now, calendarIdentifiers: visibleCalendarIdentifiers)
        guard revision == eventNotificationRefreshRevision else { return }
        await notificationService.refreshScheduledEvents(events)
    }
}

enum TimelineAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum TimelineTab: String, CaseIterable, Identifiable {
    case today = "Idag"
    case calendar = "Kalender"
    case tasks = "Uppgifter"
    case reminders = "Påminnelser"
    case more = "Mer"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .today: "calendar.day.timeline.left"
        case .calendar: "calendar"
        case .tasks: "checkmark.circle"
        case .reminders: "bell"
        case .more: "line.3.horizontal"
        }
    }
}

struct TimelineRootView: View {
    @Environment(TimelineAppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        selectedContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { TimelineAuroraBackground() }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                auroraNavigation
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 5)
            }
            .tint(TimelineColor.accent)
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                appState.notificationService.refreshStatus()
                appState.refreshCalendarEvents()
                Task { await appState.refreshReminderNotifications() }
            }
    }

    @ViewBuilder
    private var selectedContent: some View {
        switch appState.selectedTab {
        case .today:
            AgendaView()
        case .calendar:
            CalendarOverviewView()
        case .tasks:
            TasksView()
        case .reminders:
            RemindersView()
        case .more:
            MoreSettingsView()
        }
    }

    private var auroraNavigation: some View {
        HStack(spacing: 0) {
            ForEach(TimelineTab.allCases) { tab in
                let selected = appState.selectedTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appState.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 19, weight: selected ? .semibold : .regular))
                            .frame(height: 22)
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: selected ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(selected ? TimelineColor.accent : Color.primary.opacity(0.58))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 11)
                    .padding(.bottom, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .background {
            TimelineColor.canvas
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.10))
                        .frame(height: 0.7)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

struct PlaceholderSectionView: View {
    let title: String
    let subtitle: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: "calendar", description: Text(subtitle))
                .navigationTitle(title)
        }
    }
}
