# Phase 5 Android Evidence Index

**Device:** Android Emulator `sdk_gphone64_x86_64`, Android 15/API 35, 1080×2400 px, 420 dpi (~411×914 dp). The final x86_64 debug APK was installed on a separate clean AVD (`emulator-5556`); no physical phone was used. Screenshots are synthetic QA state captures, not the eight original audit screenshots.

## Final-source Android smoke captures — 2026-11-05

**Capture build:** x86_64 debug APK `build/app/outputs/flutter-apk/app-x86_64-debug.apk`, SHA-256 `8219E2A7DFBCED6D3DD9EB9C5C51C03E6D57889B324AEA4CE9D615FB672ACCE0`; package `com.example.digital_memory` 1.0.0+4001. Flutter 3.47.5 / Dart 3.13.4.

These PNGs were captured from the installed final-source x86_64 debug APK. The QA session used a synthetic note, a synthetic attachment named `NoteHaven-QA-Attachment.pdf`, a synthetic task, and a synthetic event. The event was deleted; one synthetic note with attachment and one completed synthetic task remain on the isolated QA AVD. No private or locked content was used.

| Capture | What it records |
| --- | --- |
| `final-android/all-dashboard.png` | Notes-first All dashboard with Recent Notes and task content above utility shortcuts. |
| `final-android/all-bottom-clearance.png` | Maximum-scroll All dashboard; File Manager and Private Vault cards, including the Vault chevron, sit fully above the FAB. |
| `final-android/notes-list.png` | Notes landing with synthetic note. |
| `final-android/note-viewer-attachment.png` | Saved/reopened synthetic note with supported attachment. |
| `final-android/tasks-undo-offer.png` | Undo operation in progress: task is Pending and the snackbar reads “Task marked pending”; tapping Undo restores the prior completed state. |
| `final-android/tasks-after-undo.png` | Undo tapped; task returned to its prior Done state. |
| `final-android/schedule-empty.png` | Schedule empty state after synthetic event deletion. |
| `final-android/drawer.png` | Drawer with synchronized Notes selection and existing destinations. |
| `final-android/create-menu.png` | Contextual Text note, Task and Schedule event actions. |
| `final-android/settings-bottom.png` | Settings lower content including Auto-lock behavior, Backup & Recovery and About. |
| `final-android/settings-theme-system-dynamic.png` | System appearance with Material You enabled. |
| `final-android/settings-theme-brand-fallback.png` | Material You disabled and Pine Teal / warm-paper brand fallback. |
| `final-android/settings-light.png` / `settings-dark.png` | Light and dark Settings appearance. |
| `final-android/theme-picker.png` | Appearance sheet with System selected, Material You enabled and the palette-precedence note visible. |

Direct ADB/UIAutomator smoke also exercised shell tab switching, create-menu dismissal, note save/reopen and attachment, task completion/Undo, Schedule Today/Week/date controls and synthetic event create/edit/delete, and Settings theme selection. It was not a complete journey suite. ARTEMIS MCP tools were not exposed in Codex; the local ARTEMIS doctor found the emulator and MCP host but task execution was blocked by a missing Multimodal LLM API key. There are no ARTEMIS trace IDs. A sampled `AndroidRuntime:E` / `flutter:E` logcat filter returned no entries. These facts do not establish physical-device acceptance or security authorization.

## Historical installed-session capture (pre-final candidate)

- `emulator-live-current.png` / `.xml` — empty Notes landing with one shell `New note` action and the visible create-menu affordance; captured 2026-11-05 from an installed pre-final debug session. Later app and Settings edits were made after this capture. It is historical; see the final-source captures above.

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
- No private content was created for this capture set. Locked-content redaction and authorization remain covered only by source/host tests; device security acceptance is not verified.
