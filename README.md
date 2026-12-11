# TIMELINE

**Calendar · Tasks · Reminders**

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

## Project status

Repository foundation. The detailed product and engineering specification is in [docs/PRODUCT_SPEC.md](docs/PRODUCT_SPEC.md).

## Engineering principles

- SwiftUI, EventKit, EventKit Reminders and SwiftData.
- Apple EventKit data remains the source of truth for Apple calendar events and reminders.
- No silent overwrites or duplicate event creation.
- Performance, stability and sync correctness before feature expansion.
