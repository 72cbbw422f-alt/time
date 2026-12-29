# TIMELINE – Product & Engineering Specification

Status: Foundation specification  
Product: TIMELINE  
Platforms: iOS and iPadOS  
Primary language: Swedish-first, localization-ready  
Design authority: The user's approved reference image "TIMELINE – Dagens agenda och framåt". This reference is binding. Do not redesign or introduce a different visual direction.

## 1. Product definition

TIMELINE is a native Apple calendar, tasks and reminders app. Its defining experience is a continuous agenda showing today and upcoming days in one vertically scrolling flow, inspired by the supplied Calendar 365 reference.

The app must prioritize:
- Reliable two-way integration with Apple Calendar.
- A combined, understandable view of calendar events and tasks/reminders.
- Fast scrolling, navigation and event editing.
- Stable behavior with large calendars and multiple calendar accounts.
- A faithful implementation of the approved visual reference.

## 2. Locked product decisions

- App name: TIMELINE.
- Platforms: iPhone and iPad from the first release.
- Appearance: user-selectable Light and Dark modes.
- Scope: calendar + tasks + reminders.
- Smart features: useful local/rule-based assistance first; no mandatory paid AI service.
- Primary landing view: Agenda – Today & Upcoming.
- Week numbers: visible consistently throughout all date/calendar views, using ISO 8601 week numbering (Monday start; week 1 contains the first Thursday).
- Apple Calendar integration: read and write calendar events using EventKit, subject to system permissions and account capabilities.
- Apple Reminders integration: use EventKit Reminders with its separate permission flow.
- The supplied design reference is authoritative. Do not invent a replacement design.

## 3. Design specification – binding

**Approved visual direction:** the premium Aurora / glassmorphic reference approved on 2026-12-20. This is the current design authority and supersedes earlier foundation wording that prohibited glass surfaces or gradients.

### iPhone
- Preserve the continuous multi-day agenda with Today and upcoming days in one vertical flow.
- Keep the approved header, date strip, navigation and floating add action hierarchy.
- Each date/day context must expose its ISO week number.
- Event cards retain rounded geometry, clear time/title hierarchy and source-calendar/category color accents.
- Dark and Light appearances must share the same layout, information hierarchy and component geometry.

### iPad
- Use a wide calendar workspace with a persistent navigation/calendar sidebar.
- Keep the multi-day calendar grid as the main work area.
- Calendar visibility controls and source-calendar color keys belong in the sidebar.
- Preserve the same event hierarchy, typography and visual language as iPhone while using the available width.
- Week numbers must remain visible in the grid and date-period navigation.

### Palette and materials
- Dark appearance: deep navy and near-black foundations.
- Use translucent, glass-like cards and restrained material depth.
- Warm amber/orange is the principal highlight, supported by violet/purple, cyan/sky and mint accents.
- Preserve distinct source-calendar colors for events; do not recolor external calendar events arbitrarily.
- Light appearance: a coordinated light surface treatment with the same amber, violet, cyan and mint identity, readable contrast and the same component hierarchy.
- Gradients and atmospheric light are permitted only as part of the approved Aurora visual language; do not add unrelated decorative effects.

### Non-negotiable design rules
- The approved 2026-12-20 reference remains binding. Do not redesign, simplify away, or reinterpret its visual hierarchy.
- Do not change navigation patterns, card geometry, spacing, typography or palette without explicit approval.
- Verify visual fidelity on real iPhone and iPad screens; simulator compilation alone is not visual QA.

## 4. Navigation and information architecture

Primary navigation follows the supplied reference:
- Idag / Agenda
- Kalender
- Uppgifter
- Påminnelser
- Mer

Calendar subviews:
- Agenda (default)
- Dag
- Vecka
- Månad
- År

The iPad sidebar may expose calendar groups and visibility toggles as depicted in the reference.

## 5. Functional requirements

### Agenda – Today & Upcoming (P0)
- Default landing screen.
- Horizontal date selector.
- Continuous vertical list grouped by day.
- Today followed by upcoming days without requiring a view switch.
- Show event time, title, calendar/category color and relevant location.
- Show tasks/reminders in a clear, distinguishable way without confusing them with timed events.
- Selecting a date scrolls to that day.
- Selecting an event opens its detail/edit view.
- Handle all-day events, multi-day events, overlapping events and empty days.
- Week number appears in the date/day context.

### Calendar views (P0)
- Day, week, month and year.
- Navigate forward/backward and jump to today.
- Show ISO week number wherever a week or date range is presented.
- Month view includes week-number gutter/labels.
- Week view labels the week number and date range.
- Year view shows month/week context without ambiguity at year boundaries.
- Date pickers and date selectors also show week number where practical.

### Calendar management (P0)
- List calendars from the user's permitted EventKit sources.
- Toggle calendar visibility.
- Preserve calendar colors where possible; provide a stable fallback mapping.
- Choose default calendar for new events.
- Create, edit, move and delete events.
- Support recurring events and exceptions.
- Support all-day events, locations, notes, URLs, alarms and attendees where EventKit and the source account permit them.
- Respect read-only calendars and account restrictions.
- Never silently create duplicate events.

### Tasks and reminders (P0)
- Integrate Apple Reminders through EventKit Reminders.
- Request reminders permission separately from calendar permission.
- Display lists and reminders, completion state, due dates and priorities when available.
- Create, edit, complete and delete reminders when authorized.
- Clearly communicate unavailable capabilities for read-only or restricted lists.
- Keep app-specific planning metadata separate from Apple-owned reminder records.

### Smart features (P1)
- Natural-language quick entry using local parsing for Swedish and English date/time phrases.
- Conflict detection.
- Suggested free slots based on visible calendars.
- Optional preparation-time and travel-time fields, stored as TIMELINE metadata unless supported by the event model.
- Local suggestions only in the initial release; no paid AI API dependency.
- Always preview parsed date/time before saving ambiguous input.

### Widgets and notifications (P1)
- WidgetKit widgets for upcoming agenda and today's tasks.
- Local notifications for user-configured reminders.
- Do not promise exact background refresh timing; iOS controls scheduling.
- Widget data must be refreshed through supported system mechanisms.

## 6. Apple integration and synchronization

Use EventKit as the source of truth for Apple calendar events and reminders. Do not create a shadow copy that can drift from system data.

### Calendar access
- Use the current EventKit authorization APIs appropriate to the deployment target.
- Handle full access, write-only access where applicable, denied, restricted and revoked states.
- Explain why access is requested before presenting the system prompt.
- Do not assume that access to calendars grants access to reminders.

### Event synchronization
- Query events using bounded date ranges, not an unbounded full-history fetch.
- Observe EventKit store-change notifications and refresh affected date ranges.
- Re-fetch from EventKit after external changes; do not rely on stale in-memory objects.
- Use stable EventKit identifiers carefully; identifiers can change in some synchronization scenarios. Reconcile against current store data.
- Handle edits made in Apple Calendar, iCloud, Google or Exchange accounts configured in iOS.
- Respect account provider sync latency and read-only restrictions.
- Do not claim instant cloud propagation: EventKit reflects the local system store; the account provider controls remote sync timing.
- Avoid writing back changes that originated from an external refresh.
- Use explicit save/delete flows and surface errors.
- Identify recurring occurrences by both EventKit event identifier and original occurrence date; never assume `eventIdentifier` alone identifies the displayed occurrence.
- Apply edits/deletions to the selected occurrence only unless the user explicitly chooses a broader series scope.
- Re-fetch the exact occurrence from a bounded EventKit query before writing; include detached-occurrence state in conflict checks.

### Conflict and deletion handling
- Never silently overwrite external changes.
- Re-fetch before applying a potentially stale edit.
- If the event changed since it was opened, present a safe resolution or refresh.
- Distinguish user deletion from an event temporarily missing during provider sync.
- Do not automatically recreate events that disappear from the store.

### Reminders
- Use the reminders-specific EventKit APIs and authorization.
- Fetch incomplete reminders efficiently; completed reminders can be loaded on demand.
- Handle list permissions and provider limitations.
- Keep TIMELINE-only task fields in the app's own store and associate them with external records using a robust mapping strategy.

## 7. Technical architecture

Recommended native stack:
- SwiftUI for all app UI.
- EventKit for calendar and reminders.
- SwiftData for TIMELINE-owned settings, task metadata, preferences and local indexes.
- UserNotifications for local notifications.
- WidgetKit for widgets.
- BackgroundTasks only for opportunistic refresh; never as a guaranteed real-time sync mechanism.
- XCTest and UI testing for regression coverage.

Suggested module boundaries:
- AppShell: app lifecycle, dependency composition and navigation.
- DesignSystem: colors, typography, spacing, cards, buttons and theme.
- CalendarDomain: event models, date ranges, ISO week calculations and calendar rules.
- EventKitCalendar: EventKit calendar access, queries and writes.
- EventKitReminders: reminder access and operations.
- Agenda: continuous multi-day agenda presentation.
- CalendarViews: day/week/month/year.
- Tasks: TIMELINE-owned tasks and planning metadata.
- Settings: appearance, calendar visibility and defaults.
- Widgets: read-only snapshots and timeline providers.

Keep EventKit calls out of SwiftUI views. Use repositories/services and observable view models or equivalent state containers. All writes should be explicit, validated and testable.

## 8. Data ownership

Apple-owned data:
- Calendar events and calendars.
- Apple Reminders lists and reminder records.

TIMELINE-owned data:
- Appearance preference.
- Selected/hidden calendars.
- Default calendar and reminder-list selections.
- Notification opt-in settings and calendar-notification lead time.
- User-exportable, versioned JSON backup of TIMELINE-owned preferences only; restore must be explicitly confirmed and must never overwrite Apple-owned EventKit records.
- Default calendar.
- Agenda display preferences.
- App-only tasks if implemented.
- Planning metadata not represented in EventKit.
- Stable associations to external records where necessary.

Do not duplicate all EventKit data into SwiftData as a second writable source of truth. A small read cache/index may be used for performance, but it must be rebuildable and invalidated by store changes.

## 9. Performance and stability requirements

- Agenda scrolling must remain smooth with large event counts.
- Fetch only the date range needed for the visible agenda plus a controlled prefetch window.
- Avoid repeated EventKit queries during every SwiftUI body recomputation.
- Use stable identifiers and diffable updates.
- Avoid expensive date formatting and layout work in scrolling cells.
- Lazy-render long agenda ranges.
- No network calls on the main thread.
- Handle empty, denied and error states without crashes.
- Test with multiple calendars, thousands of events, recurring events and overlapping events.

## 10. Accessibility and localization

- Swedish-first interface with localization-ready strings.
- Correct Swedish date formatting and weekday names.
- ISO 8601 week numbering independent of device locale preferences where the user expects Swedish week numbering.
- Dynamic Type, VoiceOver labels, sufficient contrast and reduced-motion support.
- Respect system time zone and daylight-saving transitions.

## 11. Test plan

### Unit tests
- ISO week number and year-for-week calculations, especially New Year boundaries.
- Date range generation and agenda grouping.
- Recurrence display and daylight-saving boundaries.
- Event/reminder mapping and identifier reconciliation.
- Natural-language parser ambiguity and confirmation behavior.

### Integration tests
- Grant/revoke calendar permission.
- Grant/revoke reminders permission independently.
- Create/edit/delete in TIMELINE and verify in Apple Calendar.
- Edit/delete in Apple Calendar and verify in TIMELINE after EventKit refresh.
- Multiple iCloud/Google/Exchange calendars configured in iOS.
- Read-only calendars and restricted reminder lists.
- External changes while an event editor is open.
- Offline and delayed provider synchronization.

### UI tests
- Exact approved agenda layout on iPhone.
- Exact approved multi-day workspace on iPad.
- Light and Dark themes.
- Agenda continuity from today into upcoming days.
- Week numbers visible across all date/calendar views.
- Large text and accessibility.
- Navigation and add/edit flows.

## 12. Delivery phases

### Phase 0 – Repository and project foundation
- Inspect existing repository and preserve any existing work.
- Establish app target, deployment target and build configuration.
- Add project structure and coding conventions.
- Add the approved design reference to project documentation/assets if supplied as a repository asset.
- No redesign.

### Phase 1 – Design-faithful app shell
- Navigation and theme system.
- iPhone and iPad layouts.
- Agenda with deterministic preview data.
- ISO week-number utility.
- Match the reference before adding complex integrations.

### Phase 2 – EventKit calendar foundation
- Permissions and calendar discovery.
- Read events and render agenda.
- Calendar visibility and colors.
- Create/edit/delete events.
- Create daily, weekly, monthly and yearly recurring events through EventKit; newly created series remain open-ended.
- Editing or deleting a recurring event applies to the selected occurrence only (`.thisEvent`); series-wide editing/deletion is not exposed until a deliberate series-choice flow is implemented.
- External change refresh and regression tests.

### Phase 3 – Calendar views
- Day/week/month/year.
- ISO week labels throughout.
- Navigation and date selection.

### Phase 4 – Reminders and tasks
- Separate permissions.
- Read/write Apple Reminders.
- Task views and completion.
- TIMELINE-only metadata.

### Phase 5 – Smart planning and widgets
- Local natural-language quick add.
- Conflict/free-slot suggestions.
- Widgets and local notifications.

### Phase 6 – Hardening
- Performance profiling.
- Synchronization regression.
- Accessibility and localization.
- iPhone/iPad device QA.
- Release readiness checklist.

## 13. Definition of done for the first usable release

- The app matches the approved visual reference on iPhone and iPad.
- Agenda is the default view and continuously shows today plus upcoming days.
- Light and Dark modes both match the same design system.
- ISO week numbers appear consistently across agenda, day, week, month, year and date selectors.
- Calendar events can be read and written through EventKit.
- External calendar changes are reflected after EventKit updates.
- Reminders permission and integration work independently.
- No silent overwrites or duplicate event creation in tested flows.
- Scrolling and navigation remain responsive with large calendars.
- All critical permission, sync and editing flows pass regression tests.

## 14. Non-negotiable project rules

1. The supplied TIMELINE design image is the visual source of truth.
2. Do not invent a new design or change the approved layout.
3. Do not remove agreed features to make implementation easier without explicit approval.
4. Prioritize data safety, synchronization correctness and performance over adding features.
5. Never claim synchronization is instant or guaranteed when iOS/account providers control timing.
6. Do not introduce paid services or mandatory cloud dependencies for the initial smart features.
7. Test changes against existing functionality before considering a phase complete.
8. Keep implementation changes scoped, reviewable and documented.
