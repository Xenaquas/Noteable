# NoteHaven V1 — Authoritative Action Inventory

**Document Version:** 1.0.0
**Audit Baseline:** Commit `fe78eb3` / Correction B3
**Auditor:** Antigravity
**Date:** October 24, 2026
**Reference Specification:** `docs/design/NOTEHAVEN_V1_INTERACTION_SPEC.md`
**Reference Audit:** `docs/reviews/NOTEHAVEN_V1_CODEX_FIVE_CYCLE_AUDIT.md`

---

## 1. Action Inventory Register

Classifications used:
- **IMPLEMENTED — SOURCE VERIFIED**: Implemented in production code with verified handler and service logic.
- **HOST TESTED**: Covered by automated Flutter widget/unit tests in the 287-test host suite.
- **ANDROID TESTED**: Verified on real or emulated Android runtime (via native inspection XML / screencap).
- **PARTIALLY FUNCTIONAL**: Handler exists, but flow is constrained, partially available, or split across screens.
- **DEFERRED**: Formally deferred for a future development cycle; affordance is non-actionable or omitted.
- **BROKEN**: Handler exists but fails or deadlocks in practice.
- **NOT VERIFIED**: Code exists but lacks execution proof in the audited artifacts.

| Screen | Action | Source Widget / File | Handler | Required Permission | Downstream Service / Repository | Functional Result | Verification | V1 Status | Gap / Notes |
|---|---|---|---|---|---|---|---|---|---|
| **Home (Landing)** | Primary Capture (New note) | `FloatingActionButton.extended` in `home_screen.dart` | `_openEditor()` (guarded by `_openingEditor`) | None | Pushes `NoteEditorScreen` | Opens blank note editor with title autofocus | `test/notehaven_navigation_resilience_test.dart` | **HOST TESTED** / **ANDROID TESTED** | None. Single tap opens editor in $<180\text{ ms}$. |
| **Home (Landing)** | Primary Capture (New task) | `FloatingActionButton.extended` in `home_screen.dart` (Tab 2) | `_openTaskEditor()` (guarded by `_openingTask`) | None | Pushes `TaskEditorScreen` | Opens blank task editor | `test/phase4_task_editor_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Exposed when Tasks tab is active. |
| **Home (Landing)** | Primary Capture (New schedule) | `FloatingActionButton.extended` in `home_screen.dart` (Tab 3) | `_createSchedule()` (guarded by `_openingSchedule`) | None | `QuickAddScheduleSheet` -> `ScheduleRepository` | Opens schedule creation bottom sheet | `test/notehaven_navigation_resilience_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Exposed when Schedule tab is active. |
| **Home (Landing)** | Secondary Creation Options | `FloatingActionButton.small` (`expand_less`) in `home_screen.dart` | `_showCreationOptions()` | None | Modal bottom sheet with ActionChips | Displays Text note, Task, Schedule event chips | `test/notehaven_navigation_resilience_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Labeled chips dismiss sheet and route to editor. |
| **Home (Landing)** | Toggle Grid / List View | `IconButton` in AppBar in `home_screen.dart` | `vm.toggleViewMode()` | None | `HomeViewModel` -> `SharedPreferences` | Alternates between 1-col list and 2-col masonry grid | `test/notehaven_discovery_test.dart` | **HOST TESTED** | View mode persists across restarts via prefs. |
| **Home (Landing)** | Search Notes | `TextButton.icon` in AppBar in `home_screen.dart` | `Navigator.push(MaterialPageRoute(SearchScreen))` | None | Pushes `SearchScreen` | Opens search view with 300ms query debounce | `test/phase5_search_test.dart`, `test/notehaven_discovery_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Redacts locked notes (`Unlock to view content`). |
| **Home (Landing)** | Open Private Vault | Navigation Drawer / Rail `Private notes` in `home_screen.dart` | `_openPrivateNotes()` | Biometric / PIN | `VaultSession.ensureUnlocked()` -> `LockedNotesPage` | Prompts challenge; shows unlocked notes | `test/notehaven_navigation_resilience_test.dart`, `test/security_hardening_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Strict PIN/biometric challenge fails closed. |
| **Home (Landing)** | Long-Press Note Menu | `NoteCard.onLongPress` -> `_showNoteMenu` in `home_screen.dart` | Modal sheet with Pin, Share, Lock, Delete | Biometrics for Lock/Delete if note locked | `NoteRepository`, `Share`, `LockService` | Contextual action sheet for selected note | `test/home_vm_test.dart`, `test/note_share_archive_test.dart` | **HOST TESTED** | Delete has confirmation; Share generates PDF/ZIP. |
| **Home (Landing)** | Delete Note with Undo | Note card swipe / Long-press menu in `home_screen.dart` | `_deleteNoteWithUndo()` | Lock auth if note locked | `NoteRepository.deleteNote()` | Deletes note; displays SnackBar with Undo action | `test/note_repository_test.dart` | **HOST TESTED** | Undo restores note and attachment records. |
| **Home (Landing)** | Share as PDF / ZIP | Long-press menu -> `_shareNoteOptions` in `home_screen.dart` | `_shareNoteAsPdf()` / `_shareNoteAsZip()` | Lock auth if note locked | `NoteShareArchive`, `Share.shareXFiles()` | Compiles PDF or encrypted ZIP and opens share intent | `test/note_share_archive_test.dart` | **HOST TESTED** | PDF/ZIP share is functional at Home/Preview levels. |
| **Home (Landing)** | Drawer Tab Switching | `_AppDrawer` in `home_screen.dart` | `_handleNav()` | None | `_tabController.animateTo(index)` | Switches between All, Notes, Tasks, Schedule | `test/notehaven_navigation_resilience_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Dead `/history` removed; Settings & Vault functional. |
| **Home (Landing)** | Tablet Navigation Rail | `_NavigationRailShell` in `home_screen.dart` | `_handleNav()` | None | `_tabController` or route push | Switches tabs (0..3) or pushes Settings/Vault | `test/notehaven_navigation_resilience_test.dart` | **HOST TESTED** | Selection syncs with tabs; width $\ge 900\text{ dp}$. |
| **Note Editor** | Back Navigation | `IconButton` (`arrow_back`) in `note_editor_screen.dart` | `Navigator.maybePop()` -> `_confirmExit()` | None | `_flushPendingEdits()` -> `NoteRepository` | Flushes debounce; pops route cleanly | `test/note_editor_autosave_test.dart`, `test/note_editor_save_order_test.dart` | **HOST TESTED** / **ANDROID TESTED** | B1 fixed: blank/unchanged note pops without dialog. |
| **Note Editor** | Pin Note | `IconButton` (`push_pin`) in `note_editor_screen.dart` | `_togglePin()` | None | `_isPinned = !_isPinned; _handleEdited();` | Toggles pinned state in draft; persisted on save | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Tooltip updates between 'Pin note' and 'Unpin note'. |
| **Note Editor** | Protect / Lock Note | `IconButton` (`lock_outline`) in `note_editor_screen.dart` | `_toggleLock()` | Biometric / PIN | `LockService.authorizeNote(changeLock)` | Prompts challenge; marks note locked in SQLite | `test/security_hardening_test.dart` | **HOST TESTED** | Prevents unauthenticated lock tampering. |
| **Note Editor** | Manual Save | `IconButton` (`check`) in `note_editor_screen.dart` | `_save(fromAuto: false)` | None | `_performSave()` -> `NoteRepository.upsertNote()` | Flushes editor delta; updates save badge to 'Saved' | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Distinct from automatic debounced autosave. |
| **Note Editor** | Save Feedback Badge | `_buildSaveBadge()` in `note_editor_screen.dart` | Reactive UI state listener | None | N/A | Displays `Saving...`, `Saved`, or `Unsaved changes` | `test/note_editor_autosave_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Real-time state feedback. |
| **Note Editor** | Note Options Sheet | `IconButton` (`more_vert`) in `note_editor_screen.dart` | `_showNoteOptions()` | None | Modal bottom sheet | Displays Save, Change category, and Lock options | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Verified subset; Reminder/Share on Preview/Home. |
| **Note Editor** | Change Category | Note Options -> `Change category` in `note_editor_screen.dart` | Sub-sheet selecting category | None | Sets `_selectedCategory`; marks draft dirty | Sets category to `Personal`, `Work`, or `Ideas` | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Enforces 3-category taxonomy. |
| **Note Editor** | Insert Sheet Trigger | Trailing `+` button in bottom bar in `note_editor_screen.dart` | `_showAttachmentSourceSheet()` | None | Modal bottom sheet with attachment choices | Displays Files, Photo, Video, Capture photo | `test/notehaven_editor_ux_test.dart`, `test/notehaven_sheet_accessibility_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Non-actionable audio tile marked unavailable. |
| **Insert Sheet** | Add Files | `ListTile` (`Files`) in `_showAttachmentSourceSheet` | `_pickAttachments()` | Storage / file access | `FilePicker.platform.pickFiles()` | Copies file to app documents; creates attachment record | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** / **ANDROID TESTED** | Supports PDF, docs, txt, zip. |
| **Insert Sheet** | Photo from Gallery | `ListTile` (`Photo from gallery`) in `_showAttachmentSourceSheet` | `_pickImage(fromCamera: false)` | Media image access | `ImagePicker.pickImage(source: gallery)` | Stages photo; adds image attachment chip | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Validated image attachment rendering. |
| **Insert Sheet** | Video from Gallery | `ListTile` (`Video from gallery`) in `_showAttachmentSourceSheet` | `_pickVideo()` | Media video access | `ImagePicker.pickVideo(source: gallery)` | Stages video; adds video attachment chip | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Validated video attachment rendering. |
| **Insert Sheet** | Capture Photo | `ListTile` (`Capture photo`) in `_showAttachmentSourceSheet` | `_pickImage(fromCamera: true)` | Camera | `ImagePicker.pickImage(source: camera)` | Launches camera; attaches captured photo | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Validated camera capture integration. |
| **Insert Sheet** | Record Audio Memo | `ListTile` (`Audio recording unavailable`) in `_showAttachmentSourceSheet` | Static disabled tile (`onTap: null`) | Microphone (when enabled) | `_recordAudioFlow()` (dormant) | Explicitly non-actionable; deferred for V1 | `test/notehaven_editor_ux_test.dart`, `test/notehaven_sheet_accessibility_test.dart` | **DEFERRED** | Unfinished audio deferred to dedicated milestone. |
| **Insert Sheet** | Insert Checklist Block | Omitted from Insert Sheet | N/A | None | Quill editor checklist attribute | Checklist formatting available via Quill toolbar | `test/notehaven_editor_ux_test.dart` | **DEFERRED** | Standalone Insert sheet action deferred. |
| **Note Editor** | Extended Quill Toolbar | `more_horiz` in bottom toolbar in `note_editor_screen.dart` | `_showMoreToolbar()` | None | `DraggableScrollableSheet` with `QuillSimpleToolbar` | Exposes font size, quote, bullet, code, alignment | `test/notehaven_editor_ux_test.dart` | **HOST TESTED** | Rich text formatting controls. |
| **Note Preview** | Set Reminder | `_setReminder` in `note_preview_screen.dart` | DateTime picker -> `ReminderRepository` | Alarms & notifications | `ReminderRepository.upsertReminder()` | Schedules notification for note | `test/reminder_repository_test.dart` | **HOST TESTED** | Operational on Note Preview screen. |
| **Note Preview** | Share as PDF | `_shareNoteAsPdf` in `note_preview_screen.dart` | `Share.shareXFiles()` | Lock auth if note locked | Generates PDF document | Invokes system share sheet with PDF | `test/note_share_archive_test.dart` | **HOST TESTED** | Operational on Note Preview screen. |

---

## 2. Planned But Not Yet Implemented

This section clearly separates approved V1 requirements from optional future enhancements and explicitly deferred capabilities.

### 2.1 Approved V1 Requirements Not Yet Delivered
*All primary V1 core requirements (Notes-first landing, search with locked redaction, rich-text editor, attachment staging, PIN/biometric vault, encrypted backup archive, and responsive layouts across 6 viewports) have been delivered and verified.*

### 2.2 Explicitly Deferred Capabilities
1. **Audio Voice Memo Recording:**
   - *Status:* **DEFERRED**.
   - *Rationale:* Incomplete recorder readiness lifecycle, background interruption handling, microphone permission UX, durable attachment storage, and playback controls require a dedicated, end-to-end audio milestone on physical Android devices.
   - *Current Affordance:* Non-actionable tile explicitly labeled `"Audio recording unavailable"` (`subtitle: "Unavailable in this preview"`, `onTap: null`). Does not request microphone permissions or mislead users. Dormant helper routines preserved in source.
2. **Standalone Checklist Block Insertion:**
   - *Status:* **DEFERRED** from Insert bottom sheet.
   - *Rationale:* Checklist formatting is already provided natively by Quill toolbar list styling (`QuillSimpleToolbarConfig(showListBullets: true, showListNumbers: true)`). A separate custom checklist block in the Insert sheet was deferred to avoid delta serialization conflicts.
3. **Editor-Level Contextual Actions (Find in Note, Make a Copy):**
   - *Status:* **DEFERRED**.
   - *Rationale:* Neither in-editor text search nor note cloning was implemented in the initial editor widget. Text searching is handled globally via `SearchScreen`; duplication is scheduled for V1.1.
4. **Editor-Level Delete Note:**
   - *Status:* **DEFERRED** inside `_showNoteOptions()`.
   - *Rationale:* Delete with undo and confirmation is fully functional at the Home list level (`_showNoteMenu` and swipe-to-delete). Adding a redundant delete button inside the active editor sheet without a unified draft-rollback model was deferred.

### 2.3 Optional Future V1.x Backlog Features
1. **Biometric Vault Inactivity Timer Customization:** Allow user to customize auto-lock duration (currently fixed at 5 minutes).
2. **Tag Taxonomy Management:** User-defined tags alongside fixed categories (`Personal`, `Work`, `Ideas`).
3. **Draft Revision History:** Local rollback across historical edits for a note.
4. **In-Note Full-Text Find & Replace:** In-editor highlight matching within Quill document spans.

---

## 3. Truthful Security Language Register

The following guidelines govern all customer-facing documentation, Stitch prototypes, and UI copy:

| Topic | Disallowed / Misleading Claim | Approved Truthful Representation | Technical Reality |
|---|---|---|---|
| **On-Device Storage** | "Everything is encrypted on-device" | "Notes are stored locally on this device" | Standard SQLite / Drift local database; unencrypted at rest |
| **Private Vault** | "Biometrics directly encrypt the database" | "Lock private notes with your PIN or biometrics" | Database rows are marked `is_locked = 1`; UI redacts content and enforces auth challenge |
| **Screen Protection** | "End-to-end encrypted screen streaming" | "Screen protected against captures via Android FLAG_SECURE" | Window-level Android `FLAG_SECURE` blocks OS screenshots & app switcher previews |
| **Backup Files** | "Cloud synchronization active" | "Encrypted Workspace Backup (.zip)" | AES-256-GCM encrypted portable ZIP archive created on-demand for manual export/import |
| **Stitch Screen 10** | Any claim of hardware-encrypted SQLite | Update copy to: "Notes are stored locally on this device. Lock private notes with your PIN or biometrics." | Screen `projects/16546446983880634630/screens/f68de975c4834d308f8eeeccebd187d9` |

---
*End of NoteHaven V1 Authoritative Action Inventory.*
