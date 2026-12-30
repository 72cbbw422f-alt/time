# TIMELINE – QA addendum, 2026-12-30

This addendum records the exact-head simulator verification of the current QA branch after the README status refresh. It supplements earlier handover records; it does not replace physical-device validation.

## Exact-head automated verification

- Repository: `72cbbw422f-alt/time`
- QA branch: `qa/physical-device-fixes`
- Exact head tested: `fd26b7e2cbb3aa6d8c4c48223c42f0bed0b4fa9b`
- Pull request: [#30 – Fix physical-device permission flow and agenda preview data](https://github.com/72cbbw422f-alt/time/pull/30)
- Workflow: [iOS tests, run #648](https://github.com/72cbbw422f-alt/time/actions/runs/52650229048)
- Result: **success**
- Job: `Build and test iOS app`
- Xcode selection, XcodeGen installation and project generation: **success**
- iPhone simulator build and unit-test step: **success**
- iPad simulator build and unit-test step: **success**

The available job-step summary does not expose an exact test count for run #648. No count is inferred.

## Branch and pull-request state at review

- PR #30 remains **open, draft and unmerged**.
- PR #30 targets `feature/local-image-event-capture`, not `main`.
- PR #25 remains **open, draft and unmerged** against `main`.
- No merge to `main` was performed.
- No signed build, device-installable IPA or TestFlight upload was produced.

## Remaining release gates

1. Install and launch on a physical iPhone and iPad.
2. Validate Calendar and Reminders authorization, denial, revocation and re-grant on device.
3. Validate real iCloud, Google and Exchange EventKit synchronization, including delayed/offline/reconnected provider behavior.
4. Verify create/edit/delete and recurring/detached event behavior against real accounts.
5. Verify local notification permission, scheduling, delivery, cancellation and rollback on device.
6. Exercise camera/Photos OCR with representative Swedish and English posters, including multi-event and multi-column layouts; verify review/edit/save behavior.
7. Compare iPhone and iPad layouts, rotation, Dynamic Type and VoiceOver against the approved 2026-12-20 Aurora/glass reference.
8. Exercise large calendars and reminder lists on physical devices and measure responsiveness.

## Distribution safeguards

- Intended distribution route remains **Codemagic → App Store Connect → TestFlight**.
- App Store Connect registration and API-key setup remain deferred until the remaining QA gates are close to passing, per the owner's current decision.
- Do not use FlareStore or an unsigned IPA workflow for TIMELINE.
- Do not merge either PR without explicit approval.

**Conclusion:** exact-head simulator CI is green for the current QA branch. Physical-device, real-account, notification, OCR, visual/accessibility and signed-distribution validation remain outstanding. Simulator success alone does not make TIMELINE TestFlight-ready.

## Follow-up verification — exact current QA head

- Exact QA branch head: `c6fd1cdb836d0e904932269df6bbbdebfdd0ffd7`
- Pull request: [#30 – Fix physical-device permission flow and agenda preview data](https://github.com/72cbbw422f-alt/time/pull/30)
- Workflow: [iOS tests, run #651](https://github.com/72cbbw422f-alt/time/actions/runs/52652002768)
- Result: **success**
- Xcode selection, XcodeGen installation and project generation: **success**
- iPhone simulator build and unit-test step: **success**
- iPad simulator build and unit-test step: **success**
- The available job-step summary does not expose an exact test count. No count is inferred.

This run verifies the exact current QA branch head, including the QA handover commit. It does not replace physical-device testing or validate real-account synchronization, notification delivery, OCR capture, accessibility or visual fidelity. The distribution safeguards and remaining release gates above remain unchanged.
