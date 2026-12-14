import SwiftUI
import EventKit

/// Planning overview built directly from EventKit-backed calendar and reminder data.
struct PlanningOverviewView: View {
    @Environment(TimelineAppState.self) private var appState
    @State private var events: [AgendaItem] = []
    @State private var reminders: [ReminderItem] = []
    @State private var isLoading = false
    @State private var loadError: String?

    private let calendar = Calendar.current

    private var horizonEvents: [AgendaItem] {
        events.filter { $0.start >= calendar.startOfDay(for: .now) }
    }

    private var upcomingMilestones: [AgendaItem] {
        horizonEvents.sorted { $0.start < $1.start }.prefix(6).map { $0 }
    }

    private var next30: [AgendaItem] { eventsInNextDays(30) }
    private var next60: [AgendaItem] { eventsInNextDays(60) }
    private var next90: [AgendaItem] { eventsInNextDays(90) }

    private var weekEvents: [AgendaItem] {
        PlanningWeekMetrics.events(in: events, containing: .now, calendar: calendar)
    }

    private var weekDays: [(date: Date, count: Int)] {
        PlanningWeekMetrics.days(in: events, containing: .now, calendar: calendar)
    }

    private var freeDayCount: Int { weekDays.filter { $0.count == 0 }.count }
    private var busiestDay: (date: Date, count: Int)? { weekDays.max { $0.count < $1.count } }

    private var nextOpenWindow: (start: Date, end: Date)? {
        SmartAvailabilityCalculator.nextWindow(
            events: events,
            now: .now,
            calendar: calendar
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let loadError {
                        ContentUnavailableView("Överblicken kunde inte uppdateras", systemImage: "exclamationmark.triangle", description: Text(loadError))
                    }

                    forwardLookingSection
                    weeklyPulseSection
                    smartSlotSection
                    lifeTimelineSection
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Överblick")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await refresh() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                    .accessibilityLabel("Uppdatera överblick")
                }
            }
            .overlay {
                if isLoading && events.isEmpty {
                    ProgressView("Hämtar din planering…")
                }
            }
        }
        .task { await refresh() }
        .onChange(of: appState.calendarDataRevision) { _, _ in Task { await refresh() } }
        .onChange(of: appState.eventStoreRevision) { _, _ in Task { await refresh() } }
    }

    private var forwardLookingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Framåtspanaren", subtitle: "Det som närmar sig")
            HStack(spacing: 10) {
                horizonCard("30 dagar", events: next30, accent: TimelineColor.accent)
                horizonCard("60 dagar", events: next60, accent: .purple)
                horizonCard("90 dagar", events: next90, accent: .orange)
            }
            if let next = horizonEvents.first {
                Button {
                    appState.selectedDate = next.start
                    appState.selectedTab = .today
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.title2)
                            .foregroundStyle(TimelineColor.accent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Nästa kalenderhändelse").font(.caption).foregroundStyle(.secondary)
                            Text(next.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(next.start.formatted(date: .abbreviated, time: next.isAllDay ? .omitted : .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var weeklyPulseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Veckans puls", subtitle: "Vecka \(ISOWeek.number(for: .now)) · \(ISOWeek.weekYear(for: .now))")
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    metric("Händelser", value: "\(weekEvents.count)", symbol: "calendar")
                    Spacer()
                    metric("Lediga dagar", value: "\(freeDayCount)", symbol: "sun.max")
                    Spacer()
                    metric("Uppgifter", value: "\(reminders.count)", symbol: "checkmark.circle")
                }
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(weekDays, id: \.date) { day in
                        VStack(spacing: 6) {
                            Text(day.count == 0 ? " " : "\(day.count)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Capsule()
                                .fill(day.count == 0 ? Color.secondary.opacity(0.16) : TimelineColor.accent.opacity(min(1, 0.35 + Double(day.count) * 0.14)))
                                .frame(height: CGFloat(max(8, min(54, day.count * 12 + 8))))
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                if let busiestDay, busiestDay.count > 0 {
                    Text("Mest inbokat: \(busiestDay.date.formatted(.dateTime.weekday(.wide).day().locale(Locale(identifier: "sv_SE"))))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var smartSlotSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Smart lucka", subtitle: "Ledig tid att använda")
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(TimelineColor.accent)
                VStack(alignment: .leading, spacing: 4) {
                    if let slot = nextOpenWindow {
                        Text("Nästa lediga fönster").font(.subheadline.weight(.semibold))
                        Text("\(slot.start.formatted(date: .omitted, time: .shortened))–\(slot.end.formatted(date: .omitted, time: .shortened)) · minst 45 minuter")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Ingen tydlig lucka idag").font(.subheadline.weight(.semibold))
                        Text("Vi hittar en lucka på minst 45 minuter mellan 08 och 18 när kalendern tillåter det.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var lifeTimelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Livets tidslinje", subtitle: "Datum att se fram emot")
            VStack(alignment: .leading, spacing: 0) {
                if upcomingMilestones.isEmpty {
                    ContentUnavailableView("Inga kommande datum ännu", systemImage: "sparkles", description: Text("Lägg till födelsedagar, resor och andra viktiga datum i en av dina valda Apple-kalendrar så visas de här."))
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(upcomingMilestones.enumerated()), id: \.element.id) { index, item in
                        Button {
                            appState.selectedDate = item.start
                            appState.selectedTab = .today
                        } label: {
                            HStack(spacing: 12) {
                                VStack(spacing: 2) {
                                    Text(item.start.formatted(.dateTime.day()))
                                        .font(.title3.weight(.bold).monospacedDigit())
                                    Text(item.start.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "sv_SE"))))
                                        .font(.caption2.weight(.medium))
                                }
                                .frame(width: 42)
                                .foregroundStyle(TimelineColor.accent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text("Vecka \(ISOWeek.number(for: item.start)) · om \(max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: item.start)).day ?? 0)) dagar")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                        if index < upcomingMilestones.count - 1 {
                            Divider()
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func sectionHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.title3.weight(.bold))
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func horizonCard(_ title: String, events: [AgendaItem], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text("\(events.count)").font(.title2.weight(.bold).monospacedDigit())
            Text("händelser").font(.caption2).foregroundStyle(.secondary)
            RoundedRectangle(cornerRadius: 2).fill(accent).frame(height: 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func metric(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).foregroundStyle(TimelineColor.accent)
            Text(value).font(.title3.weight(.bold).monospacedDigit())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func eventsInNextDays(_ days: Int) -> [AgendaItem] {
        let start = calendar.startOfDay(for: .now)
        let end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        return events.filter { $0.start >= start && $0.start < end }
    }

    @MainActor
    private func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        loadError = nil
        appState.calendarAccess.refreshAuthorizationStatus()
        if appState.calendarAccess.accessState.canReadEvents {
            let start = calendar.startOfDay(for: .now)
            let end = calendar.date(byAdding: .day, value: 366, to: start) ?? start
            events = appState.calendarAccess.fetchEvents(from: start, to: end, calendarIdentifiers: appState.visibleCalendarIdentifiers)
        } else {
            events = []
            loadError = "Ge TIMELINE kalenderåtkomst i Inställningar för att visa kommande händelser och hitta lediga luckor."
        }

        appState.reminderAccess.refreshAuthorizationStatus()
        if appState.reminderAccess.accessState.canReadReminders {
            reminders = await appState.reminderAccess.fetchIncompleteReminders()
        } else {
            reminders = []
            if loadError == nil {
                loadError = "Ge TIMELINE åtkomst till Påminnelser för att visa dina uppgifter i överblicken."
            }
        }
        isLoading = false
    }
    private static func isoWeekCalendar(from calendar: Calendar) -> Calendar {
        var value = calendar
        value.firstWeekday = 2
        value.minimumDaysInFirstWeek = 4
        return value
    }
}


enum SmartAvailabilityCalculator {
    static func nextWindow(
        events: [AgendaItem],
        now currentDate: Date,
        calendar: Calendar,
        openingHour: Int = 8,
        closingHour: Int = 18,
        minimumDuration: TimeInterval = 45 * 60
    ) -> (start: Date, end: Date)? {
        let opening = calendar.date(bySettingHour: openingHour, minute: 0, second: 0, of: currentDate) ?? currentDate
        let now = max(currentDate, opening)
        let dayEnd = calendar.date(bySettingHour: closingHour, minute: 0, second: 0, of: now) ?? now
        guard now < dayEnd else { return nil }

        let busyIntervals = events
            .filter { !$0.isAllDay }
            .compactMap { event -> (start: Date, end: Date)? in
                let start = max(now, event.start)
                let end = min(dayEnd, event.end ?? event.start.addingTimeInterval(3600))
                // Include events that began yesterday but continue into today.
                guard end > start, event.start < dayEnd, end > now else { return nil }
                return (start, end)
            }
            .sorted { $0.start < $1.start }

        var cursor = now
        for interval in busyIntervals {
            if interval.start > cursor,
               interval.start.timeIntervalSince(cursor) >= minimumDuration {
                return (cursor, interval.start)
            }
            cursor = max(cursor, interval.end)
            if cursor >= dayEnd { return nil }
        }
        if dayEnd.timeIntervalSince(cursor) >= minimumDuration {
            return (cursor, dayEnd)
        }
        return nil
    }
}


enum PlanningWeekMetrics {
    static func events(in events: [AgendaItem], containing date: Date, calendar: Calendar) -> [AgendaItem] {
        let weekCalendar = isoWeekCalendar(from: calendar)
        let start = weekCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        let end = weekCalendar.date(byAdding: .day, value: 7, to: start) ?? start
        return events.filter { event in
            let eventEnd = event.end ?? event.start
            return event.start < end && eventEnd > start
        }
    }

    static func days(in events: [AgendaItem], containing date: Date, calendar: Calendar) -> [(date: Date, count: Int)] {
        let weekCalendar = isoWeekCalendar(from: calendar)
        let weekStart = weekCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let interval = CalendarDayInterval(containing: day, calendar: calendar)
            let count = events.filter { event in
                interval.overlaps(start: event.start, end: event.end ?? event.start)
            }.count
            return (day, count)
        }
    }
}
