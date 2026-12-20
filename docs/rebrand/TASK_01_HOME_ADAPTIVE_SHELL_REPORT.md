# NoteHaven Task 01 — Home Rebranding + Shared Adaptive Application Shell

**Date:** 2026-11-06<br>
**Repository:** `A:\Android Flutter\digital_memory`<br>
**Branch:** `publish/notehaven-v1-local-history` (no commit, tag, push or release performed)<br>
**Scope:** Task 01 only. Notes Library content was not redesigned; it was routed through the new shell.

---

## 1. Verdict

**IMPLEMENTED AND VERIFIED ON HOST + ANDROID EMULATOR; WEB/DESKTOP RUNTIME UNVERIFIED.**

- Home / All is now an authored dashboard using live notes and live tasks.
- The shell owns one Scaffold, one destination configuration and one selection index.
- Compact windows use a full-width four-way bottom bar with no FAB slot.
- Windows at 600 logical px and above use a navigation rail; 1200 px and above use the extended rail.
- The app bar has exactly two trailing actions: Search and More.
- Quick create is a three-action radial FAB fanning to the upper-left.
- Search now covers Notes, Tasks and Schedule with All / Notes / Tasks / Schedule chips.
- `flutter analyze --no-pub`: **0 issues**.
- Final shell-focused host suite: **85 / 85 passed** (`--concurrency=1`).
- Final Task 01 suite: **18 / 18 passed**.
- Isolated Schedule suite: **15 / 15 passed**. Isolated responsive route matrix: **70 / 70 passed**.
- Full host suite (`--concurrency=1`): **408 / 408 passed**.
- Android: final debug APK installed and exercised on an isolated Android 15/API 35 x86_64 emulator; real-font screenshots captured.

No ARTEMIS/EGM/Ponytail review is claimed. No physical phone, web runtime or Windows runtime is claimed.

---

## 2. What Changed

### 2.1 Shared shell

- `lib/presentation/shell/app_destinations.dart` (new)
  - `AppTab` is the single source of truth for Home, Notes, Tasks and Schedule order, labels, icons, tooltips and routes.
  - `/all` remains an alias of Home.
  - `kAppUtilityDestinations` is the single utility list used by both drawer and More menu.
  - Breakpoints: bottom bar below 600, rail at 600+, extended rail at 1200+, content canvas capped at 1120.
- `lib/presentation/shell/adaptive_navigation.dart` (new)
  - Equal-width, full-width bottom navigation with a 1px top divider, safe-area bottom inset, 64dp row, 48dp+ hit regions, animated active pill and active dot.
  - Navigation rail with permanent labels, selected indicator, brand mark and the identical destination order/selection.
  - Every destination exposes a selected/button semantic with an actual tap action.
- `lib/presentation/shell/radial_quick_create.dart` (new)
  - 56dp anchor FAB above the bottom bar at the content's lower trailing edge.
  - Three 48dp icon-only satellites at 164°, 128° and 94° (upper-left arc), radius 96dp (84dp on short/narrow windows), computed with polar offsets inside a measured 56+radius box.
  - Controlled `expanded` state owned by the shell; 200ms expansion / 160ms contraction; staggered fade/scale/translation; pencil-to-close icon swap; pressed-state feedback.
  - Central scrim closes on outside tap; shell closes on Back, Escape, navigation, search, More-menu open and action selection.
  - `_busy` guard suppresses duplicate action launches; haptics use the app's existing `HapticFeedback` policy.
  - Semantics expose an actionable main button and actionable satellite buttons; expansion is announced only when the platform semantics tree is enabled.
  - Honors `MediaQuery.disableAnimations`.
- `lib/presentation/views/home/home_screen.dart` (modified)
  - Single Scaffold remains the shell owner. Removed the top `TabBar`, the per-tab FAB, the extended "New note" FAB and the old creation bottom sheet.
  - App bar: leading drawer/hamburger, responsive NoteHaven / “The Quiet Journal” identity, trailing Search then More only.
  - More opens real existing actions: Notes view toggle/sort, Schedule "Go to today", Private notes, File Manager, Reminders, Settings, About.
  - `PopScope` resolves drawer, radial menu and non-Home back consistently; `_drawerOpen` is tracked so Back closes an open drawer on any tab.
  - `IndexedStack` with lazy first-visit construction keeps visited tabs mounted, preserving selected destination and scroll offsets.
  - Body content is centered on a 1120dp maximum canvas on wide windows; the rail occupies the left region.
  - Keyboard shortcuts: Escape closes the radial menu / returns Home; Ctrl+K and Cmd+K open unified search.
- `lib/presentation/views/home/widgets/home_dashboard.dart` (new)
  - Live greeting and localized date from the device clock.
  - Recent Notes: actual recent records, locked titles redacted, 1-up when there is only one note or large text is active, 2-up otherwise; See all switches to Notes with the existing sort.
  - Focus Today: real tasks due today or overdue in local time, completion state, write-through toggle with Undo, row opens the existing task editor, loading/empty/error states.
  - Quick Access: existing File Manager and Private Notes capabilities with counts; private content is only loaded after the existing vault authorization.
  - Two-column section composition on ≥900dp content; single column on phone/foldable portrait and at large text.
  - Pull-to-refresh uses the existing `SmoothRefreshIndicator`.

### 2.2 Unified search

- `lib/presentation/view_models/search_vm.dart` (modified)
  - Adds `SearchFilter.schedule`, `SearchResultType.schedule` and schedule results from a real repository.
  - Counts, error state, debounce, generation-token race protection, locked-note exclusion preserved.
  - Query persists when chips change; filtering is by actual result type.
- `lib/data/local/databases/app_drift_database.dart` / `lib/data/repositories/schedule_repository.dart`
  - Added `allSchedules()` through the existing DAO/repository; no schema change.
- `lib/presentation/views/search/search_screen.dart` (rewritten)
  - One search surface from every primary tab; autofocus, clear X, debounced query, Enter search, Escape clear/back.
  - Chips in order All, Notes, Tasks, Schedule; wrap instead of clipping on narrow/large-text layouts.
  - Note, task and schedule result tiles with type icon, title, snippet, type/status pill and date/status; locked notes remain excluded and defensively redacted.
  - Schedule results open an existing event detail sheet with Edit event and, when launched from the shell, Open in Schedule.

### 2.3 View models / supporting changes

- `lib/presentation/view_models/tasks_vm.dart`
  - Added `loadSafely()` for dashboard error rendering while keeping `load()` throwing for existing save/recovery semantics.
- `HomeScreen` route/back handling and shell state as above.
- No repository/schema/auth/backup/Quill/task/schedule data model was redesigned.
- No dependency was added or upgraded.

---

## 3. Task-Specific Files

**New**

- `lib/presentation/shell/app_destinations.dart`
- `lib/presentation/shell/adaptive_navigation.dart`
- `lib/presentation/shell/radial_quick_create.dart`
- `lib/presentation/views/home/widgets/home_dashboard.dart`
- `test/task01_shell_test.dart`
- `docs/rebrand/evidence/task01/` (screenshots)
- `docs/rebrand/TASK_01_HOME_ADAPTIVE_SHELL_REPORT.md`

**Modified**

- `lib/presentation/views/home/home_screen.dart`
- `lib/presentation/views/search/search_screen.dart`
- `lib/presentation/view_models/search_vm.dart`
- `lib/presentation/view_models/tasks_vm.dart`
- `lib/data/local/databases/app_drift_database.dart`
- `lib/data/repositories/schedule_repository.dart`
- `test/widget_test.dart`
- `test/notehaven_home_ux_test.dart`
- `test/notehaven_discovery_test.dart`
- `test/notehaven_navigation_resilience_test.dart`
- `test/notehaven_navigation_ux_04a_test.dart`
- `test/notehaven_responsive_ux_04a_r_test.dart`
- `test/notehaven_theme_ux_04b_test.dart`
- `test/notes_landing_ux_01a_test.dart`
- `test/notehaven_empty_states_ux_04c_test.dart`
- `integration_test/notehaven_ux_03c_native_test.dart`

The working tree already contained uncommitted Phase 5 changes before this task (theme/tokens/editor/schedule/settings etc.). Those files are not claimed as Task 01 changes except where listed above.

---

## 4. Architecture Decisions

1. **One destination model.** `AppTab` drives bottom bar, rail, drawer, route mapping and tests. No second tab configuration exists.
2. **One Scaffold.** `HomeScreen` continues to own the only shell Scaffold. Notes, Tasks and Schedule remain panes, not independent shells.
3. **Lazy keep-alive stack.** `IndexedStack` plus a `_visitedTabs` set builds a pane on first visit and keeps it mounted afterwards. This preserves scroll offsets and in-pane state without eagerly creating the heavy Schedule tab.
4. **Constraint breakpoints, never device checks.** `LayoutBuilder` width decides bottom bar/rail/extended rail. The FAB compactness uses available width, height and text scale.
5. **Controlled radial state.** The shell owns `expanded`; the FAB owns only animation and busy-action guards. This makes Back/Escape/outside/tab/search dismissal deterministic and testable.
6. **No new navigation system.** The existing `Navigator`/`MaterialApp.home` model is preserved. Browser deep links are therefore not newly enabled (see §8).
7. **No new animation/theme packages.** Existing Material animations, `AppMotion` and `MediaQuery.disableAnimations` are used.
8. **Search by repository data.** Schedule search is implemented through the existing Drift repository; no fake rows or string-type inference.

---

## 5. Acceptance Contract

| # | Requirement | Verdict | Evidence |
| :-- | :--- | :--- | :--- |
| 1 | Existing Home works with actual notes/tasks; no dead controls | PASS | Live-provider dashboard tests: notes, locked redaction, Focus Today, task toggle/write-through, note viewer, See all, Quick Access; device screenshots. |
| 2 | App bar trailing actions exactly Search and More; global search filters All/Notes/Tasks/Schedule | PASS | Shell/widget tests assert AppBar actions and both tooltips; unified search test covers three domains, all four chips, query persistence and detail opening. |
| 3 | Compact bottom nav full width, four equal tabs, no FAB reservation, divider, state/scroll preservation | PASS | Equal-width rect test (each 1/4 of 393dp), divider, no offset spacer; scroll-offset test across Notes → Tasks → Notes; shell selected semantics. |
| 4 | Radial FAB fans left/up into exactly three icon-only actions; all create flows real; dismissal/input cases pass | PASS | Geometry/distance/Semantics tests; note editor, task editor and `QuickAddScheduleSheet` tests; outside tap, Back, Escape, rapid-tap suppression, reduced-motion test; device screenshot with X close state. |
| 5 | Large layouts use adaptive navigation/content; no clipping/overflow/excess width | PASS on host widths | Rail at 600/1000/1200/1440; extended at 1200+; 1120 content cap; 85-test shell suite and 70-test responsive matrix across 320–1600dp and 1.8×/2.0× text. Runtime web/desktop not claimed. |
| 6 | Accessibility, reduced motion, screenshot matrix, analyzer/tests evidenced; no invented plugin claims | PASS (with scope notes) | Semantics tap actions/selected flags, 48dp targets, tooltips, text scale, reduced-motion test, host + device screenshots, analyzer 0, test ledger in §7. TalkBack journey and web/desktop runtime marked unverified. |

---

## 6. Screenshot Matrix

### 6.1 Host layout captures (test renderer)

Host captures use Flutter's test font, so they evidence layout/overflow rather than typography. Folder: `docs/rebrand/evidence/task01/`.

| Size / state | File |
| :--- | :--- |
| 320×568 | `320x568-home.png` |
| 360×800 | `360x800-home.png` |
| 393×852 | `393x852-home.png` |
| 430×932 | `430x932-home.png` |
| 600×960 | `600x960-home.png` |
| 768×1024 | `768x1024-home.png` |
| 1024×768 | `1024x768-home.png` |
| 1280×800 | `1280x800-home.png` |
| 1440×900 | `1440x900-home.png` |
| 393×852 dark | `393x852-dark-home.png` |
| FAB expanded | `393x852-fab-expanded.png` |
| Search — All (results) | `393x852-search-all.png` |
| Search — Tasks (results) | `393x852-search-tasks.png` |
| Compact / medium / expanded / wide notes | `01-compact-390dp.png` … `07-extended-rail-1200dp.png` |

Text-scale host checks: 320×568 @2.0, 360×800 @1.6, 393×852 @1.3, 768×1024 @1.3, 1440×900 @2.0 — all passed without overflow.

### 6.2 Android emulator captures (real fonts)

Device: `sdk_gphone64_x86_64`, Android 15/API 35, 1080×2400 physical, 420 dpi (~411×914dp). Final package versionCode 9006 (build 9006), installed with `adb install -r` on the existing isolated QA AVD `emulator-5556`; app data was preserved.

| State | File |
| :--- | :--- |
| Light Home, brand fallback (Material You disabled by user setting) | `device-home-light-final.png` |
| Dark Home | `device-home-dark.png` |
| Expanded radial FAB (X close state) | `device-fab-final.png` |
| Wide layout, 1600×1000, rail + constrained canvas | `device-wide-1600x1000.png` |
| Unified search — Tasks chip active | `device-search-tasks.png` |
| Unified search, query results | `device-search.png` |
| Earlier verification captures | `device-launch.png`, `device-home.png`, `device-home-brand.png`, `device-fab-expanded.png`, `device-clean.png` |

Device semantics dump confirmed 48dp app-bar targets, four equal bottom destinations (270dp each), selected Home flag, bounded/actionable `Quick create` (147×147 physical ≈ 56dp at 420 dpi) and actionable satellite controls. Some emulator search captures also show the host Android text-selection/accessibility overlay; it is not part of NoteHaven.

---

## 7. Verification Ledger

### 7.1 Baseline before edits

- `flutter analyze --no-pub`: **0 issues**.
- Full `flutter test --no-pub --reporter compact`: **385 passed, 10 failed**.
  - 9 × `responsive_routes_test.dart` notification-center cases; isolated rerun later passed 70/70.
  - 1 × `phase5_schedule_test.dart` S03 at the 10-minute test timeout under full-suite contention; isolated suite later passed 15/15.
- These baseline failures are recorded separately and are not attributed to Task 01.

### 7.2 After implementation

| Gate | Command | Result |
| :--- | :--- | :--- |
| Static analysis | `flutter analyze --no-pub` | **PASS — 0 issues** |
| Task 01 suite | `flutter test --no-pub test/task01_shell_test.dart` | **PASS — 18/18** |
| Task 02 suite | `flutter test --no-pub test/notes_library_task02_test.dart` | **PASS — 12/12** |
| Home UX suite | `flutter test --no-pub test/notehaven_home_ux_test.dart` | **PASS — 2/2** |
| Navigation resilience | `flutter test --no-pub test/notehaven_navigation_resilience_test.dart` | **PASS — 6/6** |
| Unified search | `flutter test --no-pub test/phase5_search_test.dart` | **PASS — 12/12** |
| Shell-focused suite | `flutter test --no-pub --concurrency=1 test/task01_shell_test.dart test/widget_test.dart test/notehaven_home_ux_test.dart test/notehaven_discovery_test.dart test/notehaven_navigation_resilience_test.dart test/notehaven_navigation_ux_04a_test.dart test/notehaven_responsive_ux_04a_r_test.dart test/notehaven_theme_ux_04b_test.dart test/notes_landing_ux_01a_test.dart test/notehaven_empty_states_ux_04c_test.dart` | **PASS — 85/85** |
| Responsive matrix | `flutter test --no-pub test/responsive_routes_test.dart` | **PASS — 70/70** |
| Schedule workflows | `flutter test --no-pub test/phase5_schedule_test.dart` | **PASS — 15/15** |
| Task integrity (regression fixed during task) | `flutter test --no-pub test/phase4_task_integrity_test.dart` | **PASS — 11/11** |
| Full host suite | `flutter test --no-pub --concurrency=1 --reporter compact` | **PASS — 408/408** |
| Formatting | `dart format` on task-touched Dart files | PASS (no analyzer changes) |
| Android build | `flutter build apk --debug --build-number 9006` | **PASS** — `build/app/outputs/flutter-apk/app-debug.apk`; SHA-256 recorded below |
| Android install | `adb -s emulator-5556 install -r app-debug.apk` | **PASS** — versionCode 9006, data preserved |
| Android smoke | Native taps/screenshots/UIAutomator tree | Home, Notes, Tasks, Schedule, drawer, More menu, search results, expanded/collapsed FAB, light/dark |

Final APK: `build/app/outputs/flutter-apk/app-debug.apk`, versionCode 9006, SHA-256 `AE9B6CE258E496C8CB3441C3374623EA7365CE0068BE811365509C2E500AAD0D`.

### 7.3 Tests added or updated

- `test/task01_shell_test.dart` (new, 15 tests)
  - Full-width equal-spaced bottom bar, 48dp targets, selected semantics and tap action.
  - Rail + 1120dp canvas at 1440.
  - Destination mapping (Home/Notes/Tasks/Schedule).
  - Radial geometry (all satellites strictly upper-left, 70–125dp from anchor, 48dp size), tooltips, outside dismissal.
  - Back, Escape and all three real create flows; rapid action suppression; reduced motion.
  - Live home notes/task toggle and persistence, private-title redaction, note viewer, See all.
  - Unified search across three domains, chips, query persistence, schedule detail, note editor, clear/no-results/Escape.
  - Text-scale overflow matrix.
  - Scroll-offset preservation across tabs.
  - Ctrl+K desktop shortcut.
  - App bar has exactly two trailing actions; More exposes real Notes/Schedule/utility actions.
  - FAB semantics node is bounded and exposes a tap action.
  - Screenshot matrix generation.
- Legacy shell/navigation tests were migrated from the removed top `TabBar` and extended FAB to the new destination keys, radial actions and rail assertions. Their behavioral coverage (drawer, Settings, vault privacy, resize persistence, empty states) was retained.

---

## 8. Residual Issues and Unverified Areas

1. **Web/desktop runtime: UNVERIFIED.** Windows and Chrome are listed by Flutter, but the app still has `dart:io` usage and a sqflite/Drift initialization path that is not configured for web/desktop. The shell is platform-safe in widget tests at 1280/1440 widths, but no web or Windows build/runtime is claimed. No web/desktop target setup was added.
2. **Browser deep links / history: NOT SUPPORTED by current architecture.** The app uses `MaterialApp.home` + imperative `Navigator`, not `GoRouter`. Android back is handled coherently; browser URL routing was not introduced.
3. **TalkBack manual journey: UNVERIFIED.** The semantics tree is exposed and tested, including actionable selected destinations, but no full TalkBack session was run.
4. **Performance profiling: NOT RUN.** Design avoids full-body rebuilds during FAB animation (animation builder scoped to the radial control) and keeps panes alive, but no DevTools profile/jank trace is claimed.
5. **Physical Android device: UNVERIFIED.** Verification used an x86_64 emulator only.
6. **Dynamic color:** The existing Material You setting is preserved with its prior default. On devices where it is enabled, wallpaper-derived accents replace the brand green; the green/ivory fallback was verified with Material You disabled in Settings. This is an intentional existing user preference, not a shell bug.
7. **Default landing:** The app still opens on Notes, per the existing notes-first product decision. Home is the first destination and is one tap away; this task did not change the launch tab.
8. **Home empty state** has a real “Create your first note” CTA, but the host suite’s fixture is pre-seeded, so this exact Home empty flow was inspected in code and covered indirectly by the existing Notes empty-state suites rather than a dedicated end-to-end test.
9. **Visible bottom-bar labels:** The compact bar is icon-only to match the approved reference; labels are available as tooltips and semantics. The rail uses permanent labels.
10. **No commit/push/release** was performed. The working tree also contains pre-existing uncommitted Phase 5 changes that this task did not author.

---

## 9. Final Note

The reference image was used for hierarchy and brand direction only. No screenshot crop, phone frame, fake status bar, sample date, or sample note/task text is rendered by the implementation. All displayed records come from the app's live repositories, and all creation/search/navigation actions resolve to existing NoteHaven flows.
