# Implementation status

Last updated: 2026-12-19

Latest feature-branch verification before this documentation update: iOS Simulator workflow [run #50475947492](https://github.com/72cbbw422f-alt/time/actions/runs/50475947492) and unsigned IPA archive workflow [run #50475943258](https://github.com/72cbbw422f-alt/time/actions/runs/50475943258) completed successfully for commit `00ef7d85d7d52e79c6f02586e1f55f714a0b5d8e`. The simulator suite executed 164 tests with 0 failures. The archive produced unsigned artifact `TIMELINE-FlareStore-unsigned` (ID `17304734239`, 669,600 bytes; SHA-256 `fcae27abf2d34a5d5be585709eb84862bd61fdd921c5c12998e758bc16ca550a`). This is not a signed, installed or physically validated build. Reminder fetching uses EventKit's optional `[EKReminder]?` callback; Apple's documentation provides no separate fetch-error value, and Apple's sample treats an absent array as an empty result. TIMELINE therefore does not currently claim that a `nil` callback is a confirmed provider failure. Physical-device validation and provider synchronization checks remain outstanding.

## Phase 0 – Repository foundation

- [x] Product and engineering specification committed.
- [x] XcodeGen project manifest added.
- [x] SwiftUI app entry point and navigation shell added.
- [x] Design tokens established.
- [x] ISO 8601 week utility implemented.
- [x] ISO week boundary tests added.
- [x] Initial responsive iPhone/iPad agenda UI added.

## Phase 1 – Agenda and calendar access

- [x] Continuous agenda structure for today and the following days.
- [x] Date strip with week number on every visible date.
- [x] Week number shown in each day heading.
- [x] iPad sidebar and multi-day columns scaffolded.
- [x] Light/Dark adaptive system surfaces.
- [x] EventKit full-calendar authorization request.
- [x] Agenda requests calendar permission explicitly from an in-context connection prompt.
- [x] Authorized Apple Calendar events are fetched for the selected date range and displayed in the agenda.
- [x] Show due Apple Reminders in the continuous agenda as visually distinct task cards; overdue items are surfaced on the first visible day.
- [x] Complete reminders directly from the agenda through EventKit.
- [x] Read each Apple calendar's source color and apply it to event cards in agenda and calendar list views, with category fallback.
- [x] Use the same resolved source-calendar color for both the event-card accent stripe and its tinted background, with category fallback.
- [x] Use the source calendar color for month-view event indicators.
- [x] Calendar permission states have user-facing explanations.
- [x] All-day events are labeled as all-day.
- [x] Create and edit all-day events with an exclusive next-day end boundary, including 23/25-hour local DST days (tests executed successfully in GitHub Actions).
- [x] Events spanning midnight are included in each overlapping day section.
- [x] Use one shared, Foundation-only half-open calendar-day interval helper for agenda and calendar overlap checks, so an event ending exactly at midnight is not incorrectly repeated on the following day.
- Added explicit Europe/Stockholm DST boundary tests: the spring transition day is 23 hours and the autumn transition day is 25 hours. Tests have been executed successfully in GitHub Actions.
- [x] Add unit tests for midnight boundaries, events beginning at midnight, events spanning two days and zero-length events (tests executed successfully in GitHub Actions).
- [ ] Verify EventKit behavior on a real iPhone and iPad.
- [x] Create events in the default Apple Calendar with time validation and surfaced save errors.
- [x] Edit existing Apple Calendar events by selecting an agenda card.
- [x] Re-read and compare the original EventKit event before saving edits; reject stale edits if another app changed or deleted the event.
- [x] Keep the event editor open when a stale-change conflict or save failure is reported.
- [x] Delete Apple Calendar events through a destructive confirmation dialog with surfaced errors.
- [x] Create daily, weekly, monthly and yearly recurring events through EventKit.
- [x] Let users configure recurrence intervals from 1 to 30 days, weeks, months or years in the event editor; persist the selected interval in the EventKit recurrence rule.
- [x] Show recurring-series metadata on fetched events and explain that current edit/delete actions affect only the selected occurrence.
- [x] Use explicit “Redigera tillfälle” and “Ta bort detta tillfälle” wording for recurring occurrences.
- [x] Include recurrence frequency, interval, original occurrence date and detached-occurrence state in stale-edit conflict detection.
- [x] Resolve recurring occurrences using EventKit event identifier plus original occurrence date, rather than `event(withIdentifier:)` which returns the first occurrence.
- [ ] Add an explicit this-occurrence / entire-series choice before implementing series-wide edit or deletion.
- [x] Refresh the visible agenda when Apple Calendar reports external store changes.
- [ ] Replace preview data entirely once connection and empty/error states are validated.
- [x] Add dedicated calendar navigation for day, ISO week, month and year periods.
- [x] Add previous/next period navigation and a direct Today action.
- [x] Share the selected date between the calendar overview and the continuous agenda; selecting a calendar event opens the matching agenda date.
- [x] Add month date selection with event indicators, ISO week-number gutter and drill-down to day view.
- [x] Add a year-at-a-glance grid with compact month calendars and ISO week numbers.
- [ ] Validate calendar layouts, event range boundaries and responsiveness on iPhone and iPad.
- [x] Add per-calendar visibility controls in More settings.
- [x] Replace placeholder calendar names in the iPad sidebar with the user's actual EventKit calendars, source colors and live visibility toggles; make sidebar navigation entries actionable.
- [x] Keep the iPad agenda heading and ISO week label synchronized with the shared selected date instead of always displaying today's date.
- [x] Persist hidden calendar identifiers and apply filters to agenda and calendar views.
- [x] Choose and persist the default destination calendar for newly created events; use the system default only when no explicit destination is selected, and fail closed if an explicitly selected calendar is no longer available.
- [x] Add persistent System/Light/Dark appearance selection.
- [x] Keep the iPhone agenda inside the app-level appearance preference instead of resetting its preferred color scheme locally.

## Phase 2 – Apple Reminders

- [x] Add a reminder domain model with title, notes, due date, list and priority.
- [x] Request full Apple Reminders access explicitly from the Reminders tab.
- [x] Read incomplete reminders across the user's reminder lists.
- [x] Sort reminders by due date, with undated reminders after dated ones.
- [x] Complete a reminder in Apple Reminders with an explicit row action and EventKit save.
- [x] Create reminders in a user-selected Apple Reminders list, with system-default fallback.
- [x] Choose and persist the default destination reminder list for newly created reminders.
- [x] Edit reminder title, notes, due date and priority in place.
- [x] Delete reminders through a destructive confirmation flow.
- [x] Keep the editor open when an EventKit save fails.
- [x] Re-read and compare the original Apple Reminder before saving edits; reject stale edits if another app changed, completed, moved or deleted the reminder.
- [x] Remove completed reminders from the active list after a successful save.
- [x] Show list name, due date, notes and high-priority indication.
- [x] Add a dedicated Uppgifter overview grouped into overdue, today, upcoming and undated reminders; completion writes through to Apple Reminders.
- [x] Refresh reminders on pull-to-refresh, manual refresh and EventKit store changes.
- [x] Add opt-in UserNotifications scheduling for upcoming dated reminders, including authorization state and cancellation when disabled.
- [x] Add independent opt-in local notifications for Apple Calendar events, with configurable 5/15/30/60-minute lead time and separate cancellation.
- [x] Schedule all-day event notifications at 09:00 on the event date.
- [x] Refresh upcoming event notifications when calendar data is refreshed and when EventKit reports external changes.
- [x] Observe EventKit store changes centrally at app-state level so sync continues regardless of the currently visible tab.
- [x] Publish a lightweight EventKit change revision to visible views; the agenda refreshes its reminder rows without issuing a duplicate calendar fetch.
- [x] Use the central EventKit change revision in Tasks and Reminders views as well, removing their independent EventKit observers while still refreshing visible reminder data.
- [x] Publish a calendar-data revision from the central app-state refresh path; day/week/month/year views consume it instead of registering their own EventKit store observer, and calendar visibility changes flow through the same refresh.
- [x] Debounce calendar-overview EventKit queries across rapid date/mode changes and cancel pending refresh work when the screen disappears, preventing redundant synchronous queries during quick navigation.
- [x] Route calendar-notification refresh through the central calendar refresh path to avoid duplicate event queries and notification rescheduling on store changes, foreground entry and preference restore.
- [x] Refresh calendar, reminder and event notification data when the app returns to the foreground.
- [x] Cancel TIMELINE-owned pending notifications when the corresponding EventKit read access is no longer available.
- [x] Remove duplicate EventKit change observation from the settings screen.
- [x] Guard asynchronous reminder and notification refreshes with request revisions so superseded fetches cannot overwrite newer UI data or pass stale results to notification scheduling.
- [x] Reset loading indicators when reminder access is unavailable, including permission-revocation refreshes, so an interrupted in-flight fetch cannot leave Tasks or Reminders stuck in a loading state.
- [x] Serialize reminder-notification operations and calendar-event-notification operations independently, preventing overlapping remove-and-reschedule sequences from deleting or superseding each other's pending requests.
- [x] Guard notification permission checks and queued mutations with per-category request revisions, so a stale refresh that resumes after an authorization await cannot enqueue work after a newer disable, cancel or preference restore.
- [x] Guard asynchronous notification-status callbacks with a revision so older authorization/pending-count responses cannot overwrite newer status.
- [x] Validate imported backup identifiers: reject blank/oversized values, duplicate hidden-calendar IDs, and unreasonable calendar-filter counts before confirmation or restore.
- [x] Add unit-test cases for malformed and duplicate backup identifiers, empty defaults, excessive identifier counts, overlong calendar/default-list identifiers and the 512-character boundary (tests executed successfully in GitHub Actions).
- [x] Remove both pending and already-delivered TIMELINE notifications when a notification category is disabled, cancelled or loses its required notification permission; routine rescheduling only replaces pending requests and preserves Notification Center history.
- [ ] Verify authorization and reminder fetching on physical iPhone and iPad.
- [ ] Verify create, edit, complete and delete with real iCloud, Google/Exchange and restricted reminder lists.
- [ ] Verify local notification permission, scheduling, cancellation and delivery on a physical iPhone.

## Known limitations

The agenda reads Apple Calendar with full access and supports creating, editing and deleting events, including all-day events that use the next local midnight as their exclusive end boundary. It also reads incomplete Apple Reminders and shows due items in the continuous agenda as separate task cards; overdue reminders are grouped on the first visible day. Event cards now use the source Apple calendar color where EventKit provides a convertible color, with the category palette as fallback. Month-view event indicators use the first event's source calendar color for that day. Completing an agenda reminder updates the original Apple Reminders record. Creation and editing validate the time range; new events can be configured as open-ended daily, weekly, monthly or yearly series using EventKit recurrence rules. Existing recurring occurrences are identified from EventKit recurrence metadata. Current edit and delete operations intentionally use `.thisEvent`, so they affect only the selected occurrence; the editor explains this. There is not yet a series-wide edit/delete choice or recurrence end-date editor. Recurrence intervals from 1–30 are supported for daily, weekly, monthly and yearly rules. Recurring-occurrence deletion now names the selected occurrence explicitly. Each displayed occurrence has a distinct UI identity derived from EventKit's event identifier and original occurrence date; edit/delete re-fetch the exact occurrence using a bounded date query. Stale-edit checks include recurrence frequency, interval, original occurrence date and detached-occurrence state. Editing re-reads the live EventKit event and compares its original title, dates, location, all-day state and calendar identity before writing, rejecting stale edits rather than overwriting external changes. The editor remains open after a rejected save so the user's draft is not discarded; deletion requires explicit confirmation. Save, update and delete failures are surfaced in the UI. Without full access, deterministic in-memory preview data remains visible; quick-added preview items are not persistent.

Apple Reminders currently lists incomplete reminders and supports create, edit, complete and delete through EventKit. Reminder edits re-fetch the live record and compare its title, notes, due date, priority, completion state and destination list against the originally displayed snapshot; if another app changed the record while the editor was open, TIMELINE rejects the save and keeps the draft open instead of silently overwriting the external change. New reminders use the explicitly selected default reminder list when available; the system default is used only when no explicit list was selected. If an explicitly selected list is no longer available, creation is rejected with an actionable error instead of silently saving elsewhere. Reminder edits preserve the existing list. New calendar events follow the same fail-closed rule: the system default is used only when no explicit calendar identifier is present, and a missing explicit destination is rejected rather than silently substituted. These flows still require physical-device and account-provider validation. Search is now implemented in the agenda header. It searches Apple Calendar events within a bounded interval from one year before today through two years ahead, respecting hidden calendar filters, and incomplete Apple Reminders across lists. Event results open the existing event editor. Opt-in local notifications are implemented for dated, incomplete Apple Reminders: date-only reminders are scheduled for 09:00 local time, timed reminders use their due time, and up to 30 upcoming reminders are scheduled, leaving capacity for calendar-event notifications. The bell control in the agenda opens the More tab where notification settings live. Calendar-event notifications are now implemented as a separate opt-in from reminder notifications. Timed events can notify 5, 15, 30 or 60 minutes before start; all-day events notify at 09:00 on the event date. The service schedules up to 30 upcoming visible-calendar events within a 60-day window and uses a separate identifier namespace so reminder notifications are not removed when event notifications are refreshed or disabled. These flows are not yet verified on a physical device. EventKit store changes are now observed centrally by app state rather than only while the More screen is visible. The central calendar refresh also publishes a data revision consumed by the calendar overview, replacing its separate EventKit observer and preventing duplicate fetch paths; calendar-filter changes use that same revision. The app state publishes a revision for visible screens; the agenda uses it to refresh its separately loaded reminder rows while avoiding a second calendar fetch for the same store-change notification. Calendar notification refresh is also initiated only by the central calendar refresh path, including the no-access path which cancels stale scheduled event notifications; this avoids duplicate event queries and notification rescheduling on store changes, foreground entry and preference restore. Asynchronous reminder and event-notification refreshes carry request revisions, so a fetch superseded while awaiting EventKit does not hand stale results to the notification scheduler. The agenda, tasks and reminders screens also reject out-of-order reminder fetch results before updating visible rows. Inside the notification service, reminder and calendar-event mutations each use an independent serial operation queue, so cancellation and rescheduling for the same notification category cannot interleave their pending-request removal and add steps. Each category also has a monotonically increasing request revision checked before and after asynchronous permission reads and again when queued work executes. This prevents a refresh suspended while reading notification authorization from being queued after a newer disable/cancel/restore request. Notification authorization and pending-count callbacks also use a status revision so older callbacks cannot overwrite a newer status snapshot. Explicitly disabling/cancelling a notification category, or discovering that iOS notification permission has been revoked, removes both its pending requests and already-delivered alerts from Notification Center; normal refreshes only replace pending requests and do not erase delivered notification history. The app also refreshes calendar and reminder data when returning to the foreground. TIMELINE-owned pending event/reminder notifications are cancelled if the corresponding read permission is no longer available. The Tasks tab now presents the same Apple Reminders source of truth in due-date groups; it does not create duplicate task records. Default destination identifiers are persisted locally; if a selected calendar/list is no longer available, creation falls back to the system default. More now contains appearance, calendar visibility, default calendar, default reminder-list settings, and a versioned JSON backup/import flow for those app-owned preferences plus notification settings. Unit tests cover JSON round-trip and validation of schema version, appearance, event-notification lead time, blank/duplicate identifiers, empty default identifiers and excessive calendar-filter counts; these tests have been executed successfully in GitHub Actions in this environment. Backup import validates identifier content and bounds before showing the restore confirmation, and does not silently normalize malformed external data. Restore requires explicit confirmation, validates the schema, and does not include or modify Apple Calendar events or Apple Reminders records. Calendar day/week/month/year views are now scaffolded but still need device validation and visual comparison against the approved reference. The iPad layout is an initial scaffold and has not been compared against the approved reference image on-device. No IPA or release build has been produced. GitHub Actions run `48991938026` verified the iOS Simulator build and all 45 unit tests passed (0 failures) for commit `948aa2362a19085f9cd1ee8d0e986571a5ee167e` on 2026-12-12. Physical-device validation remains outstanding.

## Build locally

Install XcodeGen, then from the repository root:

```sh
brew install xcodegen
xcodegen generate
open Timeline.xcodeproj
```

Select the Timeline scheme and an iPhone or iPad simulator, then build and run in Xcode.

## Next engineering tasks

1. Compile the project and run the ISOWeek tests using the current Xcode toolchain.
2. Validate recurring event creation, occurrence exceptions, and EventKit recurrence behavior across iCloud/Google/Exchange calendars on physical devices.
3. Verify EventKit create, edit and delete flows on physical iPhone and iPad devices.
3. Verify central EventKit store-change observation, foreground refresh and permission-revocation cancellation on physical devices.
4. Validate agenda reminder grouping, overdue handling, calendar colors and completion on device; include undated reminders in a deliberate dedicated area if desired.
5. Validate and refine day/week/month/year calendar experiences, including a fuller year-at-a-glance layout.
6. Compare iPhone and iPad screenshots against the approved reference and tune only to match it.
7. Validate calendar-event notification authorization, lead times, all-day behavior, cancellation and delivery on a physical iPhone.
8. Run preference backup unit tests; verify export/import, malformed/unsupported backup rejection, restore confirmation, and notification rescheduling on physical iPhone and iPad.
9. Verify rapid notification enable/disable, permission denial/revocation, preference restore during refresh, and pending-count accuracy on a physical iPhone.
10. Verify backup validation rejects identifiers longer than 512 characters and accepts the 512-character boundary; run the full preference-backup test suite.
11. Verify stale-reminder conflict handling by editing the same reminder in Apple Reminders while its TIMELINE editor is open; confirm TIMELINE rejects the stale save and preserves the draft.


## Recurring occurrence identity hardening

- Extracted EventKit occurrence identity into the Foundation-only `EventOccurrenceIdentity` domain type. Its stable identifier combines the EventKit event identifier with the original occurrence date when present.
- Calendar lookup now uses the same identity matcher as agenda row identity: both stable-ID generation and matching canonicalize occurrence timestamps to the nearest whole Unix second, with an explicit nil/non-nil distinction. Dates that round into different second buckets are intentionally treated as different occurrences.
- Added unit tests for distinct recurring occurrences, non-recurring IDs, tolerance matching, wrong event IDs, and recurring/non-recurring mismatches.
- Tests have been executed successfully in GitHub Actions. Physical-device validation is still required for detached/moved occurrences, all-day recurrences, DST transitions, and calendars backed by iCloud/Google/Exchange.


### Fail-closed calendar lookup

- Exact event lookup now treats a missing original calendar as a hard lookup failure. It does not broaden a calendar-scoped query to every available calendar, avoiding accidental matches after calendar removal or account disconnection.
- If an item has no calendar identifier (for example, local preview data), the lookup may still use the bounded all-calendar query; EventKit-backed fetched events carry their calendar identifier.
- This is a defensive code-path change and still needs device validation with removed calendars, account disconnection, and calendar moves.


## Automated iOS test workflow

- Added a GitHub Actions workflow on macOS that installs XcodeGen, generates the Xcode project from `project.yml`, then builds the app and runs the `Timeline` unit-test scheme on an automatically selected available iPhone simulator.
- Workflow runs for pushes and pull requests to `main`, and can also be started manually.
- The simulator-selection issue is resolved. Hosted run 26 reached Swift compilation and exposed an invalid `TimelineColor.surfaceLight` reference in the iPad agenda. The reference has been corrected to the existing system-background token `TimelineColor.canvas`; a new CI run is required to verify compilation and execute tests. No IPA has been produced.


## Overnight event time ranges

- Added a Foundation-only `AgendaEventTimeRange` builder shared by the agenda editor and unit tests.
- Creating or editing an event whose end clock time is earlier than its start now produces an end date on the following local calendar day. This enables overnight shifts and events without changing the existing event model or EventKit source-of-truth design.
- Equal start and end clock times are rejected as ambiguous rather than silently interpreted as either a zero-length event or a 24-hour event; the save action is disabled for this case.
- Added tests for normal same-day ranges, overnight ranges and equal-time rejection. Tests have been executed successfully in GitHub Actions.


## DST-safe event time construction

- Reworked `AgendaEventTimeRange` to resolve clock times using the selected calendar and its time zone, rather than adding hour/minute components to midnight.
- Nonexistent local times during the spring-forward gap use `nextTimePreservingSmallerComponents`; repeated times during the autumn transition use the first occurrence. This policy is explicit and deterministic.
- Overnight detection compares the selected clock components, then resolves the end time on the next local calendar day.
- Added Stockholm tests for a nonexistent spring time (02:30 resolves to 03:30) and the first occurrence of repeated autumn 02:30 (UTC offset +02:00). Tests have been executed successfully in GitHub Actions.


## Detached recurring occurrence handling

- Added `AgendaItem.isRecurringOccurrence`, which recognizes both regular recurrence instances (recurrence rule present) and detached exceptions that EventKit marks with `isDetached`.
- Updated agenda edit and delete confirmations to keep detached exceptions identified as individual recurring-series occurrences. The UI now explicitly says “Redigera tillfälle” and “Ta bort detta tillfälle” for moved exceptions, and the delete confirmation explains that the remaining series is retained.
- Added unit tests for detached occurrence classification and ordinary one-off events. Tests have been executed successfully in GitHub Actions.
- This is a UI/model classification fix; the EventKit write path remains scoped to `.thisEvent`. Physical-device validation is still required to confirm EventKit's detached occurrence metadata across iCloud, Google and Exchange calendars.

## All-day event editing

- Added a “Heldag” toggle to the event editor. When enabled, start/end clock controls are hidden and the selected local date is saved as a full-day EventKit interval ending at the next local midnight.
- Existing all-day events open with the toggle enabled, so editing their title or date does not silently convert them into timed events.
- Added Foundation-only tests for one-day boundaries and Stockholm's 23-hour spring and 25-hour autumn DST days. Tests have been executed successfully in GitHub Actions.


## Latest CI verification – 2026-12-12

- GitHub Actions run `48991938026` for commit `948aa2362a19085f9cd1ee8d0e986571a5ee167e` completed the iOS Simulator build successfully.
- All 45 unit tests passed with 0 failures.
- Local notification scheduling is capped at 30 reminders and 30 calendar events (60 total), preserving headroom within the iOS pending-notification limit.
- Calendar event creation rejects recurrence intervals below 1 before calling EventKit.
- Calendar deletion now re-fetches the exact occurrence and compares its original snapshot (title, dates, location, all-day state, calendar, recurrence and detached-occurrence metadata) before removing it; stale deletion is rejected.
- The calendar overview currently provides day, ISO week, month and year modes. Its year overview shows compact month grids with ISO week numbers; visual and interaction validation against the approved iPad/iPhone references remains outstanding.
- Added date-aware reminder grouping: timed reminders whose time has passed today are overdue; date-only reminders due today remain in Today; future timed reminders today remain in Today; undated reminders remain separate.
- Added five regression tests for these reminder grouping rules.
- Date-only Apple Reminders retain date-only EventKit components when edited; explicit timed midnight remains `00:00`.
- No IPA has been generated. Physical iPhone/iPad and real EventKit account validation are still required.


## Latest verification addendum – 2026-12-13

This addendum supersedes the older 45-test verification note above.

- GitHub Actions run [49041516833](https://github.com/72cbbw422f-alt/time/actions/runs/49041516833), run 68, tested commit `64f3f7e51e749ed04149a2e36c3f85cab0432c48`.
- The iOS Simulator build completed successfully with Xcode 26.3.
- **All 50 unit tests passed with 0 failures.**
- Five new `EventNotificationDateTests` verify timed-event lead times, all-day notifications at 09:00 local time, date normalization for all-day events, and Stockholm daylight-saving behavior.
- The next code-validation step remains physical-device testing. The latest run is not an archive, signed build or installable IPA.


## Local image-to-event capture – in progress (2026-12-14)

- [x] Add on-device Apple Vision text recognition for selected Photos images; recognition is local and requests Swedish and English.
- [x] Preserve image orientation when submitting the image to Vision.
- [x] Populate the existing quick-entry field with recognized text; the user must still invoke parsing and explicitly review/save the event.
- [x] Support multi-line OCR text in the quick-entry editor.
- [x] Parse Swedish numeric dates with an explicit year (DD/MM/YYYY and DD.MM.YYYY) and ISO dates (YYYY-MM-DD), alongside existing relative-day/time phrases.
- [x] Reject invalid calendar dates and numeric dates without an explicit year rather than guessing.
- [x] Parse independent event drafts from separate OCR text lines and present a review queue; saving one reviewed event advances to the next without closing the editor.
- [x] Group adjacent OCR lines in a bounded three-line window when title, date and time are split across lines; added regression tests for two events and for avoiding merges across a complete next event. Column-aware grouping remains open.
- [x] Reject OCR entries containing multiple clock tokens (for example `10:00–12:00`) until explicit time-range parsing is implemented; this avoids silently treating the end time as part of the event title.
- [x] Reject nonexistent local wall-clock times during daylight-saving transitions instead of allowing Calendar to silently normalize the requested time; add a Europe/Stockholm spring-transition regression test.
- [x] Add conservative geometry-aware ordering for clear two-column OCR layouts: read down the left column, then down the right. A clearly separated full-width heading above the columns is retained first; ambiguous mid-poster full-width text falls back to top-to-bottom row ordering. Added five Foundation-level ordering tests.
- [x] Add camera capture entry point using the system camera picker; physical-device verification remains open.
- [ ] Add share-sheet entry point.
- [ ] Extract location and notes from recognized text when deterministic and unambiguous.
- [x] Detect likely duplicates against the selected writable calendar and ask before saving; the user can explicitly continue.
- [ ] Verify duplicate warnings against real EventKit calendars on a physical iPhone/iPad.
- [ ] Add OCR/parser tests for multiple event layouts, image failure states, date ambiguity and locale/time-zone boundaries.
- [ ] Verify Photos picker, Vision recognition and the complete EventKit save flow on a physical iPhone and iPad.

Current scope limitation: adjacent title/date/time lines can be grouped within a bounded three-line window. Clear two-column layouts are ordered column-by-column, and a clearly separated full-width heading above the columns is retained first. Mid-poster full-width headings, wrapped titles and irregular multi-column layouts remain ambiguous and use conservative row ordering. The geometry heuristic has not yet been validated against a representative image corpus. The source image is not retained after review. The feature is not release-verified until the latest simulator workflow passes and physical-device checks are completed.


## Explicit calendar destination safety – 2026-12-15

This change is included in the consolidated image-capture pull request so calendar destination behavior and its regression tests are validated together.

- Calendar creation resolves a stored explicit calendar identifier only if that calendar is still available. A stale or removed explicit selection is rejected with a user-facing error; TIMELINE does not silently redirect the event to the system default.
- The system default is used only when no explicit calendar identifier is present. If the system default is unavailable or not among the available calendars, creation is rejected.
- Added Foundation-only resolver tests for valid explicit selection, unavailable explicit selection, valid system-default fallback, missing default and unavailable default.
- This protects the user's chosen destination but still requires physical-device validation with removed calendars, account disconnection and read-only calendars.


## Latest consolidated verification – 2026-12-15

- GitHub Actions run [49499702226](https://github.com/72cbbw422f-alt/time/actions/runs/49499702226) tested commit `a65e84b09cfd5a1b0e947b90c701102f80809d3f`.
- The iOS Simulator build completed successfully and **all 95 unit tests passed with 0 failures**.
- The run includes the calendar destination fail-closed resolver, OCR date/parser and reading-order regressions, and the one-shot continuation gate protecting the Vision completion callback and synchronous request error path.
- This is simulator validation only. It does not establish physical-device Vision behavior, EventKit provider behavior, visual fidelity, a signed archive or an installable IPA.
- The latest QA handover has been refreshed with this run. Subsequent documentation commits require their own CI check before being treated as the current verified head.


## Camera capture and OCR label regression – 2026-12-15

- Added `CameraCaptureView`, a UIKit system-camera wrapper, and a camera action in the event image capture flow. The captured image is sent through the existing local Vision OCR path; it is not saved as a separate attachment.
- Added the Swedish `NSCameraUsageDescription` to `project.yml` and an explicit UIKit import in `AgendaView.swift`.
- The 2026-12-15 CI retry for commit `8132d4b5dd331071940a12111f7cb6a57145aec5` ran 136 tests and exposed one failure in empty OCR supplementary labels. The multiline regex allowed whitespace matching across newlines, so an empty label could capture the next label. It now uses horizontal whitespace only, and a regression test covers adjacent OCR lines.
- The corrected code is newer than the failed CI run. It is not yet build-verified. Camera operation, Photos picker, Vision recognition and EventKit save still require physical-device checks. Share-sheet intake and duplicate detection are not implemented.


## Current branch-head verification – 2026-12-15

- Current tested commit: `7bedaae203e95fdc15775f1094ffae3ee0d10c06`.
- GitHub Actions run [49663427166](https://github.com/72cbbw422f-alt/time/actions/runs/49663427166), run #304, completed successfully.
- **138 simulator unit tests passed; 0 failures.** Xcode reported `** TEST SUCCEEDED **`.
- The run includes the latest OCR supplementary-label parser fix, including regression coverage for empty labels, adjacent OCR lines and horizontal tabs, as well as the camera capture source changes.
- Physical iPhone/iPad checks remain outstanding for camera authorization and capture, Photos picker, Vision image quality and real EventKit behavior. Share-sheet intake and duplicate warnings are still unimplemented.
- PR #25 remains draft and unmerged. No IPA has been generated.


## Duplicate warning and latest CI status – 2026-12-16

- Implemented conservative duplicate detection for event creation and editing. Matching requires the same normalized non-empty title and the same all-day mode; timed events match within five minutes, while all-day events match on the same local calendar day.
- EventKit lookup is limited to the selected writable calendar. When editing, the current occurrence is excluded. The warning is advisory and offers an explicit “Spara ändå” choice; no event is silently removed or changed.
- Added nine matcher test methods covering normalization, Swedish letter distinctions, exact five-minute boundary, just-outside boundary, empty/nil titles, all-day matching and mismatched titles/types.
- Latest branch-head CI run: [run #315](https://github.com/72cbbw422f-alt/time/actions/runs/49734354336), for commit `8cbdaeb8a5e0681e2f97f689b3669b759d82bc0e). At the time of this update the run is **pending** and has not produced a test result. The earlier successful run #312 tested the prior code commit, not this latest test addition.
- Share-sheet intake remains unimplemented. Physical iPhone/iPad validation of camera, Photos, Vision, duplicate lookup and real EventKit behavior remains outstanding. No installable IPA has been generated; PR #25 remains draft and unmerged.


## Latest CI verification – 2026-12-18

- Verified branch commit: `b1941383f782224c3db03fd15d28cc5030ea18cb`.
- iOS Simulator CI: [50311701880](https://github.com/72cbbw422f-alt/time/actions/runs/50311701880) passed with **155 tests, 0 failures**.
- Unsigned iOS archive and package: [50311691128](https://github.com/72cbbw422f-alt/time/actions/runs/50311691128) succeeded and uploaded artifact `TIMELINE-FlareStore-unsigned`.
- The package is unsigned and has not been installed or validated on physical devices. Real EventKit accounts, notification delivery, camera/Vision image quality and iPhone/iPad visual fidelity remain open validation items.


## Verification update – 2026-12-19

- Current PR #25 head: `60ce489d0874419ac8b4f7cb81d39960de0e0bd8`.
- iOS Simulator workflow [50405831005](https://github.com/72cbbw422f-alt/time/actions/runs/50405831005): **success**. The build/test job and all reported steps completed successfully. The available summary does not expose a test count.
- Unsigned archive workflow [50405822953](https://github.com/72cbbw422f-alt/time/actions/runs/50405822953): **success**. Archive, unsigned IPA packaging and artifact upload all completed successfully.
- Artifact `TIMELINE-FlareStore-unsigned`, ID `17275071603`, size 667,074 bytes, SHA-256 `01fc74efffc8e7b799fe5e8adbd1abc6220428de384159fbaf672c86c5f8fd3a`; expires 2026-12-25 22:57:55 UTC.
- The eight `CalendarMonthEventCounterTests` are present on this branch head. The successful workflow summary does not provide a test count, so this note does not claim a specific number of tests.
- The artifact is unsigned and intended for the owner's FlareStore signing process. Archive success does not prove installation or runtime behavior on a physical device.
- Physical iPhone/iPad layout and accessibility checks, real EventKit provider synchronization, reminder-provider error behavior, notification delivery, and camera/Photos/Vision OCR quality remain open validation gates.
- PR #25 remains open, draft and unmerged.


## Exact branch-head verification – 2026-12-25 (dba50a3)

- PR #25 head: `dba50a343a798040acefbbc49e6d4559483b4c07` on `feature/local-image-event-capture`.
- iOS Simulator workflow [51788987995](https://github.com/72cbbw422f-alt/time/actions/runs/51788987995) completed successfully: **170 tests on iPhone and 170 on iPad, 0 failures on each**; Xcode reported `TEST SUCCEEDED`.
- Unsigned archive workflow [51788978704](https://github.com/72cbbw422f-alt/time/actions/runs/51788978704) completed successfully, including archive, unsigned IPA packaging and artifact upload.
- Artifact `TIMELINE-FlareStore-unsigned`, ID `17849777312`, 701,881 bytes, SHA-256 `29b19cef153303c76d9ddceb6560d7e1be48491c0d7aa114add70e36faad0b9c`; expires 2027-01-01 13:07 UTC. It is unsigned and has not been installed or validated on a physical device.
- This supersedes the older 2026-12-19 verification note above. Keep PR #25 open, draft and unmerged.

### Reminder fetch semantics audit

- `ReminderAccessService.fetchIncompleteReminders()` receives EventKit's optional `[EKReminder]?` callback and currently maps `nil` to an empty array.
- Apple's current API documentation describes the optional callback result but does not define `nil` as a distinct provider/network error. Apple's sample code also treats the array as optional. No safe error classification or source change is justified from documentation alone.
- Physical-device testing with iCloud, Google and Exchange accounts, including offline/delayed sync and reconnect, remains required. Do not claim that a successful callback proves remote synchronization is complete.
