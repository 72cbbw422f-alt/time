# TIMELINE – QA addendum, 2026-12-18

This addendum records verification for the exact current head of PR #25 after the month-overlap counter and Stockholm DST regression tests were added. It supplements `docs/QA_HANDOVER.md`; it does not replace earlier historical records.

## Exact-head automated verification

- Pull request: [#25 – Add on-device photo OCR to event creation](https://github.com/72cbbw422f-alt/time/pull/25)
- Branch: `feature/local-image-event-capture`
- Exact head: `eb73b2570880e76d843303a39a5576659cbb1398`
- PR state at verification: open, draft, unmerged.

### iOS Simulator tests

- Workflow run: [50399737361](https://github.com/72cbbw422f-alt/time/actions/runs/50399737361)
- Result: **success**
- Job: `Build and test iOS app`
- All reported job steps completed successfully, including Xcode selection, XcodeGen installation, project generation and the build/test step.
- The available job summary does not expose the Xcode test count or detailed test log. No test-count claim is made.

### Unsigned archive and IPA packaging

- Workflow run: [50399731419](https://github.com/72cbbw422f-alt/time/actions/runs/50399731419)
- Result: **success**
- Job: `Archive unsigned iOS app for FlareStore`
- Archive, package and artifact-upload steps all completed successfully.
- Artifact: `TIMELINE-FlareStore-unsigned`
- Artifact ID: `17271668544`
- Size: 667,078 bytes
- SHA-256: `fc91f447ec250530241dc8ad6411bfbf6fbd216151fa46f926c630f424a9abb3`
- Expires: 2026-12-25 22:21:14 UTC.

The artifact is unsigned and intended for the owner's FlareStore signing flow. Archive success does not establish successful installation, runtime behavior or physical-device validation.

## Source and test review

- Year overview month counts delegate to `CalendarMonthEventCounter`.
- The helper uses a half-open calendar-month interval and the shared `AgendaItem.resolvedEndDate(using:)` fallback.
- The focused month-counter test file contains eight tests, including Stockholm all-day cases at the March and October 2026 month ends.
- EventKit year-view fetching still queries the selected calendar-year interval. The unit tests validate month counting after events have been fetched; they do not prove that EventKit returns a multi-day event whose start lies outside the queried year. Verify this against real iCloud, Google and Exchange calendars on device.
- Recurring-event editing remains occurrence-scoped. The editor explicitly communicates that only the selected occurrence is changed; series-wide editing is not implemented.
- The current source review does not establish provider synchronization reliability, notification delivery, OCR recognition quality on representative physical-device images, or visual fidelity on iPhone/iPad.

## Remaining release gates

1. Install and launch on physical iPhone and iPad using the owner's signing/install process.
2. Compare Aurora light and dark appearance, navigation, Dynamic Type and iPad layouts against the approved reference.
3. Test EventKit authorization, real provider sync, cross-year multi-day events, recurring and detached occurrences, and read-only calendars.
4. Test Reminders authorization, empty/offline/provider-error states, CRUD and notification delivery.
5. Test camera/Photos intake, Vision OCR, multi-column posters, multi-event review and save behavior on device.
6. Verify portrait/landscape behavior and resolve the Xcode supported-orientations warning only after product validation.

**Release status:** automated simulator workflow and unsigned archive packaging pass for the exact head above. Physical-device and provider validation remain outstanding. Keep PR #25 open and draft; do not describe the app as release-ready.
