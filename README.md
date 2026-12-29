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

Latest completed full simulator baseline: commit `9a57abf446a7911f584d3b9e049a27c17067e13d` (2026-12-27).
- iPhone simulator: **184 tests, 0 failures**.
- iPad simulator: **184 tests, 0 failures**.
- These results are a verified baseline, not a physical-device test.

Current repository audit (2026-12-29):
- Main consolidation PR #25 head: `89529cae8922dccadd7a731934f78f8a187b8411`; current-head CI run #547 is pending.
- Physical-device QA PR #30 head: `11aefdf58ee6fb40e89c37a194ce78801ec08178`; current-head CI runs #548/#549 are pending.
- App version/build are explicitly configured as **1.0 (1)**. The configuration change has not yet been verified in a new device archive.
- Unsigned IPA generation is now manual-dispatch only. Ordinary pushes to `main`, the OCR feature branch or the QA branch do not create archives.
- No IPA was created during this audit and no TestFlight submission has been made.
- Earlier automatic pushes created 17 legacy unsigned IPA artifacts in GitHub Actions. The inspected Dec 27 artifact did not contain `CFBundleShortVersionString` or `CFBundleVersion`; these artifacts predate the manual-only safeguard.

Physical iPhone/iPad validation remains outstanding: EventKit provider synchronization and permission recovery, notification delivery and rollback, camera/Photos OCR quality, iPad rotation/layout fidelity, accessibility and performance. Do not mark the app TestFlight-ready until these gates pass.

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
