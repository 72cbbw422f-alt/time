# TIMELINE – QA addendum, 2026-12-30

This addendum records the exact-head simulator verification of the QA branch and the Apple bundle-identifier registration change. It supplements earlier handover records; it does not replace physical-device validation.

## Apple bundle identifier

- Registered App ID in the Apple Developer account: `app.poddymedia.timeline`.
- XcodeGen project configuration now uses `app.poddymedia.timeline` as `PRODUCT_BUNDLE_IDENTIFIER` and `app.poddymedia` as the bundle ID prefix.
- The previous identifier `se.timeline.app` was rejected by Apple as unavailable and was not registered in the user's visible App ID list.
- The App Store Connect app record has not yet been created.
- This configuration change must pass a fresh iPhone/iPad simulator CI run before it is considered verified.

## Previous exact-head automated verification

- Repository: `72cbbw422f-alt/time`
- QA branch: `qa/physical-device-fixes`
- Exact head tested: `c6fd1cdb836d0e904932269df6bbbdebfdd0ffd7`
- Pull request: [#30 – Fix physical-device permission flow and agenda preview data](https://github.com/72cbbw422f-alt/time/pull/30)
- Workflow: [iOS tests, run #651](https://github.com/72cbbw422f-alt/time/actions/runs/52652002768)
- Result: **success**
- Xcode selection, XcodeGen installation and project generation: **success**
- iPhone simulator build and unit-test step: **success**
- iPad simulator build and unit-test step: **success**
- The available job-step summary does not expose an exact test count. No count is inferred.

The bundle identifier change is later than run #651 and is not covered by that run.

## Branch and pull-request safeguards

- PR #30 remains the QA integration path and must remain open and unmerged.
- PR #30 targets PR #25's feature branch, not `main`.
- PR #25 remains open and unmerged against `main`.
- No merge to `main` is authorized by this change.
- No signed build, device-installable IPA or TestFlight upload was produced.

## Remaining release gates

1. Run fresh CI on the bundle-identifier change and verify XcodeGen project generation plus iPhone/iPad simulator build and unit tests.
2. Create the TIMELINE app record in App Store Connect using the registered `app.poddymedia.timeline` identifier.
3. Configure the App Store Connect API key and Codemagic signing/upload workflow only when the app is ready for that stage.
4. Install and launch on a physical iPhone and iPad through TestFlight.
5. Validate Calendar and Reminders authorization, denial, revocation and re-grant on device.
6. Validate real iCloud, Google and Exchange EventKit synchronization, including delayed/offline/reconnected provider behavior.
7. Verify create/edit/delete and recurring/detached event behavior against real accounts.
8. Verify local notification permission, scheduling, delivery, cancellation and rollback on device.
9. Exercise camera/Photos OCR with representative Swedish and English posters, including multi-event and multi-column layouts; verify review/edit/save behavior.
10. Compare iPhone and iPad layouts, rotation, Dynamic Type and VoiceOver against the approved 2026-12-20 Aurora/glass reference.
11. Exercise large calendars and reminder lists on physical devices and measure responsiveness.

## Distribution safeguards

- Intended distribution route remains **Codemagic → App Store Connect → TestFlight**.
- Do not use FlareStore or an unsigned IPA workflow for TIMELINE.
- Do not merge either PR without explicit approval.

**Conclusion:** the new Apple App ID is registered and the project configuration has been updated. The identifier change still requires fresh CI. Physical-device, real-account, notification, OCR, visual/accessibility and signed-distribution validation remain outstanding. Simulator success alone does not make TIMELINE TestFlight-ready.
