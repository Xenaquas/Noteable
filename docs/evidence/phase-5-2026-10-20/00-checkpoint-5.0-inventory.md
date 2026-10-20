# Checkpoint 5.0 — Full UI & Workflow Inventory & Finding-to-Test Matrix

Date: 2026-10-20
Author: Principal Flutter & Android QA Engineer (Antigravity)
Branch: `phase-5/functional-completeness-and-qa`

## 1. Action Inventory & Classification

| Screen / Component | Visible Action / Feature | Entry Point | Controller / State | Service / Repository | Persistence Effect | Error Handling | Classification | Finding / Defect ID |
|---|---|---|---|---|---|---|---|---|
| `HomeScreen` | New note | SpeedDial child | `_openEditor()` | `NoteRepository` | Creates note row in `second_brain.db` | Inline dialog / snackbar | **Fully working** | None |
| `HomeScreen` | New task | SpeedDial child | `_openTaskEditor()` | `TaskRepository` | Creates task & subtasks in `second_brain_drift.db` | Concurrency & hydration guards | **Fully working** | P4-01 (closed) |
| `HomeScreen` | New schedule | SpeedDial child | `onTap` shows SnackBar | None | None | None | **Misleading placeholder** | **F11-A** ("Schedule coming soon") |
| `ScheduleTab` | Empty day state | Day with 0 events | None | None | None | None | **Broken / Inaccessible** | **F11-B** (No create action on empty day) |
| `ScheduleTab` | Create event (gestures) | Timeline tap / long-press | `_showQuickAddSheet` | `ScheduleRepository.upsertSchedule` | Inserts row in `schedules` table | Validates duration/allDay | **Partially working** | Needs non-gesture discoverability |
| `ScheduleTab` | View event details | Timeline block tap | `_showDetails` | `ScheduleRepository` | Reads `schedules` row | Null checks | **Partially working** | View only; no edit/delete |
| `ScheduleTab` | Edit existing event | `_showDetails` modal | None | `ScheduleRepository.upsertSchedule` | Updates `schedules` row by ID | Time boundary validation | **Broken / Missing** | **F11-C** (No edit button or form) |
| `ScheduleTab` | Delete existing event | `_showDetails` modal | None | `ScheduleRepository.deleteSchedule` | Deletes row from `schedules` | Confirmation dialog | **Broken / Missing** | **F11-D** (No delete action) |
| `ScheduleTab` | Day / Week refresh | Navigation / modification | `_loadWeek` | `ScheduleRepository.betweenUtc` | Queries updated ranges | State mounted check | **Fully working** | Refreshes on load |
| `ScheduleTab` | Linked note preview | Event details modal | `Navigator.push` | `NoteRepository` | Reads note row | Auth checks for locked notes | **Fully working** | Redaction intact |
| `SearchScreen` | Query input | Top `TextField` | `onChanged: vm.onQueryChanged` | `SearchViewModel` | Searches notes & tasks | Debounced async | **Partially working** | **F14-A** (No TextEditingController) |
| `SearchScreen` | Clear query button | Suffix icon button | `vm.onQueryChanged('')` | `SearchViewModel` | Clears query string | None | **Broken** | **F14-B** (Clears state, leaves input text) |
| `SearchScreen` | Async search execution | `searchNow()` | `SearchViewModel` | `NoteRepository`, `TaskRepository` | In-memory filtered list | Try/catch | **Broken / Race Condition** | **F14-C** (No generation token; race A vs B) |
| `SearchScreen` | Locked note exclusion | `searchNow()` | Filter `!n.isLocked` | `NoteRepository` | None | None | **Fully working** | Protected content excluded |
| `SettingsScreen` | Auto Backup | Settings list tile | `_showSnack` | None | None | None | **Misleading placeholder** | **F13-A** (States unavailable) |
| `SettingsScreen` | Voice selection | Settings list tile | `_showVoiceSheet` | Local state `_voice` | None | None | **Misleading placeholder** | **F13-B** (Fake TTS voices) |
| `SettingsScreen` | Check for Updates | Settings list tile | `_showSnack('You are up to date')` | None | None | None | **Misleading placeholder** | **F13-C** (Fake success message) |
| `SettingsScreen` | Rate on Play Store | Settings list tile | `_showSnack('Opening store soon')` | None | None | None | **Misleading placeholder** | **F13-D** (Placeholder snackbar) |
| `SettingsScreen` | Logout | Top action button | `_showSnack('Logged out')` | None | None | None | **Misleading placeholder** | **F13-E** (Fictitious account logout) |
| `SettingsScreen` | App Version | About tile | Hardcoded string | None | Static Text | None | **Misleading placeholder** | **F13-F** (Hardcoded 1.0.0 Phase 3) |
| `SettingsScreen` | Encrypted Backup | Backup action tile | `BackupService.exportBackup` | `BackupService`, `WorkspaceAccess` | Writes encrypted `.nblbackup` file | File picker & passphrase validation | **Fully working** | Phase 3 verified |
| `SettingsScreen` | Encrypted Restore | Restore action tile | `WorkspaceRestore.restore` | `WorkspaceRestore` | Restores SQLite & media | SHA-256 & journal compensation | **Fully working** | Phase 3 verified |
| `SettingsScreen` | Theme selection | Radio list sheet | `AppSettingsViewModel` | `SharedPreferences` | Persists theme mode | None | **Fully working** | Survives relaunch |
| `ScheduleTab` | Focus card layout | Timeline block | `_BlockContent` | None | Layout rendering | Responsive LayoutBuilder | **Partially working** | **F18** (Check overflow at 1.8x/2.0x scale) |

---

## 2. Actionable Finding-to-Test Matrix

| Finding ID | Checkpoint | Defect Description | Required Test | Test File |
|---|---|---|---|---|
| **F11-A** | 5.1 | SpeedDial "New schedule" shows placeholder SnackBar | S01: SpeedDial "New schedule" opens event creation | `test/phase5_schedule_test.dart` |
| **F11-B** | 5.1 | Empty schedule has no discoverable create event button | S01: Empty schedule displays "Add Event" button | `test/phase5_schedule_test.dart` |
| **F11-C** | 5.1 | Event details has no Edit action to update title/time/location | S03: Edit event updates persisted fields and refreshes | `test/phase5_schedule_test.dart` |
| **F11-D** | 5.1 | Event details has no Delete action with confirmation | S04: Delete event prompts confirmation and deletes row | `test/phase5_schedule_test.dart` |
| **F11-E** | 5.1 | Rapid submit on event form can create duplicates | S09: Rapid submit guards prevent duplicate inserts | `test/phase5_schedule_test.dart` |
| **F11-F** | 5.1 | Invalid time boundaries (end before start) unhandled | S10: End time before start time displays error feedback | `test/phase5_schedule_test.dart` |
| **F14-A** | 5.2 | Search TextField lacks controlled TextEditingController | Query and input field strictly synchronized | `test/phase5_search_test.dart` |
| **F14-B** | 5.2 | Tapping clear icon clears query but leaves visible text | Clear button clears both query state and input text | `test/phase5_search_test.dart` |
| **F14-C** | 5.2 | Slow search A overwrites newer search B or cleared results | Generation token discards out-of-order responses | `test/phase5_search_test.dart` |
| **F13-A** | 5.3 | Fake "Logged out" button in offline app | Remove fictitious logout button | `test/phase5_settings_test.dart` |
| **F13-B** | 5.3 | Fake "You are up to date" update check | Remove or accurately disable update check | `test/phase5_settings_test.dart` |
| **F13-C** | 5.3 | Fake "Rate on Play Store" with dummy SnackBar | Disable or link to actual store if configured | `test/phase5_settings_test.dart` |
| **F13-D** | 5.3 | Fake voice selector with unfunctional TTS options | Remove or disable nonfunctional voice sheet | `test/phase5_settings_test.dart` |
| **F13-E** | 5.3 | Hardcoded Phase 3 version string | Load actual package metadata via `package_info_plus` | `test/phase5_settings_test.dart` |
| **F18** | 5.4 | RenderFlex overflow on small screens / large text | Verify no overflow across 5 viewports & 1.8x/2.0x scales | `test/responsive_routes_test.dart` |
