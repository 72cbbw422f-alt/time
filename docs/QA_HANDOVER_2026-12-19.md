# TIMELINE – QA addendum, 2026-12-19

This addendum records exact-head automated verification after adding a dedicated iPad Simulator test destination to CI. It supplements the earlier QA handover and does not replace physical-device testing.

## Exact-head verification

- Pull request: [#25 – Add on-device photo OCR to event creation](https://github.com/72cbbw422f-alt/time/pull/25)
- Branch: `feature/local-image-event-capture`
- Tested head: `69cba2b3518254554a0317d2812072056b3645eb`
- PR remains open, draft and unmerged.

### iOS Simulator workflow

- Run: [50506141576](https://github.com/72cbbw422f-alt/time/actions/runs/50506141576)
- Result: success.
- iPhone simulator: 164 tests, 0 failures; Xcode reported `TEST SUCCEEDED`.
- iPad simulator: 164 tests, 0 failures; Xcode reported `TEST SUCCEEDED`.
- The iPad destination resolved to iPad Pro 11-inch (M4), iOS 18.5.
- Both destinations ran the same `Timeline` scheme and unit-test suite with code signing disabled.

### Unsigned archive and IPA packaging

- Run: [50506136488](https://github.com/72cbbw422f-alt/time/actions/runs/50506136488)
- Result: success; archive, package and artifact upload completed.
- Artifact: `TIMELINE-FlareStore-unsigned`
- Artifact ID: `17317240667`
- Size: 669,654 bytes
- SHA-256: `bcb00a75fa5d1f6fc7ede34b38fd4d47ee8274702549864402b9549e8937831e`
- Expires: 2026-12-26 15:41 UTC.
- [Open artifact in GitHub Actions](https://github.com/72cbbw422f-alt/time/actions/runs/50506136488/artifacts/17317240667)

The artifact is unsigned and intended for the owner's FlareStore signing flow. CI archive success does not establish successful installation or runtime behavior on a physical device.

## Release gates still outstanding

1. Install and launch on physical iPhone and iPad.
2. Compare Aurora light and dark appearance, navigation, Dynamic Type and iPad layouts against the approved reference.
3. Validate real EventKit and Reminders accounts, provider synchronization, cross-year multi-day events, recurrence and read-only calendars.
4. Verify notification permission, scheduling, delivery, cancellation and revocation on device.
5. Test camera/Photos intake, Vision OCR, multi-column posters, multi-event review and save behavior on device.
6. Verify portrait/landscape behavior and app performance on physical devices.

**Status:** automated iPhone and iPad simulator tests and unsigned IPA packaging pass for the exact head above. Physical-device validation remains outstanding. Keep PR #25 open and in draft; do not describe the app as release-ready.


## Additional EventKit source audit – 2026-12-19

Reviewed the current implementations of `CalendarAccessService`, `ReminderAccessService`, `EventOccurrenceIdentity`, `CalendarSelectionResolution`, `CalendarOverviewView` and `LocalNotificationService`.

### Confirmed safeguards in source

- Creating an event resolves the explicitly selected calendar first and fails closed if that calendar is missing. It does not silently redirect to the system default.
- Event creation, editing and deletion reject calendars that do not allow modifications.
- Event edits and deletes re-fetch the selected EventKit item and compare its live fields with the editor/list snapshot before writing. A changed external event is rejected instead of being overwritten.
- Recurring occurrences include EventKit's occurrence date in their stable identity. Stable IDs and matching both canonicalize subsecond precision to the nearest second; tests cover same-second and adjacent-second cases.
- Editing/deleting a recurring item uses `.thisEvent`, consistent with the UI's occurrence-only behavior. Series-wide editing is not represented as implemented.
- Reminder CRUD applies the same fail-closed list selection, writable-list check and stale-snapshot protection.
- Notification scheduling keeps separate reminder/event namespaces and operation queues, caps each category at 30 scheduled requests, and uses request revisions to prevent stale asynchronous refreshes from superseding newer settings.

### Year-boundary limitation to verify on real providers

The year overview fetches the selected calendar-year interval, then counts fetched events intersecting each month using a half-open month interval and the shared calendar-aware end-date fallback. This source review confirms the counting logic for events already returned by EventKit; it does **not** prove provider behavior for an event whose start is outside the queried year but whose duration overlaps it. Verify a multi-day event crossing December/January against real iCloud, Google and Exchange calendars on device before treating that edge case as signed off.

### Audit conclusion

No source-only change was made during this pass. The reviewed safeguards are backed by the current implementation and existing unit tests, but EventKit provider synchronization and physical notification delivery remain integration-test items. Do not infer real-account correctness from simulator unit tests.
