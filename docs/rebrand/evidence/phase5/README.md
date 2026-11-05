# Phase 5 Android Evidence Index

**Device:** Android Emulator `sdk_gphone64_x86_64`, Android 15/API 35, 1080×2400 px, 420 dpi. No physical phone or ARTEMIS MCP was used. Screenshots are emulator state captures, not the eight original audit screenshots.

## Latest installed-session capture (pre-final candidate)

- `emulator-live-current.png` / `.xml` — empty Notes landing with one shell `New note` action and the visible create-menu affordance; captured 2026-11-05 from an installed pre-final debug session. Later app and Settings edits were made after this capture. It is not final-source acceptance evidence; the final APK was not installed.

## Historical captures (not final-source visual acceptance)

- `emulator-home.png` — predates removal of the duplicate inline “Create your first note” action.
- `emulator-home-final.png` — reflects the one-action Notes empty state, but predates final Schedule/Settings edits.
- `emulator-schedule.png` — predates hiding the Schedule-local `+` action when the shared shell owns event creation; it shows duplicate creation entry points.
- `emulator-settings.png` and `emulator-settings-bottom.png` — predate the final Backup & Recovery wording and Licenses trailing-chevron correction.
- `emulator-tasks.png`, `emulator-drawer.png`, `emulator-create-menu.png` — earlier emulator views; current behavior is source/host-tested, not recaptured from the final APK.
- `emulator-create-dismiss-back.xml` and `emulator-create-dismiss-outside.xml` — hierarchy snapshots from earlier Back/outside dismissal checks; they do not include screenshot pixels.

## Evidence gaps

- No cold-start log artifact or final-build notification-permission/reminder journey is present. U2 is source and host-test verified; Android confirmation remains pending.
- No original Claude/Gemini audit documents or eight reference screenshots were present at the supplied paths.
- No private content was created for this capture set. Locked-content redaction and authorization remain covered by host tests.
