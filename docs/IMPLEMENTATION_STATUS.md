# Implementation status

Last updated: 2026-12-11

## Phase 0 – Repository foundation

- [x] Product and engineering specification committed.
- [x] XcodeGen project manifest added.
- [x] SwiftUI app entry point and navigation shell added.
- [x] Design tokens established.
- [x] ISO 8601 week utility implemented.
- [x] ISO week boundary tests added.
- [x] Initial responsive iPhone/iPad agenda UI added.
- [x] Temporary preview events and local-only quick-add flow added.

## Phase 1 – Design-faithful app shell

- [x] Continuous agenda structure for today and the following days.
- [x] Date strip with week number on every visible date.
- [x] Week number shown in each day heading.
- [x] iPad sidebar and multi-day columns scaffolded.
- [x] Light/Dark adaptive system surfaces.
- [ ] Compare against the original reference image on actual iPhone and iPad screenshots.
- [ ] Tune exact spacing, typography, colors and card proportions after visual comparison.
- [ ] Add functional search and notification destinations.
- [ ] Replace preview-only event creation with EventKit.

- [x] Add an isolated EventKit authorization/read service (not yet connected to the UI).\n\n## Important implementation boundary

The current agenda is a UI foundation using deterministic in-memory preview data. An EventKit calendar authorization/read service now exists, but it is **not yet connected to the agenda UI**. The app does not yet read or write Apple Calendar from the visible screens, and Apple Reminders integration is not implemented. Quick-added preview items are not persisted and will disappear when the app restarts. No IPA or release build has been produced.

## Build locally

Install XcodeGen, then from the repository root:

```sh
brew install xcodegen
xcodegen generate
open Timeline.xcodeproj
```

Select the Timeline scheme and an iPhone or iPad simulator, then build and run in Xcode.

## Next engineering tasks

1. Inspect and validate the generated Xcode project and compile on the current Xcode toolchain.
2. Run the ISOWeek unit tests.
3. Compare iPhone and iPad screenshots to the approved reference; adjust only to match it.
4. Implement EventKit authorization and read-only event fetching behind a repository/service boundary.
5. Connect the agenda to real calendar data only after permissions and error states are handled.
