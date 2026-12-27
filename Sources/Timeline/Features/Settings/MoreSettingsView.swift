import SwiftUI
import EventKit
import UIKit

struct MoreSettingsView: View {
    @Environment(TimelineAppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
    @State private var calendars: [EKCalendar] = []
    @State private var isConnecting = false
    @State private var reminderLists: [EKCalendar] = []
    @State private var isConnectingReminders = false
    @State private var isUpdatingNotifications = false
    @State private var reminderNotificationError: String?
    @State private var calendarNotificationError: String?
    @State private var backupDocument: PreferencesBackupDocument?
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var pendingBackup: TimelinePreferencesBackup?
    @State private var isConfirmingRestore = false
    @State private var backupMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                introSection
                planningSection
                appearanceSection
                calendarSection
                reminderListsSection
                reminderNotificationsSection
                calendarNotificationsSection
                backupSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background { TimelineAuroraBackground() }
            .tint(TimelineColor.accent)
            .scrollIndicators(.hidden)
            .navigationTitle("Mer")
            .toolbarBackground(.hidden, for: .navigationBar)
            .scrollIndicators(.hidden)
        }
        .fileExporter(
            isPresented: $isExportingBackup,
            document: backupDocument,
            contentType: .json,
            defaultFilename: "TIMELINE-installningar"
        ) { result in
            if case .failure(let error) = result {
                backupMessage = "Säkerhetskopian kunde inte exporteras: \(error.localizedDescription)"
            }
            backupDocument = nil
        }
        .fileImporter(
            isPresented: $isImportingBackup,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleBackupImport(result)
        }
        .confirmationDialog(
            "Ersätta TIMELINE:s inställningar?",
            isPresented: $isConfirmingRestore,
            titleVisibility: .visible
        ) {
            Button("Återställ inställningar", role: .destructive) {
                guard let backup = pendingBackup else { return }
                Task {
                    await appState.restorePreferences(from: backup)
                    loadCalendars()
                    loadReminderLists()
                    pendingBackup = nil
                    backupMessage = "TIMELINE:s inställningar har återställts."
                }
            }
            Button("Avbryt", role: .cancel) { pendingBackup = nil }
        } message: {
            Text("Nuvarande tema, kalenderfilter, standardval och notisinställningar ersätts. Dina Apple-händelser och påminnelser påverkas inte.")
        }
        .alert("Säkerhetskopia", isPresented: Binding(
            get: { backupMessage != nil },
            set: { if !$0 { backupMessage = nil } }
        )) {
            Button("OK") { backupMessage = nil }
        } message: {
            Text(backupMessage ?? "")
        }
        .task {
            refreshSettingsData()
            await appState.refreshReminderNotifications()
            await appState.refreshEventNotifications()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Permissions and default lists may have changed in iOS Settings
            // while TIMELINE was inactive.
            refreshSettingsData()
            appState.notificationService.refreshStatus()
        }
    }


    private var introSection: some View {
                Section {
                    TimelineSectionCard(tint: TimelineColor.violet, padding: 18) {
                        HStack(spacing: 14) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 23, weight: .semibold))
                                .foregroundStyle(TimelineColor.auroraGradient)
                                .frame(width: 52, height: 52)
                                .background(TimelineColor.violet.opacity(0.14), in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Din TIMELINE").font(.headline.weight(.bold))
                                Text("Anpassa kalender, påminnelser och upplevelse.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

    }

    private var planningSection: some View {
                Section("Planering") {
                    NavigationLink {
                        PlanningOverviewView()
                    } label: {
                        Label("Överblick", systemImage: "chart.bar.xaxis")
                    }
                }

    }

    private var appearanceSection: some View {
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

    }

    private var calendarSection: some View {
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
                            if let error = appState.calendarAccess.lastError {
                                Text(error)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                            if appState.calendarAccess.accessState == .notDetermined {
                                Button {
                                    Task { await connectCalendar() }
                                } label: {
                                    if isConnecting { ProgressView() } else { Text("Ge åtkomst till Apple Kalender") }
                                }
                                .disabled(isConnecting)
                            } else if appState.calendarAccess.accessState == .denied ||
                                        appState.calendarAccess.accessState == .writeOnly ||
                                        appState.calendarAccess.accessState == .restricted ||
                                        appState.calendarAccess.accessState == .unknown {
                                Button {
                                    openAppSettings()
                                } label: {
                                    Label("Öppna iOS-inställningar", systemImage: "arrow.up.right.square")
                                }
                            }
                        }
                    }
                } header: {
                    Text("Kalendrar")
                } footer: {
                    Text("Dölj kalendrar som du inte vill se i agendan och kalenderns vyer. Händelserna finns kvar i Apple Kalender.")
                }

    }

    private var reminderListsSection: some View {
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
                            if let error = appState.reminderAccess.lastError {
                                Text(error)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                            if appState.reminderAccess.accessState == .notDetermined {
                                Button {
                                    Task { await connectReminders() }
                                } label: {
                                    if isConnectingReminders { ProgressView() } else { Text("Ge åtkomst till Apple Påminnelser") }
                                }
                                .disabled(isConnectingReminders)
                            } else if appState.reminderAccess.accessState == .denied ||
                                        appState.reminderAccess.accessState == .writeOnly ||
                                        appState.reminderAccess.accessState == .restricted ||
                                        appState.reminderAccess.accessState == .unknown {
                                Button {
                                    openAppSettings()
                                } label: {
                                    Label("Öppna iOS-inställningar", systemImage: "arrow.up.right.square")
                                }
                            }
                        }
                    }
                } header: {
                    Text("Påminnelser")
                } footer: {
                    Text("Välj var nya påminnelser ska sparas. Befintliga påminnelser behåller alltid sin nuvarande lista.")
                }

    }

    private var reminderNotificationsSection: some View {
                Section {
                    if !appState.notificationService.canSchedule {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(appState.notificationService.authorizationStatus == .denied
                                 ? "Notisåtkomst är avstängd för TIMELINE. Aktivera den i iOS-inställningarna."
                                 : "Ge TIMELINE tillåtelse att skicka notiser. Detta är separat från åtkomst till Kalender och Påminnelser.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button {
                                if appState.notificationService.authorizationStatus == .denied {
                                    openAppSettings()
                                } else {
                                    Task {
                                        let granted = await appState.notificationService.requestAuthorization()
                                        if !granted {
                                            reminderNotificationError = appState.notificationService.lastError
                                        }
                                    }
                                }
                            } label: {
                                Label(
                                    appState.notificationService.authorizationStatus == .denied
                                        ? "Öppna iOS-inställningar"
                                        : "Tillåt notiser",
                                    systemImage: "bell.badge"
                                )
                            }
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { appState.notificationService.isEnabled },
                        set: { enabled in
                            isUpdatingNotifications = true
                            Task {
                                if enabled {
                                    appState.reminderAccess.refreshAuthorizationStatus()
                                    guard appState.reminderAccess.accessState.canReadReminders else {
                                        reminderNotificationError = "Full läsbehörighet till Apple Påminnelser krävs för att aktivera notiser."
                                        isUpdatingNotifications = false
                                        return
                                    }
                                    guard let reminders = await appState.reminderAccess.fetchIncompleteReminders() else {
                                        reminderNotificationError = appState.reminderAccess.lastError
                                            ?? "Påminnelser kunde inte hämtas. Befintliga notiser har lämnats oförändrade."
                                        isUpdatingNotifications = false
                                        return
                                    }
                                    reminderNotificationError = nil
                                    let didUpdate = await appState.notificationService.setEnabled(true, reminders: reminders)
                                    if !didUpdate {
                                        reminderNotificationError = appState.notificationService.lastError
                                            ?? "Påminnelsenotiser kunde inte aktiveras. Kontrollera notisbehörigheten i iOS-inställningarna och försök igen."
                                    }
                                } else {
                                    reminderNotificationError = nil
                                    _ = await appState.notificationService.setEnabled(false, reminders: [])
                                }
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

                    if let reminderNotificationError {
                        Text(reminderNotificationError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if let error = appState.notificationService.lastError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    LabeledContent("Schemalagda notiser", value: "\(appState.notificationService.pendingCount)")
                    if appState.notificationService.authorizationStatus == .denied {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notiser är avstängda för TIMELINE i iOS-inställningarna. Aktivera notiser där för att få både påminnelse- och kalendernotiser.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button {
                                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                                UIApplication.shared.open(url)
                            } label: {
                                Label("Öppna iOS-inställningar", systemImage: "arrow.up.right.square")
                            }
                        }
                    }
                } header: {
                    Text("Notiser")
                } footer: {
                    Text("TIMELINE schemalägger notiser för kommande daterade Apple-påminnelser. Datum utan angiven tid får en notis klockan 09.00. Högst 30 kommande påminnelser schemaläggs åt gången.")
                }

    }

    private var calendarNotificationsSection: some View {
                Section {
                    Toggle(isOn: Binding(
                        get: { appState.notificationService.eventNotificationsEnabled },
                        set: { enabled in
                            isUpdatingNotifications = true
                            Task {
                                calendarNotificationError = nil
                                appState.calendarAccess.refreshAuthorizationStatus()
                                if enabled && !appState.calendarAccess.accessState.canReadEvents {
                                    calendarNotificationError = "Full kalenderåtkomst krävs för att aktivera kalendernotiser. Ge TIMELINE åtkomst i iOS-inställningarna och försök igen."
                                    isUpdatingNotifications = false
                                    return
                                }
                                let events = enabled ? upcomingCalendarEvents() : []
                                let didUpdate = await appState.notificationService.setEventNotificationsEnabled(enabled, events: events)
                                if enabled && !didUpdate {
                                    calendarNotificationError = appState.notificationService.lastError
                                        ?? "Kalendernotiser kunde inte aktiveras. Kontrollera notisbehörigheten i iOS-inställningarna och försök igen."
                                }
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
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Tidsatta händelser får en notis vald tid före start. Heldagshändelser får en notis klockan 09.00 samma dag. Högst 30 kommande händelser schemaläggs åt gången.")
                        if let calendarNotificationError {
                            Text(calendarNotificationError)
                                .foregroundStyle(.red)
                        }
                    }
                }

    }

    private var backupSection: some View {
                Section {
                    Button {
                        backupDocument = PreferencesBackupDocument(backup: appState.makePreferencesBackup())
                        isExportingBackup = true
                    } label: {
                        Label("Exportera inställningar", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        isImportingBackup = true
                    } label: {
                        Label("Importera inställningar", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Säkerhetskopia")
                } footer: {
                    Text("Exporten innehåller TIMELINE:s tema, kalenderfilter, standardval och notisinställningar. Händelser och påminnelser i Apple Kalender och Apple Påminnelser ingår inte. Import ersätter motsvarande TIMELINE-inställningar efter bekräftelse.")
                }

    }

    private var aboutSection: some View {
                Section("Om TIMELINE") {
                    LabeledContent("Version", value: "Förhandsversion")
                    LabeledContent("Kalenderdata", value: "Apple Kalender")
                    LabeledContent("Påminnelser", value: "Apple Påminnelser")
                }
    }

    private func handleBackupImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let backup = try decoder.decode(TimelinePreferencesBackup.self, from: data)
            try backup.validate()
            pendingBackup = backup
            isConfirmingRestore = true
        } catch {
            backupMessage = "Filen kunde inte läsas som en giltig TIMELINE-säkerhetskopia: \(error.localizedDescription)"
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

    private func refreshSettingsData() {
        loadCalendars()
        loadReminderLists()
    }

    private func loadCalendars() {
        appState.calendarAccess.refreshAuthorizationStatus()
        calendars = appState.calendarAccess.availableCalendars()
        guard appState.calendarAccess.accessState.canReadEvents else { return }
        if let selected = appState.defaultCalendarIdentifier,
           !calendars.contains(where: { $0.calendarIdentifier == selected }) {
            appState.setDefaultCalendar(nil)
        }
    }

    private func loadReminderLists() {
        appState.reminderAccess.refreshAuthorizationStatus()
        reminderLists = appState.reminderAccess.availableReminderLists()
        guard appState.reminderAccess.accessState.canReadReminders else { return }
        if let selected = appState.defaultReminderListIdentifier,
           !reminderLists.contains(where: { $0.calendarIdentifier == selected }) {
            appState.setDefaultReminderList(nil)
        }
    }

    @MainActor
    private func connectReminders() async {
        isConnectingReminders = true
        _ = await appState.reminderAccess.requestFullAccess()
        loadReminderLists()
        await appState.refreshReminderNotifications()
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

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
