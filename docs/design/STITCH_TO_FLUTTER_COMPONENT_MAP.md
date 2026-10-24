# NoteHaven — Stitch to Flutter Component & Screen Mapping

**Document Version:** 1.0.0
**Mapping Date:** October 23, 2026
**Audited Baseline:** Commit `c18f6cb` (branch `codex/notehaven-v1-ux`)
**Stitch Project:** `projects/16546446983880634630`

---

## 1. Executive Summary

This document establishes the verified bidirectional mapping between Google Stitch design prototypes and the actual production Flutter codebase.

Addressing historical review finding C1 (which noted incorrect `lib/features/...` path citations), all paths in this mapping reflect the verified `lib/presentation/...` and `lib/core/...` directory structures.

---

## 2. Screen-Level Mapping Matrix

| Stitch Screen # | Stitch Resource Name | Stitch Title | Flutter Screen Widget | Real Source Path | Backing State / ViewModel |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **01** | `projects/16546446983880634630/screens/06c6215d6fa348b49505731283ee0be4` | `NoteHaven - Notes Landing` | `HomeScreen` (with `_NotesPane`) | [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L624) | `HomeViewModel` (`homeVmProvider`) |
| **02** | `projects/16546446983880634630/screens/8d05da849d3340a99fca4e534b1c94cc` | `NoteHaven - Search & Filtering` | `SearchScreen` | [search_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/search/search_screen.dart) | `SearchViewModel` (`searchVmProvider`) |
| **03** | `projects/16546446983880634630/screens/36bd1b3cb1064e0ba82fa0896fc15945` | `NoteHaven - Note Editor Exploration` | `NoteEditorScreen` | [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart) | `NoteEditorViewModel` (`noteEditorVmProvider`) |
| **04** | `projects/16546446983880634630/screens/2d9d8c5f38b7474197f0a8b1a96de15e` | `NoteHaven - Insert Bottom Sheet` | `_showAttachmentSourceSheet` | [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart#L595) | `AttachmentService` (`attachmentServiceProvider`) |
| **05** | `projects/16546446983880634630/screens/896924b4c65249aeb8802c963f98fab6` | `NoteHaven - Note Options Bottom Sheet` | `_showNoteOptions` | [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart#L1272) | `NoteAuthorizationService` / `NoteRepository` |
| **06** | `projects/16546446983880634630/screens/ef6af2a1e10040d4be37aa2e2e2c382f` | `NoteHaven - Creation FAB Expanded State` | `_showCreationOptions` / `_buildFab` | [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L426) | `HomeScreenState` |
| **07** | `projects/16546446983880634630/screens/5f1c44880b1c4646a9c17dbc0fa031ce` | `NoteHaven - Navigation Drawer` | `_AppDrawer` | [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L2939) | `HomeScreenState` (`_handleNav`) |
| **08** | `projects/16546446983880634630/screens/32ee92622aa34102942ef4ba332ab144` | `NoteHaven - Note Editor (Keyboard Active)` | `NoteEditorScreen` (typing mode) | [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart) | `NoteEditorViewModel` (`noteEditorVmProvider`) |
| **09** | `projects/16546446983880634630/screens/7f5e4c03ce2b4e04a13377ffce93b591` | `NoteHaven - Notes Landing (Dark Theme)` | `HomeScreen` (dark theme) | [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart) | `HomeViewModel` / `ThemeNotifier` |
| **10** | `projects/16546446983880634630/screens/f68de975c4834d308f8eeeccebd187d9` | `NoteHaven - Notes Landing (Empty State)` | `_NotesPane` (empty state) | [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L680) | `HomeViewModel` (`state.notes.isEmpty`) |

---

## 3. Component-Level Mapping Register

| Component Symbol | Stitch Design Representation | Flutter Implementation Widget | Flutter Source Location | Key Visual Properties |
| :--- | :--- | :--- | :--- | :--- |
| **NoteCard (Grid)** | 18dp rounded card with category pill, snippet, and attachments | `NoteCard` | [note_card.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/widgets/note_card.dart) | `BorderRadius.circular(18)`, 14dp padding, `outlineVariant @0.35` border |
| **NoteCard (List)** | 16dp rounded card with horizontal badge chips | `NoteCard` | [note_card.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/widgets/note_card.dart) | `BorderRadius.circular(16)`, vertical attachment column layout |
| **Top TabBar** | 4 tabs with active indicator on Notes | `TabBar` with `TabController` | [home_screen.dart:450](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L450) | Slim sub-header, 4 tabs: `All`, `Notes`, `Tasks`, `Schedule` |
| **Extended FAB** | Deep pine teal pill with `+ New note` | `FloatingActionButton.extended` | [home_screen.dart:426](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L426) | 16dp radius, `heroTag: 'primary-create'`, adapts to circular on compact widths |
| **Search Input Bar** | Inset rounded-full search container | `SearchScreen` AppBar / `_SearchHeader` | [search_screen.dart:82](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/search/search_screen.dart#L82) | Leading `arrow_back`, trailing `close` and `tune`, debounced stream |
| **Category Chips** | Supported categories row (`Personal`, `Work`, `Ideas`) | `FilterChip` / `_CategoryChip` | [note_card.dart:124](file:///A:/Android%20Flutter/digital_memory/lib/presentation/widgets/note_card.dart#L124) | 8dp radius, `primaryContainer` fill when active, `outlineVariant` when idle |
| **Bottom Quill Toolbar** | Docked bottom bar with format & insert buttons | `_BottomToolbar` | [note_editor_screen.dart:1786](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart#L1786) | Sits in `SafeArea` above soft keyboard; houses formatting and attachment triggers |
| **Locked Note Card** | Card with lock icon and biometric prompt | `_LockedCard` in `NoteCard` | [note_card.dart:280](file:///A:/Android%20Flutter/digital_memory/lib/presentation/widgets/note_card.dart#L280) | Redacts all plaintext title/body until biometric unlock |

---

## 4. Verification & Fidelity Invariants

1. **Architecture Fidelity:** No parallel `features/` or unapproved abstractions were created. All UI improvements directly enhance the canonical `presentation/` widgets.
2. **Category Taxonomy Enforcement:** Only the three source-verified categories (`Personal`, `Work`, `Ideas` from `app_constants.dart:10–13`) are rendered in both Stitch designs and Flutter filter bars.
3. **Hardware Window Invariant:** Screen recordings and screenshots remain protected under `FLAG_SECURE` (`MainActivity.kt:30`).

---
*End of Stitch to Flutter Component & Screen Mapping.*
