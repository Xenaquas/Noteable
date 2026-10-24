# NoteHaven — V1 Notes-First Interaction Specification

**Document Version:** 1.0.0
**Specification Date:** October 23, 2026
**Audited Baseline:** Commit `c18f6cb` (branch `codex/notehaven-v1-ux`)
**Design Reference:** Google Stitch Project `projects/16546446983880634630`

---

## 1. Notes-First Interaction Model

The interaction model transitions NoteHaven from a generalized executive dashboard to a **notes-first knowledge hub**, while keeping task and schedule workflows intact.

```mermaid
flowchart TD
    AppLaunch["App Launch (Default: Notes Tab)"] --> NotesStream["Notes Stream\n(Pinned Cards + Recent Notes)"]

    NotesStream --> SingleTapFAB["Tap 'New note' Extended FAB\n(1 Tap)"]
    SingleTapFAB --> BlankEditor["Blank Note Editor Canvas\n(Keyboard Opens, Auto-Focus Title)"]

    NotesStream --> SwipeTabBar["Swipe Top TabBar"]
    SwipeTabBar --> AllTab["All Dashboard (Metrics & Tasks)"]
    SwipeTabBar --> TasksTab["Tasks Checklist"]
    SwipeTabBar --> ScheduleTab["Schedule Timeline"]

    NotesStream --> TapSearch["Tap Search Bar"]
    TapSearch --> SearchView["Live Search with Category Chips\n(Safe Redacted Private Cards)"]
```

### 1.1 Primary Landing Behavior
- **Default Tab Index:** In [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart), `HomeScreen(initialTabIndex: 1)` sets `Notes` as the primary landing destination upon launch.
- **Top TabBar Structure:** Four top tabs (`All`, `Notes`, `Tasks`, `Schedule`) remain visible and horizontally swipeable.
- **Drawer Integration:** Drawer navigation items (`Notes`, `Tasks`, `Schedule`) animate `_tabController` directly to the corresponding index, eliminating dead no-op clicks.
- **Wide-Screen Adaptation:** On displays $\ge 900\text{ dp}$, `NavigationRail` synchronizes its `selectedIndex` dynamically with `_tabController.index`.

---

## 2. Note Creation Velocity & Smart FAB

The core product rule states: **Ordinary text capture must remain a one-tap action.**

### 2.1 Default State (One-Tap Blank Note)
- An Extended Floating Action Button is anchored at the bottom-right:
  - Icon: `note_add_outlined` (or `task_alt` on Tasks tab, `event_outlined` on Schedule tab).
  - Label: `New note` (`LabelLarge` weight 600).
  - Tap Behavior: Immediately pushes `NoteEditorScreen` with no intermediate dialogs or delay. Keyboard automatically gains focus.
- **Double-Tap Guard:** Guarded by `_openingEditor` boolean flag in `HomeScreen` to prevent duplicate route pushes during rapid tapping.

### 2.2 Responsive FAB Compaction
- On ultra-compact mobile viewports ($\text{width} < 420\text{ dp}$) when system text scaling is enlarged ($> 1.5\times$), the button adapts into a standard 56dp circular FAB (`Icon(Icons.add)`) with tooltip `New note` to prevent horizontal text overflow.

### 2.3 Explicit Creation Choices (Speed Dial)
- Tapping the secondary expansion control opens the labeled speed dial:
  - `Text note` $\rightarrow$ Blank note editor.
  - `Checklist` $\rightarrow$ Note editor with interactive checklist pre-initialized.
  - `New task` $\rightarrow$ Opens `TaskEditorScreen`.
  - `Schedule event` $\rightarrow$ Opens `QuickAddEventModal`.
- Tap anywhere on the calm backdrop scrim (`rgba(0,0,0,0.38)`) dismisses the menu cleanly.

---

## 3. Note Editor Architecture & Bottom Quill Toolbar

```
+------------------------------------------------+
| [<-]  (v) Saved               [P]   [L]   [:]  |  <-- Top Bar (Back, Status, Pin, Lock, More)
+------------------------------------------------+
|                                                |
|  Meeting Notes & Architectural Invariants      |  <-- Large Borderless Title (24sp)
|                                                |
|  Local-first architecture ensures low latency  |
|  and total data privacy. Notes are saved in    |  <-- Rich Text Body (16sp)
|  Drift SQLite with optimistic sync.            |
|                                                |
|  [x] Hardware window masking FLAG_SECURE       |
|  [ ] Biometric challenge on unlock             |
|                                                |
+------------------------------------------------+
|  [+]  [ B ] [ I ] [ H ] [ = ] [ x ]     [...]  |  <-- Docked Bottom Quill Toolbar
+------------------------------------------------+
```

### 3.1 Top Action Hierarchy
- **Leading:** `arrow_back` (persists all changes and pops route).
- **Center-Left:** Save status badge (`Saving...`, `Saved`, `Unsaved`, `Save failed`).
- **Trailing:**
  - `push_pin`: Toggles note pinned state.
  - `lock_outline`: Toggles note privacy lock (prompts for PIN/biometrics).
  - `more_vert`: Opens the Note Options bottom sheet.

### 3.2 Writing Canvas
- **Title Input:** Borderless `TextField` with `textCapitalization: TextCapitalization.sentences`, `maxLines: null`, 24sp bold font.
- **Body Canvas:** `FlutterQuill` editor with generous 16dp horizontal padding.
- **Autosave Debounce:** Auto-saves to local SQLite repository 2000 ms after the last keystroke, with immediate flush on back navigation.

### 3.3 Bottom Toolbar Ergonomics
- Positioned strictly above the soft keyboard using `SafeArea` and `viewInsets`.
- Houses rapid formatting controls (Bold, Italic, Header, Bullet list, Checklist) without occupying top screen real estate.
- Trailing `+` button opens the **Insert Bottom Sheet**.
- Trailing `more_horiz` opens the extended formatting options.

---

## 4. Contextual Bottom Sheets

### 4.1 Insert Bottom Sheet (`SCREEN 04`)
Opened via the `+` button in the editor bottom bar. Modal sheet with 28dp top corner radius and drag handle:
1. `Files` (`insert_drive_file_outlined`) $\rightarrow$ Opens system file picker for documents/PDFs/zips. [**IMPLEMENTED — SOURCE VERIFIED**]
2. `Photo from gallery` (`photo_outlined`) $\rightarrow$ Opens gallery photo picker. [**IMPLEMENTED — SOURCE VERIFIED**]
3. `Video from gallery` (`videocam_outlined`) $\rightarrow$ Opens gallery video picker. [**IMPLEMENTED — SOURCE VERIFIED**]
4. `Capture photo` (`camera_alt_outlined`) $\rightarrow$ Launches system camera. [**IMPLEMENTED — SOURCE VERIFIED**]
5. `Record audio` (`mic_none_outlined`) $\rightarrow$ Voice memo recording. [**DEFERRED FOR V1** — Formally deferred to dedicated audio milestone; tile is explicitly non-actionable (`onTap: null`) and labeled unavailable in V1].
6. `Checklist block` (`checklist`) $\rightarrow$ Standalone checkbox block insertion. [**DEFERRED FOR V1** — Native Quill toolbar provides standard list bullet/numbering].
- **Negative Invariant:** Drawing/sketching is excluded as it is not implemented.

### 4.2 Note Options Bottom Sheet (`SCREEN 05`)
Opened via `more_vert` in the top bar. Four distinct visual sections in the target design; implemented V1 scope separated as follows:
1. **Metadata Header:** Truncated note title, last modified timestamp. [**IMPLEMENTED — SOURCE VERIFIED**]
2. **Editor Management Actions:**
   - `Save`: Manual flush and save of current note draft. [**IMPLEMENTED — SOURCE VERIFIED**]
   - `Change category`: Modal selector for `Personal`, `Work`, `Ideas`. [**IMPLEMENTED — SOURCE VERIFIED**]
   - `Lock note`: PIN/biometric authorization challenge and lock toggle. [**IMPLEMENTED — SOURCE VERIFIED**]
3. **Contextual Actions (Available at Home / Preview Levels):**
   - `Reminder`: Set reminder alert. [**DEFERRED in editor sheet**; **IMPLEMENTED** on Note Preview screen and Tasks/Schedule].
   - `Share / Export`: Share as PDF or encrypted ZIP archive. [**DEFERRED in editor sheet**; **IMPLEMENTED** on Home note menu and Note Preview screen].
   - `Delete note`: Destructive deletion with confirmation and Undo. [**DEFERRED in editor sheet**; **IMPLEMENTED** on Home list menu and swipe-to-delete].
4. **Deferred Contextual Actions:**
   - `Find in note`: In-editor search bar overlay. [**DEFERRED FOR V1** — Global search provided via `SearchScreen`].
   - `Make a copy`: In-editor duplicate note. [**DEFERRED FOR V1**].

---

## 5. Search & Triage Experience

- **Search Entry:** Tapping the search bar on the Notes Landing pushes `SearchScreen`.
- **Query Debounce:** 300 ms debounce prevents race conditions during rapid typing. Query generation tokens invalidate stale asynchronous fetches.
- **Content Filter Chips:** Horizontal chip row filters across `All`, `Notes`, and `Tasks`. (Note categories `Personal`, `Work`, `Ideas` are assigned per-note).
- **Locked Note Redaction:** Private/locked notes appear in search results with a lock glyph and subtitle `Unlock to view content`. No note body text is ever rendered in the search results list prior to biometric authorization.

---

## 6. Hardware Privacy & Security Invariants

1. **Window-Level Screen Protection (`FLAG_SECURE`):**
   - Configured in Android's `MainActivity.kt`.
   - The OS window manager unconditionally blocks screenshots, screen recording, and recent app thumbnails for all sensitive note activities.
2. **Vault Isolation:**
   - Locked notes are filtered out of public streams and can only be accessed via the `VaultSession` biometric or 6-digit PIN challenge.
   - Notes are stored locally on-device in SQLite. Database rows for locked notes are flagged with `is_locked = 1`. Unlocked sessions are managed in-memory and relock automatically upon application backgrounding or timeout. Encrypted portable backups use AES-256-GCM containers (`BackupArchive.seal`). Database at rest is not encrypted.

---
*End of NoteHaven V1 Interaction Specification.*
