# TIMELINE – First test release QA handover

Last reviewed: 2026-12-15  
Default branch: `main`  
Latest automated baseline: `64f3f7e51e749ed04149a2e36c3f85cab0432c48`

## Confirmed automated verification

GitHub Actions workflow: `.github/workflows/ios-tests.yml`  
Latest inspected run: [49499702226](https://github.com/72cbbw422f-alt/time/actions/runs/49499702226)  
Commit tested: `a65e84b09cfd5a1b0e947b90c701102f80809d3f`  
Result: **success**  
Job: Build and test iOS app  
Simulator test result: **95 tests, 0 failures** (Xcode 26.3 on macOS 15).

This run includes the consolidated calendar-selection, OCR/parser, OCR reading-order and continuation-completion changes. The OCR completion gate is compiled and included in this passing simulator run.

The workflow checks out the repository, selects Xcode, installs XcodeGen, generates the Xcode project and runs `xcodebuild test` against an available iPhone simulator with code signing disabled. It does not archive or export an iOS device app. The opaque placeholder app-icon generation step has been removed from the workflow, so CI no longer overwrites the bundled `AppIcon.png`. The actual icon appearance still requires installation and verification on a physical device.

Earlier runs remain historical baselines; this 95-test run supersedes the older 50-test result for the code commit it tested. The newer workflow-only commit `54bbc0f1a8d39124a1d79c26f6381d21b707a605` has a separate CI run ([49502549433](https://github.com/72cbbw422f-alt/time/actions/runs/49502549433)); at the time of this review it is still pending and has not started a job. Do not treat the latest branch head as verified until that run completes.

## Implemented functional areas

- Continuous agenda using EventKit calendar events and due Apple Reminders.
- Calendar event create/edit/delete with validation, error reporting and stale-change protection.
- All-day event handling, multi-day overlap rules and Stockholm daylight-saving boundary handling.
- Daily, weekly, monthly and yearly recurrence creation.
- Occurrence-aware recurring event identity; current edit/delete scope is the selected occurrence only.
- Day, week, month and year calendar views and ISO week numbering.
- Apple Reminders create/edit/complete/delete flows and task grouping.
- Calendar and reminder local notifications with separate opt-in settings.
- Calendar visibility and default destination preferences.
- System/Light/Dark appearance.
- Versioned JSON preference backup and restore.
- Search across a bounded calendar range and incomplete reminders.
- Central EventKit store-change observation and foreground refresh.
- Guards for stale asynchronous fetches and serialized notification mutations.
- Calendar-event notification date calculation extracted into a Foundation-only helper with unit-test coverage.

## Release blockers and required validation

### P0 – Physical-device and account validation

- [ ] Install and launch on a physical iPhone.
- [ ] Install and launch on a physical iPad; validate the wide layout and navigation.
- [ ] Compare both layouts against the approved reference image. Treat the reference as binding; do not redesign.
- [ ] Verify calendar authorization states, denial, revocation and re-grant.
- [ ] Verify reminders authorization independently from calendar authorization.
- [ ] Verify create/edit/delete against real iCloud, Google and Exchange calendars where available.
- [ ] Verify read-only calendars and restricted reminder lists never expose unsupported write actions.
- [ ] Verify external changes while an event/reminder editor is open are rejected safely without losing the user's draft.
- [ ] Verify recurring events and detached exceptions on real accounts. Confirm selected-occurrence wording and behavior.
- [ ] Reload recurring occurrences repeatedly and confirm the stable ID and occurrence lookup use the same nearest-second canonicalization.
- [ ] Verify notification permission, scheduling, delivery, cancellation and permission revocation on device.
- [ ] Verify preference backup export/import, malformed backup rejection and explicit restore confirmation.
- [ ] Exercise large calendars and reminder lists; check scrolling, navigation, refresh and memory/performance.

### P1 – Complete functional review

- [ ] Review every navigation destination and its empty, loading, denied and error states.
- [ ] Review agenda date selection, today action, day/week/month/year transitions and week-number consistency.
- [ ] Review event editor validation, all-day behavior, recurrence controls and save/delete confirmations.
- [ ] Review reminder/task grouping, due-date edge cases, completion and list selection.
- [ ] Review search result scope, filtering and navigation into existing records.
- [ ] Review settings persistence, defaults, appearance, notifications and backup.
- [ ] Confirm no feature has regressed between recent commits.

### P2 – Device build and distribution pipeline

- [ ] Decide the signing/distribution method available to the owner.
- [ ] Add a separate archive/export workflow only after signing credentials and the target distribution method are known.
- [ ] Ensure the workflow produces a device-installable artifact and exposes it as a downloadable Actions artifact or release.
- [ ] Verify bundle identifier, version/build number, entitlements and permission usage strings.
- [ ] Do not label a simulator build or unsigned archive as an installable IPA.

## Known limitations to retain in release notes

- Series-wide edit/delete choice is not implemented; recurring edits/deletions affect the selected occurrence only.
- Physical-device EventKit, account-provider and notification behavior is not yet verified.
- Calendar day/week/month/year and iPad layouts still require visual and interaction validation against the approved reference.
- When full EventKit access is unavailable, deterministic in-memory preview data remains visible; preview additions are not persistent.
- The current GitHub Actions workflow is simulator-test-only. It does not sign, archive or export an installable IPA.

## Working rules

1. Preserve existing functionality; do not remove agreed features to simplify implementation.
2. Keep changes scoped, reviewable and documented.
3. Run the full iOS Simulator test workflow after meaningful code changes.
4. Do not call the app release-ready based only on unit tests.
5. Do not promise an IPA until a signed, device-installable artifact has actually been produced and verified.
6. Keep the approved TIMELINE design reference as the visual source of truth.


### Local image-to-event capture – additional QA

- [ ] Select a clear Swedish event image and confirm Vision text is recognized locally.
- [ ] Select an English event image and confirm OCR text remains editable before parsing.
- [ ] Test rotated, low-resolution, text-free and unsupported images; confirm a recoverable error and no event is saved automatically.
- [ ] Test explicit Swedish numeric and ISO dates, invalid dates, dates without year, relative dates and weekday names.
- [ ] Test a nonexistent local time during the Europe/Stockholm spring DST transition (for example 29/03/2026 02:30) and confirm it is rejected rather than shifted.
- [ ] Test entries with start/end time ranges; until range parsing is implemented, confirm ambiguous two-time OCR entries are rejected for manual correction rather than partially interpreted.
- [ ] Confirm the recognized text never creates or modifies an EventKit event until the user reviews and taps the save action.
- [ ] Confirm selected calendar, location, notes, recurrence and notification behavior remain on the existing event-save path.
- [ ] While a place suggestion is resolving, edit the place field; confirm the older lookup cannot overwrite the newer text or attach stale coordinates.
- [ ] Save an event with both a location and separate notes; reopen it and confirm each value remains in its own field and the map coordinates still open the correct place.
- [ ] Test a multi-event image where each event is fully represented on its own line; verify review order, editing and that saving one advances to the next.
- [ ] Test complex layouts with wrapped titles, dates on separate lines and multiple columns; record extraction limitations.
- [ ] Verify two-column ordering with representative Swedish and English posters, including top full-width headings, mid-poster section headings and uneven column heights; confirm the geometry heuristic falls back safely when the split is ambiguous.
- [ ] Verify camera capture on a physical iPhone/iPad. Share-sheet intake remains unimplemented. Duplicate warnings are implemented as advisory checks within the selected writable calendar; verify timed events at the five-minute boundary, all-day events, editing an existing occurrence and the explicit save-anyway/cancel choices on device.


## Latest branch-head verification – 2026-12-15 20:38 CET

This addendum supersedes the earlier automated-baseline entries above for the current PR head.

- Pull request: [#25 – Add on-device photo OCR to event creation](https://github.com/72cbbw422f-alt/time/pull/25).
- Branch: `feature/local-image-event-capture`.
- Tested head commit: `a937ccbe854af6a7080dde6f43afa57f5e2f1f4f`.
- GitHub Actions run: [49602315195](https://github.com/72cbbw422f-alt/time/actions/runs/49602315195), workflow `iOS tests`.
- Result: **success**. Job `Build and test iOS app` completed successfully.
- Simulator test result from the job log: **127 tests, 0 failures**.
- This run includes the shared all-day event interval fallback in `AgendaView.itemsFor(_:)`, so agenda day filtering uses the same calendar-aware all-day end-date resolution as the other calendar-day overlap paths.

The run is simulator CI only. It does not validate Photos picker/Vision behavior on a physical device, real EventKit accounts, visual fidelity on iPhone/iPad, signing, or an installable IPA. PR #25 remains open and in draft; it has not been merged.

## Remaining image-capture work

- [x] Add camera capture entry point using the system camera picker.
- [ ] Add share-sheet entry point.
- [ ] Deterministic extraction of location and notes, with ambiguous text left for manual review.
- [x] Add an advisory duplicate warning scoped to the selected writable calendar; matching is conservative and never blocks an explicit save.
- [ ] Verify duplicate-warning behavior against real EventKit calendars on a physical iPhone/iPad.
- [ ] Physical iPhone/iPad validation of Photos picker, Vision, event review and EventKit save.
- [ ] Representative poster corpus validation for multi-column and wrapped-title reading order.


## Latest verified code head – 2026-12-15 21:08 CET

This addendum supersedes the earlier branch-head verification above for the latest code commit.

- Pull request: [#25 – Add on-device photo OCR to event creation](https://github.com/72cbbw422f-alt/time/pull/25).
- Branch: `feature/local-image-event-capture`.
- Tested code commit: `75bc3b75f8440032f21b1ea6525ca0fb1594b296`.
- GitHub Actions run: [49630389786](https://github.com/72cbbw422f-alt/time/actions/runs/49630389786), workflow `iOS tests`, run #289.
- Result: **success**. Job `Build and test iOS app` completed successfully.
- Simulator test result from the job log: **129 tests, 0 failures**; `** TEST SUCCEEDED **`.
- The two additional `CalendarDayIntervalTests` verify that an all-day event with no explicit end overlaps the full local autumn DST day and does not overlap the following day. The calendar-day interval is 25 elapsed hours on that Stockholm transition date; this is a clock-offset effect, not a change to the civil-day definition.

Run #288 ([49629750683](https://github.com/72cbbw422f-alt/time/actions/runs/49629750683)) was cancelled while queued and is not a test result. Run #289 is the successful verification for the latest code commit.

This remains simulator CI only. It does not validate Photos picker/Vision behavior on a physical device, real EventKit accounts, visual fidelity on iPhone/iPad, signing, or an installable IPA. PR #25 remains open, draft and unmerged.


## OCR regression and camera follow-up – 2026-12-15 22:25 CET

- Camera capture is now present in the event image flow through `CameraCaptureView`; the system camera picker is only offered when the device reports a camera source. `NSCameraUsageDescription` is configured in `project.yml`.
- `AgendaView.swift` explicitly imports UIKit for `UIImagePickerController.isSourceTypeAvailable`.
- CI run [49652972420](https://github.com/72cbbw422f-alt/time/actions/runs/49652972420), retry job [152954934066](https://github.com/72cbbw422f-alt/time/actions/runs/49652972420), executed 136 tests and failed one test: `OCRSupplementaryDetailsTests.testEmptyLabelValuesAreIgnored`. Root cause: the regex used `\\s` around line boundaries; in multiline mode this can consume newline characters and capture the next OCR label as the previous label's value.
- Corrected the parser to use horizontal whitespace only around each label and added a regression test ensuring an empty label cannot consume the next OCR line. This correction is committed after the failed run and has not yet been re-run by CI.
- Next validation: fresh CI for the current branch head, then physical camera/Photos/Vision/EventKit tests. Share-sheet intake and duplicate warnings remain open. No IPA; PR #25 remains draft and unmerged.


## OCR whitespace follow-up – 2026-12-15

- A follow-up review tightened the regex character class to match actual horizontal tabs as well as spaces (rather than treating the escaped sequence as literal characters).
- Added a test for tab-indented labels and tab-separated label/value formatting.
- These newest parser and test commits are newer than run #300. GitHub Actions must execute against the new head before this fix is considered verified.


## Current branch-head verification – 2026-12-15 22:54 UTC

This entry supersedes the pending-CI statements in the OCR regression and whitespace follow-up entries above.

- Tested commit: `7bedaae203e95fdc15775f1094ffae3ee0d10c06` on `feature/local-image-event-capture`.
- GitHub Actions run [49663427166](https://github.com/72cbbw422f-alt/time/actions/runs/49663427166), run #304, workflow `iOS tests`.
- Result: **success**. The simulator build and test job completed successfully; Xcode reported `** TEST SUCCEEDED **`.
- Test result: **138 tests, 0 failures**. This includes the empty-label/newline regression and the horizontal-tab OCR label test.
- This verifies the current source on the configured iOS Simulator only. It does not validate camera permission behavior, physical camera hardware, Photos picker, Vision recognition quality on real images, EventKit accounts, iPhone/iPad visual behavior, signing or an installable IPA.
- PR #25 remains open, draft and unmerged. No IPA has been generated.

Next: perform physical-device validation, then complete share-sheet intake and duplicate-warning design before considering release packaging.


## Duplicate warning implementation – 2026-12-16

- Added title normalization that preserves Swedish letters, compares timed events within five minutes and compares all-day events by local calendar day.
- The EventKit lookup is restricted to the event's selected writable calendar. When editing, the existing occurrence is excluded from the duplicate result.
- A match presents “Liknande händelse finns redan” with “Spara ändå” and “Avbryt”. No event is automatically deleted or changed.
- Added five Foundation unit tests for title normalization, Swedish letter distinctions, time tolerance, all-day matching and mismatched event types.
- The new code has not yet been confirmed by a completed CI run. Physical-device/EventKit validation remains outstanding.


## Duplicate-event warning – 2026-12-16

- [x] Add conservative title normalization (Swedish locale, case and whitespace only; Swedish letters remain distinct).
- [x] Match timed events only within five minutes and all-day events only on the same local calendar day.
- [x] Limit lookup to the selected writable calendar and exclude the event occurrence being edited.
- [x] Keep detection advisory; the user explicitly chooses whether to save anyway or cancel.
- [x] Add regression coverage for exact five-minute boundary, just-outside boundary, empty titles, nil existing title, Swedish letters, all-day dates and mismatched event types.
- [ ] Verify duplicate lookup and confirmation behavior against real EventKit calendars on iPhone and iPad.


## Latest verified branch-head build – 2026-12-18

- Branch: `feature/local-image-event-capture`.
- Verified commit: `b1941383f782224c3db03fd15d28cc5030ea18cb`.
- iOS Simulator workflow: [50311701880](https://github.com/72cbbw422f-alt/time/actions/runs/50311701880) – **success**.
- Test result: **155 tests, 0 failures**.
- Unsigned archive/package workflow: [50311691128](https://github.com/72cbbw422f-alt/time/actions/runs/50311691128) – **success**.
- Artifact: `TIMELINE-FlareStore-unsigned` (GitHub Actions artifact ID `17234845409`, approximately 667 kB). The workflow checked the app bundle identifier, AppIcon metadata and compiled asset catalog before packaging.
- The artifact is an **unsigned** IPA package. It is not signed for installation and has not been installed or validated on a physical device.
- A build warning remains: the target does not declare support for all interface orientations. Review intended iPhone/iPad orientation behavior before changing any project setting.
- PR #25 remains open and draft. No physical-device, EventKit provider-account, notification-delivery, camera/Vision quality or visual-reference validation has been completed by this CI run.

### Next release gates

1. Install and launch on a physical iPhone and iPad using an appropriate signing/install method.
2. Verify Aurora appearance and layout against the approved reference in both light and dark modes.
3. Exercise real Apple Calendar and Reminders permissions, account sync, event/reminder CRUD, recurring occurrences and local notification delivery.
4. Verify Photos picker, camera capture, OCR and multi-event review with representative images.
5. Review the orientation warning against the intended device experience; do not change supported orientations without product validation.
6. Re-run the complete test workflow after any source changes. Do not describe the unsigned artifact as a ready-to-install IPA.


## Navigation, iPad and notification review – 2026-12-18

Reviewed the current source on `feature/local-image-event-capture` after the 2026-12-18 simulator verification.

### Confirmed in source
- The app targets both iPhone and iPad (`TARGETED_DEVICE_FAMILY: "1,2"`) and uses iOS 17.0 as its deployment target.
- The root experience is currently a five-tab `TabView` for Idag, Kalender, Uppgifter, Påminnelser and Mer.
- The Today/agenda view contains a width-adaptive iPad branch with `NavigationSplitView`; the calendar and other root tabs remain their own navigation stacks inside the root tab view.
- The calendar view supports day, ISO week, month and year modes. Month rows and year mini-months show ISO week numbers.
- The appearance preference supports system, light and dark. The app applies the selected preferred color scheme at the root.
- Calendar and reminder EventKit changes are observed through `.EKEventStoreChanged`; foreground activation also refreshes calendar data and reminder notifications.
- Reminder and event notifications use separate serialized operation queues and revision guards. Each category is capped at 30 scheduled requests.

### Product/QA findings – not yet physical-device verified
- The iPad experience is only partially adapted at the root level: the agenda has a split view, but the overall app still uses the same tab-based root navigation as iPhone. Verify the approved Aurora iPad reference across all main sections before calling the iPad remake complete.
- Notification settings, permission-denied recovery, changes to authorization in iOS Settings, and actual delivery need physical-device testing. Source inspection is not evidence of delivery.
- Theme persistence and legibility need visual checks in both forced light and forced dark modes, including forms, sheets, lists, tab bar and system pickers.
- The project currently declares iPhone and iPad device families but does not explicitly declare a supported-orientation matrix. Keep the existing orientation warning open until the intended product behavior is decided and verified; do not silence it by guessing.

No source behavior was changed as part of this review. These are QA gates, not claims that the flows have passed device testing. The 155-test result and unsigned artifact recorded above remain simulator/build evidence only. PR #25 remains draft and unmerged.


## Aurora color-system review – 2026-12-18

Reviewed `TimelineDesignSystem.swift`, `TimelineBrand.swift` and the main agenda, calendar, planning, reminders and tasks views.

### Confirmed in source
- The shared Aurora palette uses semantic system canvas/card colors plus violet, sky and mint accents. The aurora background and translucent section cards explicitly vary tint opacity and border/shadow strength for light and dark appearances.
- Main-screen title and card text predominantly use semantic `.primary` / `.secondary` styles rather than fixed foreground colors.
- The only fixed white foreground usages found in the reviewed agenda/calendar views are the selected day-number labels. Both are placed on the solid Aurora accent selection background; this is intentional, but the small-text contrast and visual weight should still be checked on-device.
- No fixed black foreground text or fixed white/black surface fills were found in the reviewed feature views.

### Remaining visual QA
- The source review cannot establish actual contrast over material, blur and gradient composition. Verify all key labels, calendar event dots, disabled dates, selected states, tab/navigation chrome and form controls on real iPhone and iPad screens in forced light and dark modes.
- The current design tokens `navy`, `surfaceDark`, `card` and `textSecondary` are declared centrally; confirm their actual usage remains intentional as the visual remake is completed. Do not remove or recolor tokens based only on declaration-level inspection.
- No color or layout source changes were made in this review. Aurora remains the approved direction; visual acceptance still requires comparison with the locked reference on devices.

This is a source-level audit, not a WCAG contrast certification or physical-device sign-off.


## iPad and calendar layout source audit – 2026-12-18

Reviewed the complete adaptive agenda branch and the day/week/month/year calendar layouts.

### Confirmed in source
- Agenda switches to its iPad branch at a measured width of 700 points and uses a `NavigationSplitView` with a sidebar for app sections and calendar visibility toggles.
- The iPad agenda detail uses an adaptive grid with a 190-point minimum card width, a centered maximum content width of 1440 points, a horizontal date strip and ISO week labels on each day card.
- Calendar week mode uses an adaptive grid (250-point minimum on regular size class); month mode shows ISO week numbers beside each week row; year mode uses a three-column month overview on regular size class. Day/week/month content has explicit maximum widths.
- Calendar navigation changes the shared selected date and supports day, ISO week, month and year period movement. Selecting a day in week/month mode changes to the day view; selecting an event from calendar routes to the Today tab and selects its date.

### iPad product QA questions
- The root app remains a five-tab `TabView`, while the Today tab's iPad branch adds a second section-navigation sidebar. Its interaction with the visible tab bar and with switching to other tabs needs deliberate device review; source inspection alone cannot establish whether the duplicated navigation feels intentional or confusing.
- The calendar screen itself remains a separate `NavigationStack` within the root tab architecture; it does not share the agenda split-view sidebar. Verify the approved iPad reference across the calendar, tasks, reminders and settings tabs, not only the agenda.
- The adaptive calendar week grid may show several day cards side-by-side on a wide iPad. Verify the number of columns and card density against the locked Aurora iPad reference at common split-view widths and orientations.
- The month grid uses compact fixed typography and fixed day-cell heights (136 points for regular size class). Verify long event titles, accessibility text sizes and high event counts do not make the grid feel cramped or truncate essential information.

No layout code was changed: the review identified product-validation questions, not a confirmed defect. The app's orientation support warning remains open. Physical iPad validation is still required before marking the remake complete.



## EventKit synchronization and reminder-fetch review – 2026-12-18

Reviewed `CalendarAccessService`, `ReminderAccessService`, `TimelineAppState`, `RemindersView` and `TasksView`.

### Confirmed in source
- Calendar and reminder authorization states are refreshed before reads and when the app returns to the foreground.
- Calendar reads return an empty array when full read access is unavailable; the app separately checks authorization before presenting the calendar.
- Reminder and task screens distinguish unavailable authorization, active loading and an empty result. Both use a refresh revision so an older asynchronous fetch cannot overwrite a newer refresh.
- Reminder fetch clears an earlier CRUD error before starting a new read.
- Reminder create/update preserves date-only reminders by storing only year/month/day components when no time is selected. Timed reminders store hour and minute as well.
- Reminder updates compare a snapshot of title, notes, priority, completion state, list, due date and time-presence before writing. Calendar event updates similarly compare the live EventKit occurrence before writing.
- Calendar occurrence lookup is constrained to the original calendar when an identifier is available and matches both event identifier and occurrence date.

### Remaining synchronization risks / device gates
- `EKEventStore.fetchReminders(matching:)` supplies an optional reminder array but this implementation has no explicit error channel. The callback currently converts a nil array to an empty list. Source inspection cannot establish whether a nil callback represents a valid empty result or a provider/account failure in every supported iOS configuration. Verify with empty lists, offline accounts, account errors and permission changes on real devices before changing this behavior.
- Calendar event fetching uses the synchronous `events(matching:)` API and likewise has no separate fetch-error result. A returned empty array must not be interpreted as proof that remote calendar synchronization is healthy.
- Reminder due-date components are created and reconstructed using `Calendar.current`. Validate date-only and timed reminders across time-zone changes, daylight-saving transitions, device locale/calendar settings and remote account sync.
- The EventKit change observer triggers calendar and reminder-notification refreshes, while foreground activation refreshes calendar data and reminder notifications. Confirm actual provider updates and authorization changes after returning from iOS Settings on device.
- Reminder/task UI currently relies on the service's `lastError` after fetch. The callback's nil-to-empty conversion means provider-fetch failure cannot currently be surfaced as a distinct state.

No source behavior was changed in this review: the EventKit callback semantics and real account behavior require device/provider validation rather than a speculative fix. Keep PR #25 draft and do not treat simulator success or the unsigned artifact as physical-device sign-off.



## Recurring events and daylight-saving source audit – 2026-12-18

Reviewed `AgendaEventTimeRange`, `AgendaItem`, `EventOccurrenceIdentity`, `CalendarAccessService`, the event editor and their unit tests.

### Confirmed in source and tests
- Recurring occurrences are keyed by EventKit event identifier plus occurrence date, canonicalized to the nearest second. Tests cover distinct occurrences, subsecond precision, mismatched occurrences and detached occurrences.
- Editing and deleting an existing recurring occurrence use EventKit's `.thisEvent` span. The editor communicates that changes apply to the selected occurrence; the recurrence controls are only offered for a new event.
- All-day event end dates use calendar-day arithmetic rather than adding a fixed 86,400 seconds.
- Event time-range construction handles overnight events and rejects equal start/end clock times as ambiguous.
- Stockholm DST tests cover 23-hour spring-forward all-day intervals, 25-hour autumn intervals, a nonexistent 02:30 time shifted to 03:30, and the first occurrence of a repeated autumn 02:30 time.

### Remaining validation
- The source/test audit is not proof of EventKit provider behavior. Test recurring series, detached/moved occurrences, edits and deletes against real iCloud, Google and Exchange calendars on physical iPhone and iPad devices.
- Verify recurrence expansion and occurrence identity when a provider changes an event identifier after sync, when a series is edited externally, and when an occurrence is moved across a DST boundary.
- Current recurrence creation supports daily, weekly, monthly and yearly frequency with an interval and no recurrence end rule. This is a deliberately limited feature surface; do not imply support for arbitrary weekday patterns or bounded recurrence series.
- DST unit tests use the `Europe/Stockholm` time zone and fixed 2026 transition dates. Re-run them on the supported iOS runtime and verify UI behavior on device after system time-zone changes.
- No source code was changed in this audit. No physical-device/EventKit provider sign-off is claimed.



## OCR multi-event import source audit – 2026-12-18

Reviewed `ImageTextRecognizer`, `OCRReadingOrder`, `OCRSupplementaryDetails`, `NaturalLanguageEventParser`, and the event-editor draft queue.

### Confirmed behavior
- Vision OCR runs locally on the device, requests Swedish and English recognition, uses accurate recognition and applies the UIImage orientation.
- OCR observations are ordered using normalized bounding boxes. A two-column layout is inferred only when there are at least two observations per column and a clear horizontal gap; ambiguous full-width section headings fall back to row ordering.
- The parser requires one unambiguous time token per event. Numeric dates require an explicit year; unsupported time ranges and nonexistent local clock times are rejected rather than silently guessed.
- Multiple parsed events are queued for sequential review. Each event is saved separately; a failed save does not advance the queue. Shared location/notes are deliberately not copied to multiple event drafts.
- The editor clears event-specific details when advancing to the next OCR draft. Duplicate warnings still require an explicit user choice before saving.
- OCR requests use request identifiers to prevent an older result from replacing a newer selection. The Vision continuation gate prevents a checked continuation from being resumed twice if request completion and thrown errors race.

### Risks and physical QA still required
- OCR reading order is heuristic. Test real posters with three or more columns, rotated text, decorative typography, overlapping text, full-width section headings between columns, and images with large whitespace.
- Parser support for time ranges is intentionally absent. Inputs such as 10:00–12:00 are rejected; verify the UI explains that the user must enter the end time manually.
- Month-name dates without a year resolve to the next calendar occurrence. Confirm this behavior is visible and editable before saving, especially near year boundaries.
- The OCR queue has no explicit per-draft progress/remaining-count indicator in the reviewed queue state. Validate that users understand they are reviewing multiple separate events and can cancel safely.
- Confirm whether the queue should preserve shared venue details when the source image contains several events at the same venue. Current behavior intentionally leaves those details blank for multi-event OCR to avoid attaching a potentially incorrect location.
- Test large/high-resolution and HEIC images, low-light camera captures, orientation metadata, language mixing, memory pressure, and dismissing the editor during recognition on physical iPhone/iPad.
- No source code was changed in this audit. No physical-device OCR accuracy or usability sign-off is claimed.


## Latest unsigned archive verification – 2026-12-18

- GitHub Actions run [50365000240](https://github.com/72cbbw422f-alt/time/actions/runs/50365000240) completed successfully for branch head `b6a1dedbc66b93e80ab4085e794a53c1ceb94340`.
- Xcode 26.3 archive succeeded. The workflow verified the app bundle exists, bundle identifier `se.timeline.app`, AppIcon metadata and a non-empty compiled `Assets.car`, then packaged and uploaded `TIMELINE-FlareStore-unsigned`.
- Artifact ID: `17258607287`; size 667,663 bytes; SHA-256 `6952cdba041154bc5fb6c74ae48f11f0f25fbbb8356a5ffd41619b9a990f2d47`; expires 2026-12-25 19:14 UTC.
- This is an unsigned archive/package only. It is not signed, installed or physically validated. No simulator test run was triggered for this documentation-only head; the last confirmed simulator result remains 155 tests with 0 failures on an earlier code commit.
- Xcode emitted the warning: “All interface orientations must be supported unless the app requires full screen.” Review the app's supported orientations and actual iPhone/iPad rotation behavior before release. Do not suppress the warning without confirming the intended product behavior.
- iPad source review confirms the root five-tab navigation remains in place and the Today tab adds its own split-view sidebar at widths of 700 points and above. Calendar week mode uses an adaptive grid and can show multiple day cards side-by-side on wide layouts. This remains a physical UX validation gate, not a confirmed source defect.
- PR #25 remains draft and unmerged. Do not distribute this artifact as an approved test build until the outstanding device and visual QA gates are explicitly cleared.


## iPad navigation and calendar-density follow-up – 2026-12-18

- Re-read the current branch source for `AgendaView` and `CalendarOverviewView`. The Today tab switches to its iPad `NavigationSplitView` at a 700-point geometry-width threshold. Its sidebar contains the same five destinations as the root tab bar plus calendar visibility filters. Selecting a destination updates the shared selected tab; verify on device that the transition between the nested sidebar and root tab navigation is predictable at split-view widths and during multitasking/window resizing.
- The calendar week view uses an adaptive minimum card width (250 points in regular size class); month view displays ISO week numbers beside each week; year view shows three month cards per row in regular size class and two in compact size class.
- The year-view mini-month labels are explicitly fixed at 7 pt for week numbers, 8 pt for weekday initials and 9 pt for day numbers. This is a source-confirmed legibility/accessibility risk, especially when three mini-months share an iPad row and with larger text settings. No visual defect is claimed without device inspection. Include year overview at default and largest accessibility text sizes in the next iPhone/iPad visual pass; consider a more legible responsive mini-month treatment if the labels cannot be read comfortably.
- The project configuration generates its Info.plist and does not currently declare an explicit supported-interface-orientations setting. This is consistent with the archive warning but does not, by itself, establish the runtime's actual rotation behavior. Verify portrait and landscape on iPhone and all supported iPad orientations before deciding whether to add explicit orientation keys.
- No application source code was changed in this follow-up. These are targeted physical-device and accessibility QA gates, not confirmed functional regressions.


## Latest branch-head simulator and archive verification – 2026-12-18

- Pull-request head `f3d63cad46bb0688715dc7d8015ca108a83030f1` passed iOS Simulator workflow run [50377855309](https://github.com/72cbbw422f-alt/time/actions/runs/50377855309). The Xcode test log confirms **155 tests, 0 failures** and `** TEST SUCCEEDED **` for this exact head.
- The same head passed unsigned archive workflow run [50378395727](https://github.com/72cbbw422f-alt/time/actions/runs/50378395727). Artifact `TIMELINE-FlareStore-unsigned`, ID `17263557440`, size 667,635 bytes, SHA-256 `8bcfd9ba2c953aa6eef5796922bba6531d2469338d967ba2b93bd1675ef350a3`; expires 2026-12-25 20:08:36 UTC.
- This confirms simulator tests and archive/package creation for the documentation head. The IPA remains unsigned and has not been installed or physically validated. Do not treat archive success as release or device QA approval.
- Additional calendar accessibility review confirms month cells intentionally show at most two event titles in compact size class and three in regular size class, with remaining events summarized as a count. Event titles truncate to one line. The year mini-month's 7/8/9 pt labels remain the more significant legibility risk and need device testing with larger text settings.
- Reminder fetch still converts a nil EventKit callback result to an empty collection and does not expose a distinct provider-fetch failure state. This is a known source-level limitation; do not interpret an empty list as proof that remote reminder synchronization succeeded. Physical testing with offline and failing accounts remains required.
- PR #25 remains draft and unmerged. Outstanding physical iPhone/iPad validation, accessibility and provider-sync checks remain release gates.


## Year overview mini-calendar typography follow-up – 2026-12-18

- Updated the year-view mini-calendar's fixed 7/8/9 pt labels to Dynamic Type-aware SwiftUI text styles (caption2) for week numbers, weekday initials and day numbers.
- Increased the ISO week-number column from 11 to 18 points so two-digit week numbers have more room; day numbers retain monospaced digits for alignment.
- This is a focused legibility improvement and does not change the Aurora palette, three-column regular-width year grid, month navigation or ISO week-number coverage.
- Source change committed as 84c468df7ecddeec695d5f670aea6af6f980fc67. Automated simulator tests and unsigned archive must be rerun against this source head. Larger accessibility text sizes and visual density still require physical iPhone/iPad validation.


## Year overview cross-month event count correction – 2026-12-18

- Corrected the year overview's per-month event count. It previously counted only events whose start date fell inside that month, while the month view summary counts events that intersect the month.
- The year overview now uses calendar-month interval overlap and the shared resolved event-end fallback, so a multi-day event beginning in one month is also counted in each later month it spans.
- This is a source-level consistency fix. The automated test and archive workflows must validate the current branch head; physical calendar-provider validation remains outstanding.



## Latest branch-head verification – 2026-12-18 (21:08 UTC)

- Exact PR head: `74cc5e0c55123d195aeb39a6f5eb21404f5b6022`.
- iOS Simulator workflow [50388737611](https://github.com/72cbbw422f-alt/time/actions/runs/50388737611) completed successfully. The Xcode test job and all reported workflow steps have a successful conclusion. The connector's step summary does not expose the Xcode test count or detailed test log, so no test-count claim is made here.
- Unsigned archive workflow [50388725558](https://github.com/72cbbw422f-alt/time/actions/runs/50388725558) completed successfully, including archive, IPA packaging and artifact upload.
- Artifact `TIMELINE-FlareStore-unsigned`, ID `17268250195`, size 667,896 bytes, SHA-256 `dc01876ea5cbca166a2b4fd61aaccc57101b4788912f6933f19923b67fe183f8`; expires 2026-12-25 21:10:57 UTC.
- The package is unsigned and intended for the user's FlareStore signing flow. No physical-device installation, visual review, or provider-sync sign-off is implied by these CI results.
- Source review of the year overview confirms month counts use half-open month intervals and resolved event end dates. The year view fetches events over the selected calendar-year interval; cross-year provider behavior still requires validation against real EventKit calendars, especially an event beginning in December and continuing into January.
- Existing `CalendarDayIntervalTests` cover day overlap, midnight boundaries, missing-end fallbacks and 23-/25-hour DST days. They do not directly unit-test the year overview's month-count helper. Consider extracting that month-overlap count into a small domain-level helper before adding direct tests; avoid broad view architecture changes solely for testability.
- PR #25 remains open, draft and unmerged. Physical iPhone/iPad validation, accessibility sizing, EventKit provider behavior and orientation checks remain outstanding.


## Month-overlap counter extraction and regression tests – 2026-12-18

- Extracted year-overview month intersection counting into the small domain helper `CalendarMonthEventCounter`, keeping the half-open month interval semantics and the shared `AgendaItem.resolvedEndDate(using:)` fallback.
- `CalendarOverviewView` now delegates its per-month count to this helper; the visible UI and Aurora layout are unchanged.
- Added six focused unit tests covering a multi-day event crossing December/January, exclusion at exact month boundaries, inclusion at the month start, all-day missing-end fallback, and an empty month.
- This provides direct regression coverage for the year-boundary/month-boundary logic. It does not establish EventKit's provider fetch behavior for an event whose original start is outside the selected year query; that still needs a real-calendar device test.
- Source and tests have been committed on `feature/local-image-event-capture`. CI must be rerun against the resulting branch head before treating this change as verified. No IPA is being proposed for installation until that run succeeds.


## Month counter DST regression coverage – 2026-12-18

- Extended `CalendarMonthEventCounterTests` with Stockholm time-zone cases for all-day events on the final day of March and October 2026.
- These cases verify that the all-day end fallback uses calendar-day arithmetic across the 23-hour spring and 25-hour autumn DST transitions and does not incorrectly count the event in the following month.
- The focused month-counter suite now contains eight tests. This is source-level test coverage only; the latest test workflow has not yet been observed for the current branch head.
- Workflow configuration review: `ios-tests.yml` runs on pull requests targeting `main`, pushes to `main`, or manual dispatch. `unsigned-ipa.yml` also runs on pushes to `feature/local-image-event-capture`. Both expose `workflow_dispatch`, but no dispatch action is available through the current GitHub connector. Do not claim CI success until a run for the exact current head is returned.


## Latest branch-head verification – 2026-12-19 10:54 UTC

- Exact PR head: `86e08a0523e405cf9ffd79f9ece0e48c8be665dd`.
- iOS Simulator workflow [50478287430](https://github.com/72cbbw422f-alt/time/actions/runs/50478287430) completed successfully. The Xcode test log confirms **164 tests, 0 failures** and `** TEST SUCCEEDED **`.
- Unsigned archive workflow [50478282814](https://github.com/72cbbw422f-alt/time/actions/runs/50478282814) completed successfully. Archive, IPA packaging and artifact upload all passed.
- Artifact: `TIMELINE-FlareStore-unsigned`, ID `17305404560`, size 669,588 bytes. It is an unsigned archive package for the owner's FlareStore signing flow; it has not been installed or physically validated.
- The archive log still reports: “All interface orientations must be supported unless the app requires full screen.” `project.yml` generates Info.plist and does not declare explicit supported-interface-orientations keys. Do not silence the warning by guessing orientation support. Verify portrait and landscape on iPhone and supported iPad orientations first, then set the intended keys if needed and rerun both workflows.
- OCR source review confirms image selection through PhotosPicker and camera capture through UIImagePickerController when a camera is available. Vision recognition runs locally and the resulting text remains in the editable quick-entry field; parsing and saving are separate user actions. Physical camera, PhotosPicker, orientation metadata, large/HEIC image and accessibility behavior remain unverified.
- PR #25 remains open, draft and unmerged. Physical iPhone/iPad layout, real EventKit provider synchronization, recurring detached occurrences, notifications, and accessibility QA remain release gates.


## iPad and accessibility source audit – 2026-12-19

- Re-inspected the current `CalendarOverviewView` and `AgendaView` at branch head `14a3db6fe713791a4dd542c0607062fd455b4d48`.
- The calendar overview uses an adaptive week grid (250 pt minimum cards at regular size class) and constrains day/month content to readable maximum widths. Month view retains a dedicated ISO week-number column. Year overview uses Dynamic Type-aware caption styles for mini-month labels and an 18 pt week-number column, as recorded in the earlier typography follow-up.
- Remaining fixed-size typography exists in compact calendar labels and some agenda metadata (including 9–10 pt labels). The small month weekday/metadata labels are a candidate for a focused accessibility pass, but changing them without a rendered device comparison could disturb the approved Aurora density. Verify with the largest accessibility text sizes and VoiceOver before changing.
- The Today tab switches to a separate iPad `NavigationSplitView` at 700 pt geometry width while the app root retains its five-tab `TabView`. This is a deliberate dual navigation structure; test width transitions, Split View/Stage Manager resizing, selection synchronization and return navigation on a physical iPad.
- Orientation warning decision: do **not** add `UIRequiresFullScreen` merely to silence Xcode, because it would disable important iPad multitasking behavior and conflict with adaptive layouts. Do not invent Info.plist orientation arrays either. First establish the intended iPhone/iPad rotation matrix on devices, then declare supported orientations explicitly if needed. The warning remains open and documented.
- No application source changes were made in this audit. No physical accessibility, VoiceOver, orientation or iPad navigation sign-off is claimed.
- The exact-head workflows for `14a3db6fe713791a4dd542c0607062fd455b4d48` were still running at the time of this review: simulator tests run [50482186289](https://github.com/72cbbw422f-alt/time/actions/runs/50482186289) and unsigned archive run [50482183373](https://github.com/72cbbw422f-alt/time/actions/runs/50482183373). Do not treat this head as newly verified until both complete.


## Verification follow-up – 2026-12-19 11:35 UTC

- The simulator run for parent code/documentation head `14a3db6fe713791a4dd542c0607062fd455b4d48` completed successfully: **164 tests, 0 failures**; Xcode reported `TEST SUCCEEDED`. Run [50482186289](https://github.com/72cbbw422f-alt/time/actions/runs/50482186289).
- The unsigned archive for the same parent head completed successfully, including packaging and artifact upload. Artifact `TIMELINE-FlareStore-unsigned`, ID `17306379980`, size 669,616 bytes. Run [50482183373](https://github.com/72cbbw422f-alt/time/actions/runs/50482183373). This is an unsigned package, not a signed or device-validated installation.
- Current PR head is `760921695d9d68bc901b60387de2869f6d8c8c0d`, a documentation-only QA update on top of that tested head. Its exact-head simulator run [50482309953](https://github.com/72cbbw422f-alt/time/actions/runs/50482309953) and unsigned archive run [50482306554](https://github.com/72cbbw422f-alt/time/actions/runs/50482306554) were still in progress at review time. Do not mark the latest head green until both are complete.
- Additional source audit: calendar overview refresh is debounced by 150 ms and cancels superseded refresh tasks. Day/week/month fetch ranges use calendar interval arithmetic; month mode explicitly fetches the complete ISO-week grid, including adjacent-month dates. Year mode fetches the calendar-year interval. EventKit provider behavior for cross-year multi-day events still requires real-account device validation.
- Reminder fetch still treats a nil EventKit callback as an empty result because the callback does not expose a distinct error value. A zero-result fetch must not be presented as proof that remote synchronization succeeded; offline/provider-failure validation remains open.
- No application source changes were made in this follow-up. PR #25 remains draft and unmerged.



## Exact-head verification and notification-path audit – 2026-12-23

- Exact PR head reviewed: `1a69e6ed1edb0c4a715c99657987442154976e32`.
- iOS Simulator workflow [51160972045](https://github.com/72cbbw422f-alt/time/actions/runs/51160972045), attempt 3, completed successfully.
- iPhone simulator: **170 tests, 0 failures**; Xcode reported `TEST SUCCEEDED`.
- iPad simulator: **170 tests, 0 failures**; Xcode reported `TEST SUCCEEDED`.
- Unsigned FlareStore archive workflow [51160959680](https://github.com/72cbbw422f-alt/time/actions/runs/51160959680) completed successfully for the same exact head. Archive, IPA packaging and artifact upload all passed.
- Artifact `TIMELINE-FlareStore-unsigned`: ID `17589754400`, 701,894 bytes, SHA-256 `f93b52c34a90d027285158ded3e97e3dca20afcd6a49030d7e7fbb6301e4e9be`; expires 2026-12-29 20:36 UTC. It is unsigned and has not been installed or validated on a physical device.

### Calendar notification source audit

- The Settings screen's `upcomingCalendarEvents()` fetches from the current time through 60 days ahead and applies `visibleCalendarIdentifiers`.
- Enabling calendar notifications and changing their lead time both use this same 60-day query. The central `TimelineAppState.refreshEventNotifications()` path uses the same range and calendar visibility filter.
- This confirms that the settings path does not accidentally limit scheduling to the 15-day agenda display window.
- Calendar visibility changes trigger an agenda refresh and a notification refresh, so hidden calendars are excluded from both displayed events and newly scheduled event notifications.
- Event notification dates are resolved separately from EventKit fetching: timed events use the configured 5/15/30/60-minute lead time; all-day events use 09:00 local time. Past notification dates are not scheduled.
- The source audit found no justified code change in this path. Do not refactor EventKit fetching onto background executors without a deliberate concurrency design and device validation.

### Remaining release gates

- Physical iPhone and iPad install/launch and visual comparison against the locked Aurora reference.
- Real iCloud, Google and Exchange calendar validation, especially multi-day events crossing December/January and recurring/detached occurrences.
- Physical notification delivery, permission changes, camera/Photos OCR, VoiceOver/Dynamic Type, orientation and performance checks.
- The Xcode supported-interface-orientations warning remains unresolved pending device rotation validation.

**Status:** exact-head automated iPhone/iPad tests and unsigned archive packaging pass. Physical-device and provider validation remain outstanding. Keep PR #25 open, draft and unmerged.


## Follow-up audit – EventKit refresh and backup validation – 2026-12-25

Reviewed the current branch source for `TimelineAppState`, `RemindersView`, `ReminderAccessService`, `PreferencesBackup`, and `PreferencesBackupTests`.

### Confirmed from source and unit tests

- The app observes `.EKEventStoreChanged`, increments a revision, refreshes calendar events and refreshes reminder notifications.
- The Reminders screen refreshes on appearance, on EventKit store changes, via pull-to-refresh, and via its toolbar refresh action.
- Reminder reads clear a previous CRUD error before fetching. The UI displays a load error when `lastError` is set.
- Reminder and event notifications use separate serialized operation queues and revision guards to prevent stale queued work from overwriting newer scheduling requests.
- Preference backup validates schema version, appearance, supported event lead times, identifier length/count, duplicate identifiers and empty identifiers.
- Unit tests cover backup round-trip and malformed/unsupported preference payloads.

### Still unverified / release gates

- EventKit's asynchronous reminder callback supplies an optional result but no explicit error in this implementation. A nil result is currently represented as an empty list. The UI therefore cannot distinguish a genuinely empty result from an unavailable/failed provider response. This requires device/account testing and a deliberate error-state design; do not silently label a provider failure as “no reminders”.
- EventKit change notifications and a successful fetch do not prove that iCloud, Google or Exchange has completed remote synchronization. Validate delayed/offline/reconnected provider behavior on physical devices and real accounts.
- Backup tests validate decoding and data constraints, not end-to-end Files export/import or restore behavior on iPhone/iPad.
- No source change was justified by this audit. Preserve the existing implementation until a reproducible provider or UI defect is observed.

### CI note – current branch head

- Latest branch head at review: `56ddb84d5b41cddd5bda0e85fe713227e63125ca`.
- Unsigned archive workflow succeeded on that head, but this is not a signed, installable distribution.
- iOS simulator workflow run [51341715669](https://github.com/72cbbw422f-alt/time/actions/runs/51341715669) was cancelled on both attempts before test steps started. This is an infrastructure cancellation, not a reported test assertion failure, but it does not verify the latest head.
- The preceding app-code commit `1a69e6ed1edb0c4a715c99657987442154976e32` passed 170 iPhone and 170 iPad simulator test executions.
- PR #25 remains open and draft. Do not merge or distribute an IPA until current-head CI and physical-device/account QA are complete.



## Exact-head verification – 2026-12-25 (latest)

- PR #25 head: `4e24b3567716fc568d8c5973a198ae7653740e73` on `feature/local-image-event-capture`.
- iOS Simulator workflow [51783928015](https://github.com/72cbbw422f-alt/time/actions/runs/51783928015) completed successfully for this exact head.
- iPhone simulator: **170 tests, 0 failures**; Xcode reported `TEST SUCCEEDED`.
- iPad simulator: **170 tests, 0 failures**; Xcode reported `TEST SUCCEEDED`.
- Unsigned archive workflow [51783922992](https://github.com/72cbbw422f-alt/time/actions/runs/51783922992) also completed successfully for the same exact head. Archive, IPA packaging and artifact upload all passed.
- Artifact: `TIMELINE-FlareStore-unsigned`, ID `17847778886`, 701,881 bytes, SHA-256 `29b19cef153303c76d9ddceb6560d7e1be48491c0d7aa114add70e36faad0b9c`; expires 2027-01-01 12:20 UTC.
- The artifact is **unsigned**. Successful archive and packaging do not establish device installation, signing, TestFlight upload, runtime behavior or physical-device QA.
- This exact head supersedes the older CI note above that described run `51341715669` as cancelled before tests started. That earlier cancellation was later followed by a successful exact-head run.

### Signing and Apple distribution readiness

- The current `unsigned-ipa.yml` workflow deliberately archives with `CODE_SIGNING_ALLOWED=NO` and packages the app for FlareStore. It is not a TestFlight workflow.
- `project.yml` currently sets the bundle identifier to `se.timeline.app` and automatic signing style, but the repository workflow contains no Apple signing credentials, export options, App Store Connect API integration or TestFlight upload step.
- Do not add signing secrets or alter the distribution workflow until the owner confirms the active Apple Developer team/account and the intended signing method. Keep credentials out of the repository and logs.
- Apple/TestFlight migration is a separate release phase after physical-device and provider QA. PR #25 remains open, draft and unmerged.


## Exact-head verification – 2026-12-25 (dba50a3)

- PR #25 head at this verification: `dba50a343a798040acefbbc49e6d4559483b4c07` on `feature/local-image-event-capture`.
- iOS Simulator workflow [51788987995](https://github.com/72cbbw422f-alt/time/actions/runs/51788987995) completed successfully: **170 iPhone tests and 170 iPad tests, 0 failures on each**; Xcode reported `TEST SUCCEEDED`.
- Unsigned archive workflow [51788978704](https://github.com/72cbbw422f-alt/time/actions/runs/51788978704) completed successfully. Archive, IPA packaging and artifact upload passed.
- Artifact `TIMELINE-FlareStore-unsigned`, ID `17849777312`, 701,881 bytes, SHA-256 `29b19cef153303c76d9ddceb6560d7e1be48491c0d7aa114add70e36faad0b9c`; expires 2027-01-01 13:07 UTC. **Unsigned only**; not installed or validated on a physical device.
- These exact-head results supersede the earlier 4e24b35 verification section above. The later docs-only commit still requires its own exact-head workflow check before the branch can be called green at that newer SHA.

### Reminder-fetch source audit

- EventKit's `fetchReminders(matching:completion:)` supplies an optional reminder array but no separate error parameter. Apple's documentation does not define `nil` as a specific provider failure; its sample code also handles the array as optional. Keep the current mapping unchanged until behavior is reproduced on physical devices and real accounts.
- The current UI can therefore display an empty state for a nil callback. This is a known ambiguity, not proof that the remote account is empty or synchronized.
- Validate online/offline transitions, delayed provider sync and reconnect on iCloud, Google and Exchange accounts before designing a distinct provider-error state.

**Release status:** automated iPhone/iPad simulator tests and unsigned archive packaging pass at the exact head above. Physical-device, account-provider, notification, OCR, accessibility, backup and signing gates remain open. PR #25 stays open, draft and unmerged.
