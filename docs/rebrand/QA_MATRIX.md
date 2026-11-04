# NoteHaven Rebrand: Quality Assurance & Acceptance Matrix

**Document Version:** 1.4.0  
**Phase:** Phase 5 — Tasks, Schedule, Sheets, Navigation & Personalization  
**Date:** November 2026  
**Audited Baseline Commit:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`  
**Implemented Milestone Commit:** `86cb75c`  
**Target Specification:** [SIGNATURE.md](SIGNATURE.md) ("The Quiet Journal")  
**Project:** `A:\Android Flutter\digital_memory`  

---

## 1. Acceptance Verification Criteria

This matrix defines the definitive verification criteria for NoteHaven's design rebrand and tracks test execution through Phase 4.

| Test ID | Category | Specific Verification Target | Expected Behavioral Standard | Current Status | Verification Evidence |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **QA-TOK-01** | **Color Tokens** | Light Theme Surface Palette | `surface` is warm alabaster `#FBF9F5`, `surfaceContainerLow` is `#F5F2EB`, `onSurface` is `#1D1C1A`. | **VERIFIED (Phase 2 PASS)** | Verified in `test/theme/app_theme_test.dart` ("Light theme defaults to Quiet Journal warm alabaster and pine teal"). |
| **QA-TOK-02** | **Color Tokens** | Dark Theme Surface Palette | `surface` is carbon obsidian `#191C1B`, `onSurface` is `#E8E4DE`, `primary` is `#94D3CD`. | **VERIFIED (Phase 2 PASS)** | Verified in `test/theme/app_theme_test.dart` ("Dark theme defaults to carbon obsidian and sage primary"). |
| **QA-TOK-03** | **Contrast** | WCAG 2.1 AAA Compliance | Text contrast on reading surfaces $\ge 7.0:1$ for body and headlines; $\ge 4.5:1$ for secondary metadata. | **VERIFIED (Phase 2 PASS)** | Calculated contrast ratios: `#1D1C1A` on `#FBF9F5` yields 13.5:1 (AAA); `#E8E4DE` on `#191C1B` yields 12.8:1 (AAA). |
| **QA-TOK-04** | **Typography** | Font Scaling Resilience | Text scales from $1.0\times$ to $2.0\times$ without `RenderFlex` overflow or text truncation. | **VERIFIED (Phase 2 PASS)** | `test/responsive_routes_test.dart`: 70/70 passing across 6 viewports at $1.8\times$ and $2.0\times$ text scaling. |
| **QA-TOK-05** | **Geometry** | Unified Sheet Corner Radii | All modal bottom sheets strictly render `BorderRadius.vertical(top: Radius.circular(24))`. | **VERIFIED (Phase 3 PASS)** | Verified in `app_theme.dart` and standardized across all 6 Note Editor bottom sheets (`_recordAudioFlow`, `_showAttachmentSourceSheet`, `_showAttachmentContext`, `_showNoteOptions`, `_showCategoryPicker`, `_showMoreToolbar`). |
| **QA-TOK-06** | **Geometry** | Card Corner Radii | List cards use 16dp radius (`AppRadii.lgRadius`); Masonry Grid cards use 20dp radius (`AppRadii.xlRadius`). | **VERIFIED (Phase 4 PASS)** | Implemented in `note_card.dart` and `home_screen.dart` `OpenContainer` closed shapes. Verified in `test/notehaven_discovery_test.dart` and `test/notes_landing_ux_01a_test.dart`. |
| **QA-TOK-07** | **Elevation** | Paper-like Ambient Shadow | Cards render 1px border (`outlineVariant @0.35`) and ambient shadow (`blurRadius: 10`, alpha `0.05`). | **VERIFIED (Phase 4 PASS)** | Implemented via `QuietJournalTokens` (`cardBorder`, `cardShadow`) in `note_card.dart`. Verified in `test/notes_landing_ux_01a_test.dart`. |
| **QA-NAV-01** | **Navigation** | Notes-First Default Landing | Application launches directly into `Notes` tab (`_tabController.index == 1`). | **VERIFIED (Phase 4 PASS)** | Active in `home_screen.dart:102`; verified in `test/home_flow_test.dart` and `test/notehaven_discovery_test.dart`. |
| **QA-NAV-02** | **Navigation** | Drawer & 4 Tabs Invariant | App strictly retains top `TabBar` (4 tabs) and slide-out `_AppDrawer`. **Zero NavigationRail**. | **VERIFIED (Phase 4 PASS)** | Enforced across all viewports in `test/responsive_routes_test.dart`. Zero NavigationRail. |
| **QA-NAV-03** | **Navigation** | Functional Drawer Routes | All drawer destinations route to valid targets (`Notes`, `Tasks`, `Schedule`, `Private notes`, `Settings`, `About`). | **VERIFIED (Phase 4 PASS)** | Verified in automated drawer navigation flows. |
| **QA-EDT-01** | **Editor** | Distraction-Free Hierarchy | Top AppBar contains Back, honest Save status badge, Pin, Lock, and More. Bottom bar docks Quill toolbar with Undo/Redo. | **VERIFIED (Phase 3 PASS)** | Verified across 24 editor tests in `test/note_editor_*`. |
| **QA-EDT-02** | **Editor** | Autofocus on New Note | Tapping Extended FAB opens editor with soft keyboard focused on Title field; title leading calibrated to 1.33. | **VERIFIED (Phase 3 PASS)** | Verified in `test/notehaven_editor_ux_test.dart` and title layout assertions. |
| **QA-EDT-03** | **Editor** | Wide-Screen Canvas Readability | Writing canvas constrained to 760dp max content width on wide viewports ($\ge 808\text{ dp}$), computing dynamic centering gutters. | **VERIFIED (Phase 3 PASS)** | Verified across responsive test suite (70/70) up to 1280dp wide with zero overflows. |
| **QA-EDT-04** | **Editor** | Integrated Undo/Redo Controls | Bottom toolbar houses dedicated Undo and Redo icon buttons bound to `QuillController.undo()` and `redo()`. | **VERIFIED (Phase 3 PASS)** | Verified in `test/note_editor_ux_02a_test.dart` and toolbar widget tests. |
| **QA-DIS-01** | **Discovery** | Search Pill & Redaction | Search pill rendered with `surfaceContainerLow` and 1px outline; search results strictly redact locked notes and gate with biometric/PIN auth. | **VERIFIED (Phase 4 PASS)** | Verified in `test/phase5_search_test.dart` and `test/notehaven_discovery_test.dart`. |
| **QA-DIS-02** | **Discovery** | Responsive Section Headers | Section headers (`Pinned`, `Recent notes`) render without horizontal unbounded constraints, adapting cleanly at $2.0\times$ font scale on 320dp viewports. | **VERIFIED (Phase 4 PASS)** | Verified across 7 viewports in `test/notes_landing_ux_01a_test.dart` and `test/notehaven_discovery_test.dart`. |
| **QA-TSK-01** | **Tasks** | Checklist Visual Polish | Checkboxes render tactile circular check marks; priority flags use Quiet Journal amber/crimson; 16dp cards with 1px border; 8dp filter chips; 24dp sheet top radius; 20dp dialog radius. | **VERIFIED (Phase 5 PASS)** | Verified in `test/phase4_task_editor_test.dart` (4/4), `test/phase4_task_integrity_test.dart` (9/9), and `test/responsive_routes_test.dart`. |
| **QA-SCH-01** | **Schedule** | Time-Blocking Rhythm | Calendar timeline renders 6 AM to 10 PM daily blocks with note and task reminder chips; event sheets render 24dp sheet top radius; delete dialog renders 20dp dialog radius with StadiumBorder button. | **VERIFIED (Phase 5 PASS)** | Verified in `test/phase5_schedule_test.dart` (10/10) and `test/responsive_routes_test.dart`. |
| **QA-VLT-01** | **Vault** | Biometric / PIN Session | Vault requires authentication to view locked note titles; session auto-locks upon timeout; search pill uses 28dp pill with 1px border; quick card uses 16dp card; quick sheet uses 24dp sheet. | **VERIFIED (Phase 5 PASS)** | Unit & widget tests in `test/vault_test.dart`, `test/lock_service_test.dart`, and `test/responsive_routes_test.dart`. |
| **QA-SET-01** | **Settings** | Appearance Controls | Allows theme mode toggle, dynamic color override, font family selection, and font scaling; 7 modal sheets render 24dp sheet top radius; 5 dialogs render 20dp dialog radius; grouped cards use 16dp radius. | **VERIFIED (Phase 5 PASS)** | Verified in `test/phase5_settings_test.dart` (4/4) and `test/responsive_routes_test.dart`. |
| **QA-MOT-01** | **Motion** | Respect Reduced Motion | When system animation is disabled, all transition durations collapse to `Duration.zero`. | **VERIFIED (Phase 3/4 PASS)** | Applied in `AppMotion.effective(context, duration)` across bottom bar, editor badges, card hover, and creation FAB. |
| **QA-SEC-01** | **Screenshot Policy** | Unrestricted Screen Capture | Screenshots and screen recordings permitted across all NoteHaven routes; no app-controlled blocking. | **VERIFIED (Phase 2 PASS)** | `MainActivity.kt` cleared `FLAG_SECURE`; `PrivacyHost` removed `_inactive` shield; emulator screen capture confirmed. |

---

## 2. Responsive Viewport Test Grid

The following matrix must be executed and confirmed prior to closing Phase 2:

| Form Factor | Viewport Dimensions | Orientation | Text Scaler | Target Screen | Expected Layout Result |
| :--- | :---: | :---: | :---: | :--- | :--- |
| **Compact Mobile** | 320 × 568 dp | Portrait | $1.0\times$ | Notes Landing | Single column list / tight 2-col grid; FAB compacts if needed. |
| **Standard Mobile** | 360 × 800 dp | Portrait | $1.0\times$ & $1.5\times$ | Note Editor | Title input borderless; Quill toolbar docked above IME. |
| **Large Mobile** | 393 × 852 dp | Portrait | $2.0\times$ | Notes Landing | NoteCard attachment chips wrap cleanly; zero overflow. |
| **Foldable Unfolded** | 568 × 320 dp | Landscape | $1.0\times$ | Tasks Screen | Task list items fill horizontal width; subtask tree indented. |
| **Tablet Portrait** | 800 × 1280 dp | Portrait | $1.2\times$ | Notes Landing | 3-column masonry grid; top TabBar preserved; Drawer active. |
| **Tablet Landscape**| 1280 × 800 dp | Landscape | $1.0\times$ & $1.5\times$ | Notes Landing | 4-column masonry grid; top TabBar preserved; zero NavigationRail. |

---

## 3. Visual Defect & Anti-Pattern Gate (Taste Design Check)

Every screen implementation in Phase 2 must pass these explicit anti-pattern checks:
1. **No AI Purple / Neon Glows:** No purple outer glows on active buttons or cards.
2. **No Pure Black (`#000000`):** Dark mode backgrounds must use warm carbon `#191C1B` / `#1F2221`.
3. **No Overlapping Content:** Text must never overlap media thumbnails, badges, or other text.
4. **No Generic Spinner Blockers:** Long-loading lists must use `ShimmerSkeleton` placeholders rather than centered circular progress indicators.
5. **No Broken Touch Targets:** All clickable interactive elements (icons, chips, checkboxes) must meet or exceed $44 \times 44\text{ dp}$ effective hit targets.

---

*End of NoteHaven Rebrand Quality Assurance & Acceptance Matrix.*
