# TIMELINE

**Kalender · Uppgifter · Påminnelser**

TIMELINE is a native iOS and iPadOS calendar and planning app.

## Locked product direction

- Default view: continuous **Agenda – Today & Upcoming**.
- Apple Calendar integration through EventKit.
- Apple Reminders integration through EventKit Reminders.
- Day, week, month and year views.
- ISO 8601 week numbers throughout all date and calendar views.
- User-selectable Light and Dark appearance.
- iPhone and iPad from the first release.
- Smart, local-first planning features without a mandatory paid AI service.

## Design authority

The approved user-provided reference image **“TIMELINE – Dagens agenda och framåt”** is the binding visual specification. Do not redesign or invent a different visual direction.

## Repository documents

- [Product and engineering specification](docs/PRODUCT_SPEC.md)
- [Implementation status and next tasks](docs/IMPLEMENTATION_STATUS.md)

## Current foundation

The repository now contains an XcodeGen project manifest and an initial SwiftUI app shell. The first agenda implementation includes a continuous seven-day flow, date selector, ISO week labels, an iPad sidebar/multi-day layout, adaptive Light/Dark surfaces and temporary preview events.

**Important:** this is a UI foundation, not a finished calendar app. Preview events are in-memory only. An isolated EventKit calendar authorization/read service has been added, but it is not connected to the visible agenda yet. Apple Reminders integration is not implemented. No IPA has been built or tested.

## Build locally

Install XcodeGen, then run:

```sh
brew install xcodegen
xcodegen generate
open Timeline.xcodeproj
```

## Engineering principles

- SwiftUI, EventKit, EventKit Reminders and SwiftData.
- Apple EventKit data remains the source of truth for Apple calendar events and reminders.
- No silent overwrites or duplicate event creation.
- Performance, stability and sync correctness before feature expansion.
