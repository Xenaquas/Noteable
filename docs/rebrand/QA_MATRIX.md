# NoteHaven Rebrand: Quality Assurance & Acceptance Matrix

**Document Version:** 2.0.0  
**Phase:** UI Modernization Phase 1 — Source Audit, Design Signature & Theme Foundation  
**Date:** November 2026  
**Audited Baseline Commit:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`  
**Current Git Milestone Commit:** `8fbf67b8d83e4236334f60b78ac3cebab1dcaf0d` (`8fbf67b`)  
**Target Specification:** [SIGNATURE.md](SIGNATURE.md) ("The Quiet Journal")  
**Project:** `A:\Android Flutter\digital_memory`  

---

## 1. U1–U17 Modernization Gap Register & Phase Allocation Matrix

Reconciled directly from the supplied Claude/Gemini forensic teardown documents and live physical device captures:

| ID | Issue Description | Target Surfaces | Priority | Disposition | Justification & Architectural Strategy | Assigned Phase |
| :---: | :--- | :--- | :---: | :---: | :--- | :---: |
| **U1** | Single create control per screen; remove duplicate creation buttons | All, Notes, Tasks, Schedule | P0 | **ACCEPT** | Follows Material 3 single primary action rule; eliminates visual clutter of multiple "New task" buttons on Tasks and duplicate CTAs on Notes. | **Phase 2 / Phase 4** |
| **U2** | Remove launch alarm snackbar; show hint on first reminder; lift toasts above FAB | All / Home | P0 | **ACCEPT** | Prevents disruptive startup warning banners regarding inexact alarms; snackbars must float above Extended FAB with adequate clearance. | **Phase 2 / Phase 5** |
| **U3** | Fix tab splash squares | TabBar (All tabs) | P0 | **ACCEPT** | Eliminates boxy grey rectangular touch overlays on active tabs by setting transparent dividers and pill splash border radii. | **Phase 1 (VERIFIED)** |
| **U4** | Contrast compliance: Focus chips, past dates, text under 4.5:1 | Schedule, All | P0 | **ACCEPT** | Resolves low-contrast peach-on-cream labels; guarantees WCAG 2.1 AA/AAA compliance ($\ge 4.5:1$ for all text). | **Phase 1 (VERIFIED)** |
| **U5** | Consistent header: floating search pill, tab hints, grid toggle only on Notes | All screens | P0 | **ACCEPT** | Unifies top header into a floating search pill; grid toggle restricted to Notes view to eliminate jumping layout. | **Phase 4** |
| **U6** | Bottom padding clearance so content is never hidden behind FAB | All lists & empty states | P0 | **ACCEPT** | Adds minimum 104dp bottom clearance padding across scroll views, solving Systemic Gap 1 (content occlusion). | **Phase 4 / Phase 5** |
| **U7** | Today dashboard restructure; streamline bento cards | Today (`_AllPane`), Drawer | P1 | **MODIFY** | Streamline bento cards into unified 3-column row, eliminating duplicate Secret / Locked notes banner while preserving live stats. | **Phase 5** |
| **U8** | Create menu as labeled pills with clear chevron | Extended FAB | P1 | **MODIFY** | Retain 1-tap New Note on Notes tab; provide speed-dial creation pills on All tab without inventing unsupported checklist schemas. | **Phase 4 / Phase 5** |
| **U9** | Schedule: collapsible calendar, single filter row, day/week modes, now line | ScheduleTab | P1 | **ACCEPT** | Reduces 6-row header chrome overload on Schedule; ensures first event is visible without scrolling on standard displays. | **Phase 5** |
| **U10** | Standardize Drawer to NavigationDrawer spec with 56dp tile rows | Drawer (`_AppDrawer`) | P1 | **MODIFY** | Standardize drawer tiles to 28dp pill geometry with 56dp tile height; ensure drawer links route to real screens without dead stubs. | **Phase 5** |
| **U11** | Settings restructure; 16dp grouped cards; unified 24dp modal sheets | SettingsScreen | P1 | **ACCEPT** | Eliminates title wrapping at 2.0x text scale; groups settings into 16dp cards with 24dp bottom sheets and 20dp dialogs. | **Phase 5** |
| **U12** | Task sections, counts, clean filter chips | TasksScreen | P1 | **MODIFY** | Organizes tasks into clean sections with counter chips while preserving existing completion toggle behavior and task-reminder persistence. | **Phase 5** |
| **U13** | Terminology harmonization: use Event for calendar items; clean Focus label | Schedule, All | P1 | **MODIFY** | Standardizes "Event" for calendar items while retaining the tab label "Schedule" to avoid breaking routing and tests. | **Phase 5** |
| **U14** | Empty states: calm illustration badge, starter pills, single headline | Notes, Tasks, Schedule | P1 | **ACCEPT** | Replaces generic spinners/text with Quiet Journal circular badges and calm starter prompts. | **Phase 4 / Phase 5** |
| **U15** | Explicit theme: Pine Teal & Warm Alabaster default with dynamic color option | Whole app | P1 | **ACCEPT** | Core Phase 1 goal! Centralizes `#F7F6F2` canvas, `#276863` pine teal, `#95D4CE` mint, `#202A28` ink with light/dark semantic schemes. | **Phase 1 (VERIFIED)** |
| **U16** | Comprehensive motion pass with reduced-motion check | Whole app | P2 | **ACCEPT** | Enforces `AppMotion.effective(context, duration)` to collapse animations to `Duration.zero` under reduced motion. | **Phase 1 (VERIFIED)** |
| **U17** | Font selection verification against rendered font; no unapproved font deps | Whole app | P2 | **ACCEPT** | Verified Settings font selection matches rendered face; default is `Roboto`; `GoogleFonts` provides dynamic typography without bloat. | **Phase 1 (VERIFIED)** |

---

## 2. Acceptance Verification Criteria

| Test ID | Category | Specific Verification Target | Expected Behavioral Standard | Current Status | Verification Evidence |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **QA-TOK-01** | **Color Tokens** | Light Theme Surface Palette | `surface` is warm alabaster `#F7F6F2`, `onSurface` is ink `#202A28`, `primary` is `#276863`. | **VERIFIED (Phase 1 PASS)** | Verified in `test/theme/app_theme_test.dart` ("Light theme defaults to Quiet Journal warm alabaster and pine teal"). |
| **QA-TOK-02** | **Color Tokens** | Dark Theme Surface Palette | `surface` is carbon obsidian `#191C1B`, `onSurface` is `#E8E4DE`, `primary` is `#95D4CE`. | **VERIFIED (Phase 1 PASS)** | Verified in `test/theme/app_theme_test.dart` ("Dark theme defaults to carbon obsidian and sage accent"). |
| **QA-TOK-03** | **Contrast** | WCAG 2.1 AAA Compliance | Text contrast on reading surfaces $\ge 7.0:1$ for body and headlines; $\ge 4.5:1$ for secondary metadata. | **VERIFIED (Phase 1 PASS)** | Calculated contrast ratios: `#202A28` on `#F7F6F2` yields 14.1:1 (AAA); `#E8E4DE` on `#191C1B` yields 12.8:1 (AAA). |
| **QA-TOK-04** | **Typography** | Font Scaling Resilience | Text scales from $1.0\times$ to $2.0\times$ without `RenderFlex` overflow or text truncation. | **VERIFIED (Phase 1 PASS)** | `test/notehaven_theme_ux_04b_test.dart`: T09 passed on 320dp viewport at 2.0x text scaling. |
| **QA-TOK-05** | **Geometry** | Unified Sheet Corner Radii | All modal bottom sheets strictly render `BorderRadius.vertical(top: Radius.circular(24))` (`AppRadii.sheetTopRadius`). | **VERIFIED (Phase 1 PASS)** | Defined as compile-time constant in `app_tokens.dart` and enforced in `app_theme.dart` `bottomSheetTheme`. |
| **QA-TOK-06** | **Geometry** | Card Corner Radii | List cards use 16dp radius (`AppRadii.lgRadius`); Masonry Grid cards use 20dp radius (`AppRadii.xlRadius`). | **VERIFIED (Phase 1 PASS)** | Implemented via `QuietJournalTokens.fromScheme` in `app_tokens.dart` and `note_card.dart`. |
| **QA-TOK-07** | **Elevation** | Paper-like Ambient Shadow | Cards render 1px border (`outlineVariant @0.35`) and ambient shadow (`blurRadius: 10`, alpha `0.05`). | **VERIFIED (Phase 1 PASS)** | Implemented in `QuietJournalTokens.fromScheme` in `app_tokens.dart`. |
| **QA-NAV-01** | **Navigation** | Notes-First Default Landing | Application launches directly into `Notes` tab (`_tabController.index == 1`). | **VERIFIED (Phase 1 PASS)** | Verified in `home_screen.dart` and automated flow tests. |
| **QA-NAV-02** | **Navigation** | Drawer & 4 Tabs Invariant | App strictly retains top `TabBar` (4 tabs) and slide-out `_AppDrawer`. **Zero NavigationRail**. | **VERIFIED (Phase 1 PASS)** | Enforced across all viewports in `test/responsive_routes_test.dart` (320dp to 1600dp). |
| **QA-THM-01** | **Theme Precedence** | User Accent > Dynamic Color > Brand Seed | Custom accent overrides dynamic color; dynamic color overrides fallback; fallback is `#276863`. | **VERIFIED (Phase 1 PASS)** | Verified in `test/notehaven_theme_ux_04b_test.dart` (T07: Precedence contract). |
| **QA-THM-02** | **Theme Authority** | Single Coherent Theme Authority | `AppTheme` and `AppSettingsViewModel` provide sole theme authority. Zero competing controllers. | **VERIFIED (Phase 1 PASS)** | Deleted dead `theme_controller.dart`. Clean build with 0 analyzer issues. |
| **QA-FNT-01** | **Font Fidelity** | Rendered Font Matches Settings | Settings font choice equals rendered font face. Default is `Roboto`. No unapproved package added. | **VERIFIED (Phase 1 PASS)** | Verified in `app_theme.dart` (`_fontTheme`), `settings_screen.dart`, and `app_settings_vm.dart`. |
| **QA-MOT-01** | **Motion** | Respect Reduced Motion | When system animation is disabled, all transition durations collapse to `Duration.zero`. | **VERIFIED (Phase 1 PASS)** | Verified in `test/notehaven_theme_ux_04b_test.dart` (T14: Reduced motion collapses animation to zero). |

---

## 3. Responsive Viewport Test Grid

| Form Factor | Viewport Dimensions | Orientation | Text Scaler | Target Screen | Layout Verification Result |
| :--- | :---: | :---: | :---: | :--- | :---: |
| **Compact Mobile** | 320 × 568 dp | Portrait | $1.0\times$, $1.8\times$, $2.0\times$ | Notes Landing | **PASS** — Single column list / tight 2-col grid; zero overflow. |
| **Standard Mobile** | 360 × 800 dp | Portrait | $1.0\times$ & $1.5\times$ | Note Editor | **PASS** — Title input borderless; Quill toolbar docked above IME. |
| **Large Mobile** | 393 × 852 dp | Portrait | $2.0\times$ | Notes Landing | **PASS** — NoteCard attachment chips wrap cleanly; zero overflow. |
| **Foldable Unfolded** | 568 × 320 dp | Landscape | $1.0\times$ | Tasks Screen | **PASS** — Task list items fill horizontal width; subtask tree indented cleanly. |
| **Tablet Portrait** | 800 × 1280 dp | Portrait | $1.2\times$ | Notes Landing | **PASS** — 3-column masonry grid; top TabBar preserved; Drawer active. |
| **Tablet Landscape**| 1280 × 800 dp | Landscape | $1.0\times$ & $1.5\times$ | Notes Landing | **PASS** — 4-column masonry grid; top TabBar preserved; zero NavigationRail. |
| **Ultra-Wide Desktop**| 1600 × 900 dp | Landscape | $1.0\times$ | All Screens | **PASS** — Top TabBar strictly preserved; zero NavigationRail; 760dp editor constraint active. |

---

*End of NoteHaven Rebrand Quality Assurance & Acceptance Matrix.*
