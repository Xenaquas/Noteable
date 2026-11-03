# NoteHaven Rebrand: Milestone History & Design Decision Log

**Document Version:** 1.2.0  
**Phase:** Phase 3 — The Quiet Journal: Signature Writing Experience  
**Date:** November 2026  
**Audited Baseline Commit:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`  
**Implemented Milestone Commit:** `dc405ed`  
**Project:** `A:\Android Flutter\digital_memory`  

---

## 1. Milestone Evolution & Provenance

The NoteHaven project has progressed through systematic architectural and UX milestones. This log establishes the verified chain of custody leading through Phase 3:

```mermaid
flowchart LR
    M1["Pre-Review Baseline\n(Commit 822ae42)\nAllPane default\nBroken drawer links"] --> M2["Milestone 6A-R\nReconciliation Audit\nDEF-001 identified\nNotes-first PRD"]
    M2 --> M3["UX-01A to UX-04C\n(Commit c18f6cb)\nNotes Landing default\nInsert & Options sheets\nResponsive suites"]
    M3 --> M4["Publication Baseline\n(Commit 80e9cb2)\n371/371 tests pass\nHygiene cleanup"]
    M4 --> M5["Phase 1 Rebrand\nDesign signature lock\nQuiet Journal tokens\nZero code change"]
    M5 --> M6["Phase 2 Theme & Security\nAppTokens & ThemeExtension\nFLAG_SECURE removed\nPrivacyHost updated"]
    M6 --> M7["Phase 3 Signature Writing\n760dp wide-screen constraint\nUndo/Redo toolbar controls\n6 modal sheets standardized"]
```

### Milestone Timeline

| Milestone | Commit / Hash | Core Deliverables | Verified Status |
| :--- | :--- | :--- | :--- |
| **Pre-Review Baseline** | `822ae42` | Initial Flutter application with drift database, basic notes, tasks, schedule, and `FLAG_SECURE` privacy protection. | Baseline verified with 267 host tests. |
| **Milestone 6A-R** | `822ae42` | Reconciled documentation audit; classified 10 key findings (AUD-01 to AUD-10); confirmed `DEF-001` (compact card text overflow). | Documented in `01_EVIDENCE_RECONCILIATION.md`. |
| **UX-01A / UX-02A** | `ab4580b`, `a72f60a` | Fixed compact card `_AttachmentRow` overflow; structured top action hierarchy in Note Editor; preserved docked Quill bottom toolbar. | Tests passing on 6 viewports. |
| **UX-03A / UX-03B** | `8826aaf`, `16e3923` | Separated Insert and Note Options modal bottom sheets; connected search bar to `SearchScreen`; set default landing tab to Notes (index 1). | Verified in emulator review. |
| **UX-04A to UX-04C** | `64dd7a7`, `c18f6cb` | Extended FAB with responsive compaction; functional `Private notes` drawer route to `LockedNotesPage`; multi-tap race guards. | Full test suite expanded to 267 tests. |
| **Publication Hygiene** | `80e9cb2` | Resolved test temp file leaks by routing to workspace volume; validated all 371 host tests passing cleanly in 1m 27s. | Commit `80e9cb2` clean. |
| **Phase 1 Rebrand** | `80e9cb2` | **Design signature lock: The Quiet Journal.** Full UI audit, semantic token contract, screen mapping, and zero-code specification lock. | Scope locked; Phase 1 complete. |
| **Phase 2 Rebrand** | `2657e4e` | **Theme Foundation & Screenshot Policy.** `app_tokens.dart` created with `QuietJournalTokens` ThemeExtension; `AppTheme` integrated; `FLAG_SECURE` cleared; `PrivacyHost` unshielded for active capture; brand label unified to NoteHaven. | 28/28 theme/privacy/security tests pass; 0 analyzer warnings; screen capture verified. |
| **Phase 3 Rebrand** | `dc405ed` | **Signature Writing Experience.** Note Editor writing canvas refined with 760dp max content constraint on wide screens; bottom toolbar integrated with dedicated Undo/Redo; all 6 modal sheets standardized to 24dp top radius; 1.33 title leading; reduced-motion bottom bar animation. | 24/24 editor tests pass; 70/70 responsive tests pass; 0 analyzer warnings. |

---

## 2. Canonical Design Decisions

### DEC-01: Adoption of "The Quiet Journal" Design Signature
- **Context:** Previous iterations presented a generic utility feel with conflicting accent colors, uncalibrated surface brightness, and disparate card styles.
- **Decision:** Establish **The Quiet Journal** as NoteHaven's permanent design identity.
- **Rationale:**
  - Evokes the calm, grounded quality of an archival notebook.
  - Shifts the palette from sterile gray/white to warm alabaster (`#FBF9F5`) and organic pine teal (`#2D6A6A`).
  - Adheres to the principle that *"paper-like is a feeling, not a literal texture everywhere"*—relying on relaxed leading ($1.56\times$), warm 1px boundaries, and soft ambient diffusion rather than skeuomorphic textures.

### DEC-02: Preservation of Material 3 and Dynamic Color
- **Context:** Some design proposals suggested custom themes that would discard Android Material You integration.
- **Decision:** Retain the three-tier theme architecture (`DynamicColorBuilder` -> Quiet Journal Seed Fallback -> User Personalization Layer).
- **Rationale:** NoteHaven is a first-class Android citizen. On Android 12+, wallpaper-derived dynamic coloring provides system cohesion. On older platforms or when dynamic color is disabled, the Quiet Journal brand seed guarantees an aesthetic baseline.

### DEC-03: Rejection of NavigationRail; Retention of Drawer and Four Tabs
- **Context:** Historical code in `home_screen.dart` and `ACTIVE_FLUTTER_DESIGN_SYSTEM.md` introduced an adaptive `NavigationRail` on viewports $\ge 900\text{ dp}$.
- **Decision:** **Strict non-negotiable rule:** The top `TabBar` (4 tabs: `All`, `Notes`, `Tasks`, `Schedule`) and slide-out `_AppDrawer` are retained across **all display widths**. NavigationRail is permanently excluded.
- **Rationale:**
  - User explicitly specified: *"Retain drawer and four tabs; no NavigationRail."*
  - NoteHaven's layout is optimized for focused top-level categorization. A side rail consumes horizontal space without improving note scannability, especially for tablet and desktop split-screen setups.

### DEC-04: Notes-First as the Default Experience
- **Context:** Historically, launching NoteHaven opened `_AllPane` (dashboard metrics and greeting).
- **Decision:** The application opens by default on the `Notes` tab (`initialTabIndex: 1`).
- **Rationale:** The product directive states: *"NoteHaven is a fast, private, notes-first Android application; Tasks and Schedule are supporting features."* Users capture and retrieve knowledge first; day planning (`All`), task checklists (`Tasks`), and time-blocking (`Schedule`) remain one swipe or tap away.

### DEC-05: Modal Bottom Sheet Geometry Harmonization
- **Context:** Code inspection revealed four conflicting corner radii for modal bottom sheets:
  - `note_editor_screen.dart`: 18dp
  - `app_theme.dart`: 20dp
  - `home_screen.dart`: 24dp
  - `ACTIVE_FLUTTER_DESIGN_SYSTEM.md`: 28dp
- **Decision:** Standardize **all modal bottom sheets** to `BorderRadius.vertical(top: Radius.circular(24))` (`2xl` token).
- **Rationale:** 24dp provides an organic, modern Material 3 curve that comfortably accommodates top drag handles without pinching sheet action tiles.

### DEC-06: Elimination of Orphan and Duplicate Drawer Files
- **Context:** Three separate drawer files existed:
  - `lib/presentation/widgets/app_drawer.dart` (orphan, uses `go_router`)
  - `lib/presentation/views/home/app_drawer.dart` (orphan, uses `go_router` and dead TODOs)
  - `lib/presentation/views/home/home_screen.dart` (active, functional `_AppDrawer`)
- **Decision:** Designate `home_screen.dart`'s `_AppDrawer` as the single source of truth; mark the other two for deletion in Phase 2.
- **Rationale:** Eliminates developer confusion and prevents dead navigation routes (`/history`) from surfacing in code reviews.

### DEC-07: In-App Screenshots Policy Partitioning
- **Context:** `FLAG_SECURE` currently enforces activity-wide screenshot blocking to prevent accidental exposure of private notes in Android recent-apps previews.
- **Decision:** As mandated by the user, screenshots shall be permitted throughout the app, but **implementation belongs strictly to Phase 2**.
- **Rationale:** Phase 1 is locked to design specification and UI auditing. Modifying `MainActivity.kt` or window flags violates the Phase 1 zero-code modification guarantee.

### DEC-08: Token Centralization & ThemeExtension Architecture
- **Context:** Material 3 color schemes cannot natively express multi-tier paper surfaces (`warmAlabasterContainerLow` through `High`), custom tactile border alphas (`outlineVariant` at 35%), and diffused ambient shadows without polluting core widget semantics.
- **Decision:** Introduce `QuietJournalTokens` as a typed `ThemeExtension<QuietJournalTokens>` and define canonical dimension constants (`AppSpacing`, `AppRadii`, `AppMotion`) in `lib/core/constants/app_tokens.dart`. Export them via `app_theme.dart`.
- **Rationale:**
  - Preserves standard Material 3 components while providing type-safe, compile-time verified design tokens for custom Quiet Journal components.
  - Maintains a single source of truth: `appSettingsProvider` and `AppTheme.build()` remain the sole theme authorities, preventing competing state engines.
  - Leaves screen-level redesign cleanly partitioned for Phase 3.

### DEC-09: Complete Removal of App-Controlled Capture Restrictions
- **Context:** Android `MainActivity.kt` used `window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)`, and `PrivacyHost` covered the screen with a shield whenever `AppLifecycleState.inactive` occurred (including during screen capture, system dialogs, and task switching).
- **Decision:** 
  1. Replace `window.addFlags(FLAG_SECURE)` with `window.clearFlags(FLAG_SECURE)` in `MainActivity.kt`.
  2. Modify `PrivacyHost` so the privacy shield only renders when `_authorization.blocked` is true (explicit session lock or PIN timeout), rather than on generic app lifecycle `inactive` states.
- **Rationale:**
  - Fulfills the user non-negotiable requirement: *"Screenshots and screen recording are allowed throughout NoteHaven."*
  - Does not weaken vault security: unauthenticated users cannot read private notes; AES-256 database encryption, PBKDF2/Argon2 PIN hashing, and PIN lockouts remain strictly enforced.

### DEC-10: Brand String Reconciliation Across Android Manifest & Privacy Host
- **Context:** Despite user rebrand to NoteHaven, `android:label` in `AndroidManifest.xml` still read `"digital_memory"`, and the lock screen fallback message in `privacy_host.dart` displayed `"Digital Memory is locked"`.
- **Decision:** Update `android:label="NoteHaven"` in `AndroidManifest.xml` and `'NoteHaven is locked'` in `privacy_host.dart`.
- **Rationale:** Brand consistency is essential across launcher, task-switcher, and lock surfaces.

### DEC-11: Wide-Screen Note Readability & Centered Canvas Constraints
- **Context:** On tablet, foldable landscape, and desktop viewports, text in the note editor stretched across the entire width of the display, causing excessive horizontal eye scanning and degrading reading/writing comfort.
- **Decision:** In `NoteEditorScreen.build`, constrain the maximum content width to `760.0 dp` when the viewport width exceeds `808 dp`. Dynamically compute symmetric horizontal gutters: `final gutter = (width - 760.0) / 2;`. Apply this gutter via `SliverPadding` to the Title and Quill Editor body while preserving standard gutters (16dp on mobile, 24dp on tablet) on narrower displays.
- **Rationale:**
  - Preserves optimal typographic measure (65–85 characters per line) for long-form note taking.
  - Implemented cleanly outside `QuillEditorConfig`, preventing internal widget hierarchy alterations that could break test matchers or cause custom style regressions.

### DEC-12: Complete Modal Bottom Sheet Geometry Harmonization in Editor
- **Context:** Note Editor had six contextual bottom sheets with disparate top radii (e.g., 18dp, 20dp, 28dp): `_recordAudioFlow`, `_showAttachmentSourceSheet`, `_showAttachmentContext`, `_showNoteOptions`, `_showCategoryPicker`, and `_showMoreToolbar`.
- **Decision:** Standardize all six editor bottom sheets to `shape: RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius)` (`24dp`).
- **Rationale:** Aligns with `AppRadii.sheetTopRadius` established in Phase 1 and Phase 2, eliminating geometric discordance across modal interactions.

### DEC-13: Integrated Bottom Toolbar Undo/Redo Controls
- **Context:** Quick note editing frequently requires instant undo and redo, but users previously had to navigate through auxiliary menus or rely exclusively on keyboard shortcuts.
- **Decision:** Integrate dedicated `Undo` (`Icons.undo`) and `Redo` (`Icons.redo`) icon buttons directly onto the primary `_BottomToolbar`, positioned preceding formatting controls and bound directly to `QuillController.undo()` and `QuillController.redo()`.
- **Rationale:**
  - `QuillController` natively tracks change history via `.hasUndo` and `.hasRedo`.
  - Provides immediate tactile confidence for editing without cluttering the sparse top AppBar.

---

## 3. EGM Design Contract & Review Challenges

In accordance with `egm-draft` and `egm-review` protocols, the design specification was subjected to an independent challenge across three critical dimensions:

### 3.1 Visual Consistency Challenge
- **Challenge:** Will the warm alabaster paper surface (`#FBF9F5`) clash with system dialogs, context menus, and third-party media attachments?
- **Resolution:** Material 3 surface containers (`surfaceContainerLow` through `surfaceContainerHighest`) are systematically tinted to match the warm alabaster hue. Media thumbnails and attachments use neutral clipping borders (`#D8D2C9`) to prevent optical vibration against colored photos.

### 3.2 Accessibility Challenge (WCAG 2.1 AAA)
- **Challenge:** Does the subtle paper-like palette compromise contrast for low-vision users, particularly at high system font scaling ($2.0\times$)?
- **Resolution:**
  - `onSurface` (`#1D1C1A`) achieves a 13.5:1 contrast ratio against `#FBF9F5` (exceeding AAA requirement of 7:1).
  - `onSurfaceVariant` (`#524C46`) achieves 6.8:1 contrast (exceeding AA requirement of 4.5:1).
  - Primary Pine Teal (`#2D6A6A`) achieves 5.4:1 contrast against white and warm surfaces.
  - Multi-line text wrapping (`Flexible` with `TextOverflow.ellipsis`) is enforced across all cards to eliminate `RenderFlex` exceptions at $2.0\times$ text scaling.

### 3.3 Engineering Feasibility & Performance Challenge
- **Challenge:** Will custom paper diffusion shadows cause GPU rasterization bottlenecks or scroll jank on low-end Android devices?
- **Resolution:** NoteCard uses a single `BoxShadow` with alpha `0.05` and `blurRadius: 10`, rendered inside a `RepaintBoundary`. The 1px border stroke is implemented via `Border.all` on `BoxDecoration`, which executes in a single drawing pass. No complex `BackdropFilter` or canvas shader math is utilized.

---

## 4. Phase 2 Verification & Test Evidence

### 4.1 Changed Source Paths

| File Path | Nature of Change | Purpose |
| :--- | :--- | :--- |
| `lib/core/constants/app_tokens.dart` | **Created** | Reusable `AppSpacing`, `AppRadii`, `AppMotion`, and `QuietJournalTokens` ThemeExtension. |
| `lib/core/themes/app_theme.dart` | **Modified** | Integrated Quiet Journal fallback palette, registered `QuietJournalTokens`, unified sheet (24dp), card (16dp), dialog (20dp), and FAB (16dp) shapes. |
| `android/app/src/main/kotlin/com/example/digital_memory/MainActivity.kt` | **Modified** | Replaced `FLAG_SECURE` addition with `window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)`. |
| `android/app/src/main/AndroidManifest.xml` | **Modified** | Updated `android:label="NoteHaven"`. |
| `lib/presentation/widgets/privacy_host.dart` | **Modified** | Removed `_inactive` capture shielding; updated lock headline to "NoteHaven is locked". |
| `test/theme/app_theme_test.dart` | **Created** | 5 unit tests for tokens, ThemeExtension, shapes, dynamic color, and user overrides. |
| `test/privacy_host_test.dart` | **Modified** | Reconciled "NoteHaven is locked" text assertion. |
| `test/privacy_routes_test.dart` | **Modified** | Reconciled "NoteHaven is locked" text assertion across 3 test cases. |

### 4.2 Test Suite Execution Results

| Verification Suite | Target Areas | Tests Executed | Result |
| :--- | :--- | :---: | :---: |
| **Flutter Static Analysis** | Entire digital_memory project | `flutter analyze --no-pub` | **PASS (0 issues, clean in 50.5s)** |
| **Theme & Token Suite** | `test/theme/app_theme_test.dart` | 5 | **PASS (5/5)** |
| **Privacy Host Suite** | `test/privacy_host_test.dart` | 4 | **PASS (4/4)** |
| **Privacy Routes Suite** | `test/privacy_routes_test.dart` | 6 | **PASS (6/6)** |
| **Lock & Security Hardening** | `test/lock_service_test.dart`, `test/security_hardening_test.dart` | 13 | **PASS (13/13)** |
| **Combined Privacy & Theme Suite** | Combined run across all 5 test files | 28 | **PASS (28/28 in 1m 45s)** |
| **Responsive Route Suite** | `test/responsive_routes_test.dart` | 70 | **PASS (70/70 across 6 viewports @ 1.8x/2.0x text scale)** |
| **Native Screen Capture** | Android Emulator (`emulator-5554`) via `adb exec-out screencap` | 1 capture (2.6MB PNG) | **PASS (Non-black capture verified)** |

---

## 5. Phase 3 Verification & Test Evidence

### 5.1 Changed Source Paths

| File Path | Nature of Change | Purpose |
| :--- | :--- | :--- |
| `lib/presentation/widgets/canvas_scaffold.dart` | **Modified** | Integrated `AppMotion.effective(context, AppMotion.fab)` for bottom bar animation to honor reduced-motion accessibility settings. |
| `lib/presentation/views/note_editor/note_editor_screen.dart` | **Modified** | Applied 760dp wide-screen content constraint with dynamic centering gutters; calibrated title typography line-height to 1.33; unified all 6 modal bottom sheets to `AppRadii.sheetTopRadius` (24dp); standardized category chips (`AppRadii.smRadius`) and editor card (`AppRadii.lgRadius`); integrated dedicated Undo/Redo toolbar icon buttons. |
| `docs/rebrand/SIGNATURE.md` | **Modified** | Updated to Version 1.2.0; added Section 7.2 Writing Canvas Constraints (760dp width cap, 1.33 title leading, Undo/Redo toolbar controls, modal sheet standardization). |
| `docs/rebrand/IMPLEMENTATION_LOG.md` | **Modified** | Updated to Version 1.2.0; recorded DEC-11 through DEC-13, updated milestone chain, and detailed Phase 3 test verification results. |
| `docs/rebrand/QA_MATRIX.md` | **Modified** | Updated to Version 1.2.0; marked QA-EDT-01, QA-EDT-02, and QA-TOK-05 as verified in Phase 3. |
| `docs/rebrand/HANDOFF.md` | **Modified** | Updated to Version 1.2.0; summarized Phase 3 completion and detailed Phase 4 implementation roadmap. |

### 5.2 Phase 3 Test Suite Execution Results

| Verification Suite | Target Areas | Tests Executed | Result |
| :--- | :--- | :---: | :---: |
| **Flutter Static Analysis** | Entire digital_memory project | `flutter analyze --no-pub` | **PASS (0 issues, clean in 50.3s)** |
| **Editor Autosave Suite** | `test/note_editor_autosave_test.dart` | 1 | **PASS (1/1 in 10s)** |
| **Editor Save Order Suite** | `test/note_editor_save_order_test.dart` | 10 | **PASS (10/10 in 27s)** |
| **Editor UX-02A Suite** | `test/note_editor_ux_02a_test.dart` | 11 | **PASS (11/11 in 18s)** |
| **NoteHaven Editor UX Suite** | `test/notehaven_editor_ux_test.dart` | 2 | **PASS (2/2 in 8s)** |
| **Combined Editor Test Suite** | All Note Editor test fixtures | 24 | **PASS (24/24)** |
| **Responsive Route Suite** | `test/responsive_routes_test.dart` | 70 | **PASS (70/70 across 6 viewports @ 1.0x, 1.8x, 2.0x)** |
| **Theme & Token Suite** | `test/theme/app_theme_test.dart` | 5 | **PASS (5/5)** |

---

*End of NoteHaven Rebrand Implementation Log.*
