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

Simulator CI verification (2026-12-29):
- OCR feature PR #25, branch `feature/local-image-event-capture`, head `afcabf2e73b4ec426b1461d25991be009ee7ebc7`: [run #550](https://github.com/72cbbw422f-alt/time/actions/runs/52499896907) completed successfully with 177 tests and 0 failures on each of the iPhone and iPad simulator test steps.
- Physical-device QA PR #30, branch `qa/physical-device-fixes`, tested code head `8bbfad2f0bfcd297037aae59017b021e5c456e3b`: [run #639](https://github.com/72cbbw422f-alt/time/actions/runs/52573953105) completed successfully with 201 tests and 0 failures on each of the iPhone and iPad simulator test steps.
- PR #30 targets PR #25's feature branch. The current QA branch is 75 commits ahead of, and 0 commits behind, that feature branch; its tested code therefore includes the feature branch as its ancestor. The two green runs are still tied to their respective recorded heads, not the current QA documentation-only head.
- Current QA head `754a8e0e77ebaea9c8cb3e07637ab324fa721989` changes documentation only. Its subsequent workflow run #642 was cancelled before the test job started, so the current exact head has not had a fresh completed CI run.
- Simulator CI does not establish physical-device behavior or visual fidelity.

Current release configuration and safeguards (2026-12-29):
- App bundle identifier: `se.timeline.app`; iOS deployment target: **17.0**; supported device families: **iPhone and iPad**.
- Marketing version/build are explicitly configured as **1.0 (1)**. This configuration has not yet been verified in a signed device archive.
- Unsigned IPA generation is manual-dispatch only. The workflow explicitly sets `CODE_SIGNING_ALLOWED=NO` and `CODE_SIGNING_REQUIRED=NO`; it is intended for unsigned FlareStore artifacts and cannot produce a TestFlight-ready build.
- No signed Archive/Export or App Store Connect/TestFlight upload workflow is currently configured in the repository audit.
- No IPA has been packaged for the current candidate and no TestFlight submission has been made.
- Historical inventory found 17 legacy unsigned IPA artifacts from earlier automatic pushes. The inspected Dec 27 artifact did not contain `CFBundleShortVersionString` or `CFBundleVersion`; these are legacy artifacts, not current release candidates.

Physical iPhone/iPad validation remains outstanding: EventKit provider synchronization and permission recovery, notification delivery and rollback, camera/Photos OCR quality, iPad rotation/layout fidelity, accessibility and performance. Secure Apple Distribution signing and App Store Connect upload configuration must also be established before a signed TestFlight candidate can be built. Do not mark the app TestFlight-ready until these gates pass.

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
