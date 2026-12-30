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

Latest exact-head simulator CI verification (2026-12-30):

- Physical-device QA PR #30, branch `qa/physical-device-fixes`, exact head `c6fd1cdb836d0e904932269df6bbbdebfdd0ffd7`: [run #651](https://github.com/72cbbw422f-alt/time/actions/runs/52652002768) completed successfully.
- The exact-head run's iPhone simulator build/unit-test step completed successfully.
- The exact-head run's iPad simulator build/unit-test step completed successfully.
- Xcode selection, XcodeGen installation and project generation also completed successfully.
- The available run summary does not expose an exact test count for run #651; no count is inferred.
- PR #30 targets PR #25's feature branch. At the last branch comparison, the QA branch was 78 commits ahead of and 0 behind the feature branch; this comparison predates the latest documentation-only commits.
- Simulator CI does not establish physical-device behavior, real provider synchronization or visual fidelity.

Earlier exact-head simulator runs remain useful historical evidence:
- OCR feature PR #25, head `afcabf2e73b4ec426b1461d25991be009ee7ebc7`: [run #550](https://github.com/72cbbw422f-alt/time/actions/runs/52499896907) completed successfully with 177 tests and 0 failures on each of the iPhone and iPad simulator test steps.
- Physical-device QA PR #30, earlier code head `8bbfad2f0bfcd297037aae59017b021e5c456e3b`: [run #639](https://github.com/72cbbw422f-alt/time/actions/runs/52573953105) completed successfully with 201 tests and 0 failures on each of the iPhone and iPad simulator test steps.

## Release configuration and safeguards

- App bundle identifier: `se.timeline.app`; iOS deployment target: **17.0**; supported device families: **iPhone and iPad**.
- Marketing version/build are configured as **1.0 (1)**. This has not yet been verified in a signed device archive.
- The existing unsigned IPA workflow is manual-dispatch only and explicitly disables code signing. It is not part of the intended distribution path for this app.
- The intended physical-device beta route is **Codemagic → App Store Connect → TestFlight**. Codemagic signing and upload configuration have not yet been completed.
- Per the owner's current decision, App Store Connect app registration and API-key setup are deliberately deferred until the app has passed the remaining QA gates and is close to TestFlight readiness.
- No current candidate has been signed, packaged or uploaded to TestFlight.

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
