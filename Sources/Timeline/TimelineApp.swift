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
        setDefaultCalendar(backup.defaultCalendarIdentifier)
        setDefaultReminderList(backup.defaultReminderListIdentifier)
        await notificationService.restorePreferences(
            remindersEnabled: backup.reminderNotificationsEnabled,
            eventsEnabled: backup.eventNotificationsEnabled,
            leadTimeMinutes: backup.eventLeadTimeMinutes
        )
        refreshCalendarEvents()
        await refreshReminderNotifications()
        await refreshEventNotifications()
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

    func refreshEventNotifications() async {
        eventNotificationRefreshRevision &+= 1
        let revision = eventNotificationRefreshRevision
        guard notificationService.eventNotificationsEnabled, isCalendarConnected else {
            await notificationService.cancelScheduledEvents()
            return
        }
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
        TabView(selection: Binding(
            get: { appState.selectedTab },
            set: { appState.selectedTab = $0 }
        )) {
            AgendaView().tabItem { Label("Idag", systemImage: TimelineTab.today.symbol) }.tag(TimelineTab.today)
            CalendarOverviewView().tabItem { Label("Kalender", systemImage: TimelineTab.calendar.symbol) }.tag(TimelineTab.calendar)
            TasksView().tabItem { Label("Uppgifter", systemImage: TimelineTab.tasks.symbol) }.tag(TimelineTab.tasks)
            RemindersView().tabItem { Label("Påminnelser", systemImage: TimelineTab.reminders.symbol) }.tag(TimelineTab.reminders)
            MoreSettingsView().tabItem { Label("Mer", systemImage: TimelineTab.more.symbol) }.tag(TimelineTab.more)
        }
        .background { TimelineAuroraBackground() }
        .toolbar(.hidden, for: .tabBar)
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

    private var auroraNavigation: some View {
        HStack(spacing: 3) {
            ForEach(TimelineTab.allCases) { tab in
                let selected = appState.selectedTab == tab
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        appState.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: selected ? 20 : 19, weight: selected ? .semibold : .medium))
                            .symbolVariant(selected ? .fill : .none)
                            .frame(height: 23)
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: selected ? .bold : .medium, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? TimelineColor.accent : Color.primary.opacity(0.76))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .fill(TimelineColor.accent.opacity(0.12))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                                        .strokeBorder(TimelineColor.accent.opacity(0.17), lineWidth: 0.8)
                                }
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(6)
        .frame(maxWidth: 620)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [TimelineColor.violet.opacity(0.34), Color.primary.opacity(0.08), TimelineColor.sky.opacity(0.25)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
        .shadow(color: TimelineColor.navy.opacity(0.13), radius: 20, x: 0, y: 8)
        .frame(maxWidth: .infinity)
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
