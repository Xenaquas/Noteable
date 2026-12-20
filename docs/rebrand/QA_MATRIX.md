# NoteHaven Rebrand: Quality Assurance & Acceptance Matrix

> **Current authority:** Sections 1–3 below are the historical Phase 1–4 register and viewport criteria. Section 4 contains the final Phase 5 disposition and evidence for this local source tree and supersedes earlier status claims. Original audit files and screenshots were not available during Phase 5.

**Document Version:** 2.3.0<br>
**Phase:** UI Modernization Phases 1–5<br>
**Date:** November 2026<br>
**Historical QA Register Baseline:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`<br>
**Phase 4 Baseline:** `7a59226cc9f6d6cb193fad77554389a419f2c157` · **Phase 5 candidate audited:** `74007ed36be180b70a4edfcce6d9634367b4f7ce` (pre-Undo correction)<br>
**Target Specification:** [SIGNATURE.md](SIGNATURE.md) ("The Quiet Journal")<br>
**Project:** `A:\Android Flutter\digital_memory`<br>

---

## 1. U1–U17 Modernization Gap Register & Phase Allocation Matrix

Historical Phase 1–4 register from the prior milestone. The Phase 5 workspace received transcripts rather than the original Claude/Gemini teardown documents and did not include the eight original phone captures. Current disposition appears in Section 4.

| ID | Issue Description | Target Surfaces | Priority | Disposition | Justification & Architectural Strategy | Assigned Phase |
| :---: | :--- | :--- | :---: | :---: | :--- | :---: |
| **U1** | Single create control per screen; remove duplicate creation buttons | All, Notes, Tasks, Schedule | P0 | **ACCEPT** | Follows Material 3 single primary action rule; eliminates visual clutter of multiple "New task" buttons on Tasks and duplicate CTAs on Notes. Segmented pill unifies primary & secondary creation. | **Phase 2 (VERIFIED)** |
| **U2** | Remove launch alarm snackbar; show hint on first reminder; lift toasts above FAB | All / Home | P0 | **ACCEPT** | Prevents disruptive startup warning banners regarding inexact alarms; suppressed inexact alarm notice from `synchronizationWarning`; verified `SnackBarBehavior.floating`. | **Phase 2 (VERIFIED)** |
| **U3** | Fix tab splash squares | TabBar (All tabs) | P0 | **ACCEPT** | Eliminates boxy grey rectangular touch overlays on active tabs by setting transparent dividers, pill splash border radii, and pill `overlayColor`. | **Phase 2 (VERIFIED)** |
| **U4** | Contrast compliance: Focus chips, past dates, text under 4.5:1 | Schedule, All | P0 | **ACCEPT** | Resolves low-contrast peach-on-cream labels; guarantees WCAG 2.1 AA/AAA compliance ($\ge 4.5:1$ for all text). | **Phase 4 (VERIFIED)** |
| **U5** | Consistent header: floating search pill, tab hints, grid toggle only on Notes | All screens | P0 | **ACCEPT** | Unifies top header into steady `NoteHaven` title; grid toggle & sort restricted to Notes view; contextual search pills placed in pane bodies. | **Phase 2 (VERIFIED)** |
| **U6** | Bottom padding clearance so content is never hidden behind FAB | All lists & empty states | P0 | **ACCEPT** | Adds dynamic bottom clearance `_fabClearance(context)` across all panes and schedule views, solving content occlusion behind FAB. | **Phase 2 (VERIFIED)** |
| **U7** | Today dashboard restructure; streamline bento cards | Today (`_AllPane`), Drawer | P1 | **ACCEPT** | Notes-first reordering: Recent notes at top, priority tasks next, consolidated Quick Access cards at bottom with real file/note counts; removed oversized "Setup" badge and duplicate privacy cards. | **Phase 3 (VERIFIED)** |
| **U8** | Create menu as labeled pills with clear chevron | Extended FAB | P1 | **MODIFY** | Segmented creation pill with 1-tap contextual creation on active tab and chevron button opening accessible vertical creation sheet. | **Phase 2 (VERIFIED)** |
| **U9** | Schedule: collapsible calendar, single filter row, day/week modes, now line | ScheduleTab | P1 | **ACCEPT** | Relocates TableCalendar directly below header above summary info; replaces zero-count badges with single non-zero legend row; adds active Now line. | **Phase 4 (VERIFIED)** |
| **U10** | Standardize Drawer to NavigationDrawer spec with 56dp tile rows | Drawer (`_AppDrawer`) | P1 | **MODIFY** | Standardized drawer tiles to 28dp pill geometry with 56dp tile height; connected real routes for File Manager, Reminders, About, Settings, Vault. | **Phase 2 (VERIFIED)** |
| **U11** | Settings restructure; 16dp grouped cards; unified 24dp modal sheets | SettingsScreen | P1 | **ACCEPT** | Eliminates title wrapping at 2.0x text scale; groups settings into 16dp cards with 24dp bottom sheets and 20dp dialogs. | **Phase 5** |
| **U12** | Task sections, counts, clean filter chips | TasksScreen | P1 | **MODIFY** | Organizes tasks into clean sections with counter chips (`All (N)`, `Pending (N)`, `Done (N)`, `Priority (N)`); scan hierarchy; reversible completion toggle. | **Phase 4 (VERIFIED)** |
| **U13** | Terminology harmonization: use Event for calendar items; clean Focus label | Schedule, All | P1 | **MODIFY** | Standardizes "Event" for calendar items and "New event" on the Schedule FAB while retaining the tab label "Schedule" for structural stability. | **Phase 4 (VERIFIED)** |
| **U14** | Empty states: calm illustration badge, starter pills, single headline | Notes, Tasks, Schedule | P1 | **ACCEPT** | Updated with Quiet Journal circular illustration badges, editorial copy, and single prominent creation CTA; compact dashboard section empty state. | **Phase 3 (VERIFIED)** |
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
| **QA-SHL-01** | **Header Layout** | Shared AppBar Title & Actions | Steady `NoteHaven` title across all tabs; Grid/List and Sort actions restricted strictly to Notes tab; duplicate popup menu removed. | **VERIFIED (Phase 2 PASS)** | Verified in `home_screen.dart` and `test/notehaven_navigation_ux_04a_test.dart`. |
| **QA-SHL-02** | **TabBar Touch Overlay** | Pill Ripple & Transparent Baseline | `indicatorSize: TabBarIndicatorSize.label`, `dividerColor: Colors.transparent`, `splashBorderRadius: 20dp`, custom `overlayColor` resolving pill ripple without boxy grey squares. | **VERIFIED (Phase 2 PASS)** | Verified in `home_screen.dart` TabBar styling; verified via widget tester. |
| **QA-FAB-01** | **Creation Interaction** | Segmented Creation Pill & Speed Dial | Unified segmented pill with contextual 1-tap dispatch on active tab, attached chevron button opening accessible vertical creation sheet (`Text note`, `Task`, `Schedule event`). | **VERIFIED (Phase 2 PASS)** | Verified in `test/notehaven_navigation_ux_04a_test.dart` (T08, T09, T10, T11) and `test/notehaven_home_ux_test.dart`. |
| **QA-CLR-01** | **Layout Clearance** | FAB Occlusion Elimination | Dynamic bottom clearance $(56.0 \times \text{textScaler}) + 32.0 + \text{bottomInset}$ applied across All, Notes, Tasks, and Schedule scroll views. | **VERIFIED (Phase 2 PASS)** | Verified in `home_screen.dart` (`_fabClearance`) and `schedule_tab.dart`. |
| **QA-ALM-01** | **Overlay Reliability** | Inexact Alarm Toast Suppression | Cold-start and task-save inexact alarm warnings suppressed from `synchronizationWarning`; floating snackbar behavior verified. | **VERIFIED (Phase 2 PASS)** | Verified in `tasks_vm.dart` and `test/widget_test.dart`. |
| **QA-DWR-01** | **Drawer Navigation** | Complete Route Navigation | Standardized 28dp pill tiles with 56dp touch targets, functional routes for File Manager, Reminders, About, Settings, and Private notes. Zero NavigationRail. | **VERIFIED (Phase 2 PASS)** | Verified in `home_screen.dart` (`_AppDrawer`) and `test/notehaven_navigation_ux_04a_test.dart`. |
| **QA-DSH-01** | **Dashboard Restructure** | Notes-First Ordering & Quick Access Consolidation | Recent Notes elevated to top sliver; Focus Now (priority tasks) second; consolidated Quick Access cards (File Manager & Private Vault) at bottom; removed oversized "Setup" card. | **VERIFIED (Phase 3 PASS)** | Verified in `home_screen.dart` (`_AllPane`, `_QuickAccessCard`) and automated flow tests. |
| **QA-DSH-02** | **Dashboard Header** | Neutral Greeting & Uniform Section Headers | Removed generic "explorer" phrasing in favor of quiet time greeting (`$timeGreeting`) with editorial subtitle; unified `_DashboardSectionHeader` component across all sections. | **VERIFIED (Phase 3 PASS)** | Verified in `home_screen.dart` (`_GreetingHeader`, `_DashboardSectionHeader`). |
| **QA-CRD-01** | **Card Legibility** | NoteCard Clear Visual Hierarchy | Clean reading order: Title, 2-line body preview (in both List and Grid views), category chip, modified date, and attachment badges; strict defense-in-depth secret redaction. | **VERIFIED (Phase 3 PASS)** | Verified in `note_card.dart` and `test/notes_landing_ux_01a_test.dart` (12/12 PASS). |
| **QA-EMP-01** | **Empty State Polish** | Calm Illustration Badge & Single Creation CTA | Quiet Journal empty state with circular illustration badges and warm editorial copy; compact dashboard section empty state (`_RecentNotesDashboardEmpty`); single prominent creation CTA. | **VERIFIED (Phase 3 PASS)** | Verified in `home_screen.dart` and `test/notehaven_empty_states_ux_04c_test.dart` (16/16 PASS). |
| **QA-MOT-02** | **Motion & Tactile** | Quiet Journal Ripple & Reduced Motion Shimmer | NoteCard tactile ink ripple (`splashColor` / `highlightColor` with primary alpha 0.1/0.05); skeleton shimmers respect `MediaQuery.disableAnimationsOf(context)`; smooth fade-through `OpenContainer`. | **VERIFIED (Phase 3 PASS)** | Verified in `note_card.dart`, `app_tokens.dart`, and `app_theme_test.dart`. |
| **QA-TSK-01** | **Task Scan Hierarchy** | Title, Due Date, High Priority, Subtasks, Linked Note | Checkbox (26dp round), title, priority badge (`High`), due date with overdue warning, subtasks progress (`X/Y`), and linked note pill. | **VERIFIED (Phase 4 PASS)** | Verified in `home_screen.dart` (`_TaskRow`), `tasks_screen.dart`, and `test/phase4_task_editor_test.dart`. |
| **QA-TSK-02** | **Task Filtering & Undo** | Live Counts & Reversible Completion Toggle | Consolidated horizontal filter chip row (`All`, `Pending`, `Done`, `Priority`) with live counts; distinct empty states; floating SnackBar with reversible Undo action. | **VERIFIED (Phase 4 PASS)** | Verified in `home_screen.dart` (`_TasksPaneState`), `tasks_screen.dart`, and `test/phase4_task_integrity_test.dart`. |
| **QA-SCH-01** | **Schedule Hierarchy** | Calendar Above Secondary Chrome | `TableCalendar` positioned directly below header; first event/hour visible above fold without scrolling; consolidated non-zero legend chips. | **VERIFIED (Phase 4 PASS)** | Verified in `schedule_tab.dart` and `test/phase5_schedule_test.dart`. |
| **QA-SCH-02** | **Schedule Now Line** | Temporal Awareness Indicator | Dynamic "Now line" indicator bar in Day view during active hours (6 AM to 10 PM) on current day. | **VERIFIED (Phase 4 PASS)** | Verified in `schedule_tab.dart` (`_ScheduleDayView`). |
| **QA-EVT-01** | **Terminology Harmonization** | "Event" Standardization | Standardized "Event" for calendar items (`_AgendaItemType.schedule`) and "New event" on the Schedule FAB; tab label preserved as "Schedule". | **VERIFIED (Phase 4 PASS)** | Verified in `schedule_tab.dart` and `home_screen.dart`. |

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

## 4. Phase 5 Current U1–U17 Disposition and Evidence

`PASS` below means the source behavior and listed host evidence pass. Where final emulator evidence is listed, it applies only to the specific smoke flow captured; it does not imply ARTEMIS or physical-device acceptance.

| ID | Original finding | Decision / assigned phase | Current changed source | Verification | Current status | Remaining risk |
| :---: | :--- | :--- | :--- | :--- | :---: | :--- |
| U1 | Duplicate or competing creation controls | ACCEPT · P2/P3/P4/P5 cleanup | `home_screen.dart`, `schedule_tab.dart`, `tasks_screen.dart` | Empty-state/navigation suites; final All capture; regression verifies Task remains available through shared menu | PASS (scoped) | No ARTEMIS journey; other visual states retain emulator-only limits. |
| U2 | Cold-start exact-alarm warning; explain delivery limitation in context | ACCEPT · P2/P5 correction | `tasks_vm.dart`, `task_editor_screen.dart` (with prior notification service behavior) | `phase4_task_editor_test.dart` conditional reminder notice; source review | PASS | No cold-start log or Android reminder journey. |
| U3 | Persistent-looking TabBar rectangle | ACCEPT · P2 | `home_screen.dart` | Navigation widget suite; historical emulator shell capture | PASS | Original screenshots unavailable for comparison. |
| U4 | Low-contrast Focus chips and past/outside dates | ACCEPT · P4/P5 verification | `schedule_tab.dart`, `app_theme.dart` | `phase5_schedule_test.dart` S11/S13 date semantics and dynamic light/dark contrast; S14 selected Focus-chip AA contrast | PASS | Host widget contrast verified; no final-device color measurement. |
| U5 | Unstable header/search and misplaced view controls | ACCEPT · P2 | `home_screen.dart`, `schedule_tab.dart` | Navigation/search widget tests and full suite | PASS | No final Android keyboard/focus journey. |
| U6 | FAB covers content and empty-state copy | ACCEPT · P2/P5 cleanup | `home_screen.dart`, `schedule_tab.dart`, `tasks_screen.dart` | Responsive/empty-state suites; final Schedule empty-state capture; `final-android/all-bottom-clearance.png` at maximum scroll shows Quick Access and the Vault trailing action clear of the FAB | PASS (scoped) | Large-font, keyboard and landscape clearance remain host/source-only; no physical device. |
| U7 | Utility-heavy All dashboard | ACCEPT · P3 | `home_screen.dart`, `dashboard_metrics.dart` | Dashboard and empty-state host tests | PASS | Original visuals unavailable. |
| U8 | Create menu hard to discover/inconsistent | MODIFY · P2 | `home_screen.dart` | Creation menu tests; historical Back/outside hierarchy capture | PASS | No ARTEMIS traces. |
| U9 | Schedule hierarchy, controls, and repeated summary clutter | MODIFY · P4/P5 cleanup | `schedule_tab.dart`, `home_screen.dart` | Schedule suite now includes the 320dp/2× filter-wrap regression; final-build emulator capture after rebuild; synthetic event smoke from prior build | PASS (scoped) | Time-zone boundaries, reminders, all-day behavior and physical device not exercised. |
| U10 | Drawer spacing, selected state, route discoverability | MODIFY · P2 | `home_screen.dart` | Drawer host route test; final emulator capture `final-android/drawer.png` shows synchronized Notes selection and verified destinations | PASS (scoped) | Not every destination was opened on the final build; no ARTEMIS journey. |
| U11 | Settings grouping, wrapping, timer, font, display, backup | ACCEPT · P5 | `settings_screen.dart`, `app_settings_vm.dart`, `settings_local_source.dart`, `note_editor_screen.dart` | Settings/theme tests; final emulator System/Light/Dark, Material You and brand fallback checks; `final-android/settings-*.png` | PASS (scoped) | Large text, keyboard and landscape are host/source-only; six non-Roboto font faces remain deferred under U17. |
| U12 | Duplicate task CTA/filter and scan hierarchy | MODIFY · P4/P5 cleanup | `home_screen.dart`, `tasks_screen.dart`, `task_editor_screen.dart`, `tasks_vm.dart` | Task integrity/editor and empty-state suites; final emulator task completion and Undo smoke; `final-android/tasks-after-undo.png` | PASS (scoped) | Reminder/subtask journey and physical device not exercised. |
| U13 | Ambiguous calendar item terminology | MODIFY · P4 | `home_screen.dart`, `schedule_tab.dart` | Schedule creation tests and source review | PASS | No remaining known copy risk. |
| U14 | Loud/duplicate empty-state CTA | ACCEPT · P3/P5 cleanup | `home_screen.dart`, `tasks_screen.dart`, `schedule_tab.dart` | Empty-state and navigation host tests | PASS | Android capture set does not cover every empty state. |
| U15 | Theme ownership and Pine Teal/Material You preferences | ACCEPT · P1/P5 preference control | `app_theme.dart`, `app.dart`, `app_tokens.dart`, settings source/view model | Theme contrast, precedence, and persistence tests; final emulator System/Light/Dark, dynamic and brand fallback captures | PASS (scoped) | Existing-install preference migration and physical-device dynamic palette behavior not tested; saved preferences were not reset. |
| U16 | Inconsistent motion / reduced-motion handling | ACCEPT · P1/P3/P5 audit | `app.dart`, `app_tokens.dart`, `app_theme.dart`, `lock_service.dart`, `motion_aware_pickers.dart`, shared overlay call sites, skeleton motion | Production route test, four `phase5_reduced_motion_test.dart` cases (page route, sheet/dialog routes, overlay style, date/time pickers), shared token tests, final full suite | PASS (host) | Android system Remove animations toggle and physical-device motion behavior not exercised; ARTEMIS execution unavailable. |
| U17 | Settings font choice may not match rendered editor | ACCEPT · P1/P5 correction | `app_theme.dart`, `settings_screen.dart`, `note_editor_screen.dart` | Rendered Quill verifies Roboto and combined app/system scaling; selected family flows through shared theme | DEFERRED | Six Google Fonts-backed choices have no bundled assets and were not rendered on device; runtime network/cache and offline rendering remain unverified. |

### 4.1 Final host verification

- `flutter pub get`: PASS; no dependency upgrades; 192 newer packages remain outside current constraints.
- Focused Phase 5/theme/navigation/reminder suite: 63 pass; S14 contrast test: 1 pass separately.
- Full `flutter test --no-pub --reporter compact`: 389 pass, 0 failures, including the stale-snapshot Undo regression.
- `flutter analyze --no-pub`: 0 issues.
- `git diff --check`: PASS on the final source/docs tree before commit.
- Installable arm64 and x86_64 debug split APKs built; the x86_64 APK was installed with `adb install -r` on the isolated Android 15/API 35 QA emulator. Exact paths and hashes are in `HANDOFF.md`.
- Direct ADB/UIAutomator smoke checks covered shell tabs, drawer, contextual create menu, synthetic note save/reopen/attachment, task completion and Undo, Schedule modes/date/event flow, settings themes and palette fallback. Selected captures are in `evidence/phase5/final-android/`.
- ARTEMIS CLI doctor confirmed device/MCP connectivity but task execution is blocked by the missing Multimodal LLM API key. No ARTEMIS journey or trace ID, physical device or complete security acceptance is claimed; Android QA remains PARTIAL.
- `window_dump.xml` remains user-owned untracked data and is excluded from the local commit.

*End of NoteHaven Rebrand Quality Assurance & Acceptance Matrix.*
