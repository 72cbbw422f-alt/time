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
