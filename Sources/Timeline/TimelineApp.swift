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

    func refreshCalendarEvents() {
        calendarAccess.refreshAuthorizationStatus()
        guard isCalendarConnected else {
            calendarItems = []
            calendarDataRevision &+= 1
            Task { await refreshEventNotifications() }
            return
        }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: selectedDate)
        let end = calendar.date(byAdding: .day, value: 15, to: start) ?? start
        isLoadingCalendar = true
        calendarItems = calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: visibleCalendarIdentifiers)
        calendarDataRevision &+= 1
        isLoadingCalendar = false
        Task { await refreshEventNotifications() }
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
        if isVisible {
            hiddenCalendarIdentifiers.remove(identifier)
        } else {
            hiddenCalendarIdentifiers.insert(identifier)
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
        UserDefaults.standard.set(backup.hiddenCalendarIdentifiers, forKey: "timeline.hiddenCalendarIdentifiers")
        setDefaultCalendar(backup.defaultCalendarIdentifier)
        setDefaultReminderList(backup.defaultReminderListIdentifier)

        await notificationService.restorePreferences(
            remindersEnabled: backup.reminderNotificationsEnabled,
            eventsEnabled: backup.eventNotificationsEnabled,
            leadTimeMinutes: backup.eventLeadTimeMinutes
        )
        refreshCalendarEvents()
        await refreshReminderNotifications()
    }

    func refreshEventNotifications() async {
        eventNotificationRefreshRevision &+= 1
        let revision = eventNotificationRefreshRevision
        calendarAccess.refreshAuthorizationStatus()
        guard calendarAccess.accessState.canReadEvents else {
            await notificationService.cancelScheduledEvents()
            return
        }
        let start = Date.now
        let end = Calendar.current.date(byAdding: .day, value: 60, to: start) ?? start
        let events = calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: visibleCalendarIdentifiers)
        guard revision == eventNotificationRefreshRevision else { return }
        await notificationService.refreshScheduledEvents(events)
    }

    func refreshReminderNotifications() async {
        reminderRefreshRevision &+= 1
        let revision = reminderRefreshRevision
        reminderAccess.refreshAuthorizationStatus()
        guard reminderAccess.accessState.canReadReminders else {
            await notificationService.cancelScheduledReminders()
            return
        }
        let reminders = await reminderAccess.fetchIncompleteReminders()
        guard revision == reminderRefreshRevision else { return }
        await notificationService.refreshScheduledReminders(reminders)
    }

    func connectCalendar() async {
        isLoadingCalendar = true
        let granted = await calendarAccess.requestFullAccess()
        if granted {
            refreshCalendarEvents()
        }
        isLoadingCalendar = false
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
    case overview = "Överblick"
    case tasks = "Uppgifter"
    case reminders = "Påminnelser"
    case more = "Mer"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .today: "calendar.day.timeline.left"
        case .calendar: "calendar"
        case .overview: "chart.bar.xaxis"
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
        TabView(selection: Binding(
            get: { appState.selectedTab },
            set: { appState.selectedTab = $0 }
        )) {
            AgendaView()
                .tabItem { Label("Idag", systemImage: TimelineTab.today.symbol) }
                .tag(TimelineTab.today)

            CalendarOverviewView()
                .tabItem { Label("Kalender", systemImage: TimelineTab.calendar.symbol) }
                .tag(TimelineTab.calendar)

            PlanningOverviewView()
                .tabItem { Label("Överblick", systemImage: TimelineTab.overview.symbol) }
                .tag(TimelineTab.overview)

            TasksView()
                .tabItem { Label("Uppgifter", systemImage: TimelineTab.tasks.symbol) }
                .tag(TimelineTab.tasks)

            RemindersView()
                .tabItem { Label("Påminnelser", systemImage: TimelineTab.reminders.symbol) }
                .tag(TimelineTab.reminders)

            MoreSettingsView()
                .tabItem { Label("Mer", systemImage: TimelineTab.more.symbol) }
                .tag(TimelineTab.more)
        }
        .tint(TimelineColor.accent)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            appState.refreshCalendarEvents()
            Task {
                await appState.refreshReminderNotifications()
            }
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
