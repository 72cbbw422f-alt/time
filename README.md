# TIMELINE

**Kalender · Uppgifter · Påminnelser**

TIMELINE is a native iOS and iPadOS calendar and planning app, built with SwiftUI and XcodeGen.

## Product direction

- Default view: continuous **Agenda – Today & Upcoming**.
- Apple Calendar integration through EventKit.
- Apple Reminders integration through EventKit Reminders.
- Day, ISO week, month and year calendar views.
- ISO 8601 week numbers throughout date and calendar views.
- User-selectable System, Light and Dark appearance.
- iPhone and iPad support from the first release.
- Local-first planning features without a mandatory paid AI service.

## Design authority

The approved user-provided reference image **“TIMELINE – Dagens agenda och framåt”** is the binding visual specification. Do not redesign or invent a different visual direction. See [Product and engineering specification](docs/PRODUCT_SPEC.md).

## Current implementation

The repository has progressed beyond the initial UI shell. Current implemented areas include:

- Continuous agenda populated from authorized Apple Calendar events.
- Due Apple Reminders shown as distinct agenda items, with overdue handling.
- Event creation, editing and deletion with validation, surfaced errors and stale-change protection.
- Daily, weekly, monthly and yearly recurring event creation. Current edit/delete behavior is intentionally limited to the selected occurrence.
- Day, week, month and year calendar navigation, including ISO week labels.
- Apple Reminders list with create, edit, complete and delete operations when permitted.
- Tasks overview grouped by overdue, today, upcoming and undated reminders.
- Independent opt-in local notifications for reminders and calendar events.
- Calendar visibility, default calendar and default reminder-list preferences.
- System/Light/Dark appearance selection.
- Versioned JSON backup and restore for TIMELINE-owned preferences.
- Search across a bounded calendar date range and incomplete reminders.
- Local Apple Vision OCR from a selected Photos image or a camera capture, with editable text and an explicit review/save step.
- Advisory duplicate-event warning scoped to the selected writable calendar; the user can still explicitly save.
- Central EventKit change observation and foreground refresh handling.

Apple Calendar and Apple Reminders remain the source of truth for their respective records. TIMELINE must not silently overwrite external changes or create shadow copies that drift from EventKit.

## Verification status

Latest exact-head verification: commit `5a4e36c9a1169ec7a200abf5cf59ac12fc903f36`.

- iOS Simulator workflow [run 50483413085](https://github.com/72cbbw422f-alt/time/actions/runs/50483413085) completed successfully.
- **164 tests passed, 0 failures**; Xcode reported `TEST SUCCEEDED`.
- Unsigned iOS archive workflow [run 50483407511](https://github.com/72cbbw422f-alt/time/actions/runs/50483407511) completed successfully; Xcode reported `ARCHIVE SUCCEEDED`.
- The archive job verified bundle identifier `se.timeline.app`, the primary app icon and the compiled asset catalog before packaging.
- Artifact: `TIMELINE-FlareStore-unsigned`, ID `17308465291`, 669,641 bytes; SHA-256 `a1a2e16d927a738a8ad32e80d44093054eb1e2f7aa67709b4d3df098ca9054b8`.
- Event notification refresh now consistently fetches a 60-day horizon, matching the settings screen and preventing later events from disappearing during automatic refresh.

The artifact is unsigned and intended for user-side signing with FlareStore. CI does not establish successful installation, runtime behavior or physical-device validation.

Physical iPhone/iPad validation remains outstanding, including EventKit provider synchronization, notification delivery, camera/Photos OCR quality, accessibility, layout fidelity and performance. Keep PR #25 in draft until these release gates have been completed.
## Build locally

On a Mac with Xcode and XcodeGen installed:

```sh
brew install xcodegen
xcodegen generate
open Timeline.xcodeproj
```

Select the Timeline scheme and an iPhone or iPad simulator, then build and test in Xcode.

## Engineering principles

- SwiftUI, EventKit, EventKit Reminders, UserNotifications and SwiftData where appropriate.
- Apple EventKit data remains the source of truth for calendar events and reminders.
- No silent overwrites, stale writes or duplicate event creation.
- Validate read-only and restricted calendars/lists before offering write actions.
- Performance, stability and sync correctness before feature expansion.
- Preserve the approved design reference; no unsolicited redesign.
