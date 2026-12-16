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

Latest confirmed GitHub Actions run for the current feature branch: [run 49674643460](https://github.com/72cbbw422f-alt/time/actions/runs/49674643460), testing commit `2e56e546dd3a6a2a03f983ca4cbd241ca455c0ab`.

- Xcode iOS Simulator build and unit-test job completed successfully.
- The run includes the event duplicate-matching regression tests.
- Coverage includes calendar and reminder date behavior, Stockholm daylight-saving transitions, OCR parsing and reading order, empty OCR labels and horizontal-tab whitespace, plus calendar destination safety.

This is automated simulator verification, not physical-device QA. Calendar and reminder permissions, account-provider behavior, notification delivery, iPhone/iPad layout fidelity and performance still require real-device validation.

**No installable IPA has been generated yet.** The current workflow runs simulator tests only; it does not archive, sign or export a device-installable app.

See [Implementation status and next tasks](docs/IMPLEMENTATION_STATUS.md) and [First test release QA handover](docs/QA_HANDOVER.md).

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
