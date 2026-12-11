import SwiftUI
import EventKit

struct MoreSettingsView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var calendars: [EKCalendar] = []
    @State private var isConnecting = false
    @State private var reminderLists: [EKCalendar] = []
    @State private var isConnectingReminders = false
    @State private var isUpdatingNotifications = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Utseende") {
                    Picker("Tema", selection: Binding(
                        get: { appState.appearance },
                        set: { appState.setAppearance($0) }
                    )) {
                        Text("Följ systemet").tag(TimelineAppearance.system)
                        Text("Ljust").tag(TimelineAppearance.light)
                        Text("Mörkt").tag(TimelineAppearance.dark)
                    }
                }

                Section {
                    if appState.calendarAccess.accessState.canReadEvents {
                        if calendars.isEmpty {
                            Text("Inga kalendrar hittades.")
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("Standardkalender för nya händelser", selection: Binding(
                                get: { appState.defaultCalendarIdentifier },
                                set: { appState.setDefaultCalendar($0) }
                            )) {
                                Text("Apple Kalenders standard").tag(nil as String?)
                                ForEach(calendars, id: \.calendarIdentifier) { calendar in
                                    Text(calendar.title).tag(calendar.calendarIdentifier as String?)
                                }
                            }
                            ForEach(calendars, id: \.calendarIdentifier) { calendar in
                                Toggle(isOn: visibilityBinding(for: calendar)) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(calendar.title)
                                        Text(calendar.source.title)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(calendarAccessMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if appState.calendarAccess.accessState == .notDetermined {
                                Button {
                                    Task { await connectCalendar() }
                                } label: {
                                    if isConnecting { ProgressView() } else { Text("Anslut Apple Kalender") }
                                }
                                .disabled(isConnecting)
                            }
                        }
                    }
                } header: {
                    Text("Kalendrar")
                } footer: {
                    Text("Dölj kalendrar som du inte vill se i agendan och kalenderns vyer. Händelserna finns kvar i Apple Kalender.")
                }

                Section {
                    if appState.reminderAccess.accessState.canReadReminders {
                        if reminderLists.isEmpty {
                            Text("Inga påminnelselistor hittades.")
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("Standardlista för nya påminnelser", selection: Binding(
                                get: { appState.defaultReminderListIdentifier },
                                set: { appState.setDefaultReminderList($0) }
                            )) {
                                Text("Apple Påminnelsers standard").tag(nil as String?)
                                ForEach(reminderLists, id: \.calendarIdentifier) { list in
                                    Text(list.title).tag(list.calendarIdentifier as String?)
                                }
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(reminderAccessMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if appState.reminderAccess.accessState == .notDetermined {
                                Button {
                                    Task { await connectReminders() }
                                } label: {
                                    if isConnectingReminders { ProgressView() } else { Text("Anslut Apple Påminnelser") }
                                }
                                .disabled(isConnectingReminders)
                            }
                        }
                    }
                } header: {
                    Text("Påminnelser")
                } footer: {
                    Text("Välj var nya påminnelser ska sparas. Befintliga påminnelser behåller alltid sin nuvarande lista.")
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { appState.notificationService.isEnabled },
                        set: { enabled in
                            isUpdatingNotifications = true
                            Task {
                                var reminders: [ReminderItem] = []
                                if enabled && appState.reminderAccess.accessState.canReadReminders {
                                    reminders = await appState.reminderAccess.fetchIncompleteReminders()
                                }
                                _ = await appState.notificationService.setEnabled(enabled, reminders: reminders)
                                isUpdatingNotifications = false
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Påminnelsenotiser")
                            Text("Skicka en lokal notis när en Apple-påminnelse förfaller.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(isUpdatingNotifications || !appState.reminderAccess.accessState.canReadReminders)

                    if !appState.reminderAccess.accessState.canReadReminders {
                        Text("Anslut Apple Påminnelser ovan för att kunna schemalägga notiser.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if isUpdatingNotifications {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Uppdaterar notiser…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let error = appState.notificationService.lastError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    LabeledContent("Schemalagda notiser", value: "\(appState.notificationService.pendingCount)")
                    if appState.notificationService.authorizationStatus == .denied {
                        Text("Notiser är avstängda för TIMELINE i iOS-inställningarna.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Notiser")
                } footer: {
                    Text("TIMELINE schemalägger notiser för kommande daterade Apple-påminnelser. Datum utan angiven tid får en notis klockan 09.00. Högst 60 kommande notiser schemaläggs åt gången.")
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { appState.notificationService.eventNotificationsEnabled },
                        set: { enabled in
                            isUpdatingNotifications = true
                            Task {
                                let events = upcomingCalendarEvents()
                                _ = await appState.notificationService.setEventNotificationsEnabled(enabled, events: events)
                                isUpdatingNotifications = false
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Kalendernotiser")
                            Text("Få en notis före kommande händelser i de kalendrar som visas.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(isUpdatingNotifications || !appState.calendarAccess.accessState.canReadEvents)

                    if appState.calendarAccess.accessState.canReadEvents {
                        Picker("Påminn mig", selection: Binding(
                            get: { appState.notificationService.eventLeadTimeMinutes },
                            set: { minutes in
                                Task {
                                    await appState.notificationService.setEventLeadTime(minutes, events: upcomingCalendarEvents())
                                }
                            }
                        )) {
                            Text("5 minuter före").tag(5)
                            Text("15 minuter före").tag(15)
                            Text("30 minuter före").tag(30)
                            Text("1 timme före").tag(60)
                        }
                        .disabled(isUpdatingNotifications || !appState.notificationService.eventNotificationsEnabled)
                    } else {
                        Text("Anslut Apple Kalender ovan för att kunna schemalägga kalendernotiser.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Kalendernotiser")
                } footer: {
                    Text("Tidsatta händelser får en notis vald tid före start. Heldagshändelser får en notis klockan 09.00 samma dag. Högst 60 kommande händelser schemaläggs åt gången.")
                }

                Section("Om TIMELINE") {
                    LabeledContent("Version", value: "Förhandsversion")
                    LabeledContent("Kalenderdata", value: "Apple Kalender")
                    LabeledContent("Påminnelser", value: "Apple Påminnelser")
                }
            }
            .navigationTitle("Mer")
        }
        .task {
            loadCalendars()
            loadReminderLists()
            appState.notificationService.refreshStatus()
            await appState.refreshReminderNotifications()
            await appState.refreshEventNotifications()
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            loadCalendars()
            loadReminderLists()
            Task {
                await appState.refreshReminderNotifications()
                await appState.refreshEventNotifications()
            }
        }
    }

    private func upcomingCalendarEvents() -> [AgendaItem] {
        let start = Date.now
        let end = Calendar.current.date(byAdding: .day, value: 60, to: start) ?? start
        return appState.calendarAccess.fetchEvents(
            from: start,
            to: end,
            calendarIdentifiers: appState.visibleCalendarIdentifiers
        )
    }

    private var reminderAccessMessage: String {
        switch appState.reminderAccess.accessState {
        case .notDetermined: "Anslut Apple Påminnelser för att välja standardlista."
        case .writeOnly: "Full åtkomst krävs för att visa och välja påminnelselistor."
        case .denied: "Åtkomst nekad. Ändra behörigheten i iOS-inställningarna."
        case .restricted: "Påminnelser är begränsade på enheten."
        case .unknown: "Behörighetsstatus kunde inte fastställas."
        case .fullAccess: ""
        }
    }

    private var calendarAccessMessage: String {
        switch appState.calendarAccess.accessState {
        case .notDetermined:
            "Anslut Apple Kalender för att välja vilka kalendrar som visas."
        case .writeOnly:
            "Läsbehörighet krävs för att visa och filtrera kalendrar."
        case .denied:
            "Kalenderåtkomst nekad. Ändra behörigheten i iOS-inställningarna."
        case .restricted:
            "Kalenderåtkomst är begränsad på enheten."
        case .unknown:
            "Kalenderbehörigheten kunde inte fastställas."
        case .fullAccess:
            ""
        }
    }

    private func visibilityBinding(for calendar: EKCalendar) -> Binding<Bool> {
        Binding(
            get: { !appState.hiddenCalendarIdentifiers.contains(calendar.calendarIdentifier) },
            set: { appState.setCalendarVisible(calendar.calendarIdentifier, isVisible: $0) }
        )
    }

    private func loadCalendars() {
        appState.calendarAccess.refreshAuthorizationStatus()
        calendars = appState.calendarAccess.availableCalendars()
    }

    private func loadReminderLists() {
        appState.reminderAccess.refreshAuthorizationStatus()
        reminderLists = appState.reminderAccess.availableReminderLists()
    }

    @MainActor
    private func connectReminders() async {
        isConnectingReminders = true
        _ = await appState.reminderAccess.requestFullAccess()
        loadReminderLists()
        isConnectingReminders = false
    }

    @MainActor
    private func connectCalendar() async {
        isConnecting = true
        _ = await appState.calendarAccess.requestFullAccess()
        loadCalendars()
        appState.refreshCalendarEvents()
        isConnecting = false
    }
}
