# NoteHaven Design Signature: The Quiet Journal

> **Current authority:** This file preserves the Phase 1–4 design history. Section 11 records the Phase 5 contract and current verification; it supersedes earlier status and font-verification statements where they differ. The original Claude/Gemini audits and eight reference screenshots were not available in the Phase 5 workspace.

**Document Version:** 2.2.0<br>
**Phase:** UI Modernization Phases 1–5<br>
**Date:** November 2026<br>
**Audited Baseline Commit:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`<br>
**Historical Phase 2 Milestone Commit:** `69ed83e18a8041c2c3116a445cb495db838b9759` (`69ed83e`)<br>
**Current Phase 5 source revision:** See the final local SHA in [HANDOFF.md](HANDOFF.md) and the delivery response.<br>
**Project:** `A:\Android Flutter\digital_memory`<br>
**Status:** Quiet Journal contract retained; current Phase 5 status in Section 11<br>

---

## 1. Product Vision & Emotional Brand Signature

### 1.1 Signature Title
**The Quiet Journal**

### 1.2 Brand Feeling & Emotional Pillars
NoteHaven provides an intentional digital sanctuary for thoughts, commitments, and daily rhythm. Its visual and interaction language balances three core feelings:
1. **Warm like a personal journal:** An organic, grounded atmosphere evoking archival paper, unhurried typography, and gentle tactile cards rather than sterile utilitarian grids.
2. **Effortless like a quick note:** Rapid capture with minimal cognitive overhead. A single tap transitions directly from thought to persistent record, with automated title autofocus and zero-friction category triage.
3. **Reliable like a trusted organizer:** Predictable structure where tasks, schedule blocks, and notes coexist with absolute local-first privacy, deterministic backup verification, and biometric security.

### 1.3 Tactile Philosophy: "Paper-Like is a Feeling, Not a Texture"
Paper-like design in NoteHaven is strictly non-skeuomorphic:
- **No literal skeuomorphism:** No synthetic leather stitching, fake folded page corners, skeuomorphic binder rings, or heavy noise grain textures that degrade rendering performance.
- **Atmospheric paper qualities:**
  - **Color temperature:** Unbleached, warm off-white reading surfaces (`#F7F6F2` canvas in light mode) and deep carbon obsidian (`#191C1B` in dark mode) that reduce optical glare.
  - **Typographic breathing room:** Relaxed paragraph line-height ($1.56\times$) mimicking editorial book typography.
  - **Tactile depth:** Subtly warm 1px borders (`outlineVariant` at 35% alpha in light, 40% in dark) paired with soft ambient diffusion (`blurRadius: 10`, alpha `0.05`), providing cards with a physical "resting on a wooden desk" presence.

---

## 2. Multi-Tier Theme Architecture & Precedence Contract

NoteHaven enforces a deterministic three-tier theme hierarchy that preserves full Material 3 compliance, device-level wallpaper color matching (Android 12+), and user appearance preferences:

```mermaid
flowchart TD
    Tier1["Tier 1: Explicit User Accent\n(AppSettingsViewModel highlightColor)\nOverrides all automatic palette seeds"] --> Resolution
    Tier2["Tier 2: Platform Dynamic Palette\n(DynamicColorBuilder Material You on Android 12+)\nWallpaper-derived tonal palette"] --> Resolution
    Tier3["Tier 3: NoteHaven Brand Seed Fallback\n(#276863 Pine Teal Identity)\nWarm Canvas #F7F6F2 / Carbon Obsidian #191C1B"] --> Resolution
    Resolution["Resolved ColorScheme & ThemeData\nDerived via AppTheme.light / AppTheme.dark\nOverlayed with QuietJournalTokens.fromScheme"]
```

### Precedence Hierarchy Rules
1. **Rule 1 (User Custom Accent):** If the user selects an explicit accent color in `Settings -> Appearance` (`highlightColor != null`), `ColorScheme.fromSeed(seedColor: highlightColor)` generates the palette. User choice is supreme.
2. **Rule 2 (Platform Dynamic Color):** If no custom accent is chosen and `useDynamicColor == true` on Android 12+, system wallpaper schemes (`lightDynamic` / `darkDynamic`) provide the palette.
3. **Rule 3 (Quiet Journal Brand Fallback):** When dynamic color is disabled or unsupported, the canonical Quiet Journal palette takes effect, seeded from Pine Teal (`#276863`) on warm alabaster (`#F7F6F2`) and carbon obsidian (`#191C1B`).
4. **Rule 4 (Display Safety Guard):** Custom canvas (`canvasColor`) and text (`textColor`) preferences are verified via `_resolveAppearance` to ensure minimum contrast ($\ge 4.5:1$) before application, preventing unreadable UI states without mutating stored preferences.

---

## 3. Semantic Color Palette

### 3.1 Light Mode Palette (Warm Alabaster Canvas)

| Role | Semantic Token | Hex Code | Contrast Ratio | Usage in NoteHaven |
| :--- | :--- | :---: | :---: | :--- |
| **Surface** | `colorScheme.surface` | `#F7F6F2` | 14.1:1 vs text | Primary scaffold background, main reading paper canvas |
| **Surface Container Lowest** | `colorScheme.surfaceContainerLowest` | `#FFFFFF` | — | Pure white highlights, editor media cards |
| **Surface Container Low** | `colorScheme.surfaceContainerLow` | `#F5F2EB` | — | Search input fill, pinned note card surface |
| **Surface Container** | `colorScheme.surfaceContainer` | `#EFECE5` | — | Standard note card surface, bottom sheet background |
| **Surface Container High** | `colorScheme.surfaceContainerHigh` | `#E9E6DF` | — | Dialog background, active filter pill fill |
| **Surface Container Highest** | `colorScheme.surfaceContainerHighest` | `#E3DFD8` | — | Search bar background, attachment thumbnail border |
| **On Surface (Ink)** | `colorScheme.onSurface` | `#202A28` | 14.1:1 (AAA) | High-contrast note titles, section headers, primary icons |
| **On Surface Variant** | `colorScheme.onSurfaceVariant` | `#524C46` | 6.8:1 (AAA) | Snippet body text, timestamps, secondary navigation labels |
| **Outline** | `colorScheme.outline` | `#857F78` | 3.2:1 (UI) | Input borders, active selection boundaries |
| **Outline Variant** | `colorScheme.outlineVariant` | `#D8D2C9` | — | 1px card boundaries (`outlineVariant.withValues(alpha: 0.35)`) |
| **Primary (Pine Teal)** | `colorScheme.primary` | `#276863` | 5.8:1 (AA) | Extended FAB, active TabBar indicator, checked checkboxes |
| **On Primary** | `colorScheme.onPrimary` | `#FFFFFF` | 5.8:1 (AA) | Text and icon inside Primary FAB and primary buttons |
| **Primary Container** | `colorScheme.primaryContainer` | `#D5E8E4` | — | Selected category chip fill, folder badges |
| **On Primary Container** | `colorScheme.onPrimaryContainer` | `#04201F` | 11.2:1 (AAA) | Text/icons on primary container chips |
| **Error** | `colorScheme.error` | `#BA1A1A` | 5.1:1 (AA) | Destructive actions, trash confirmations, alarm alerts |
| **On Error** | `colorScheme.onError` | `#FFFFFF` | 5.1:1 (AA) | Text on error snackbars and dialog buttons |

### 3.2 Dark Mode Palette (Carbon Obsidian & Mint Accent)

| Role | Semantic Token | Hex Code | Contrast Ratio | Usage in NoteHaven |
| :--- | :--- | :---: | :---: | :--- |
| **Surface** | `colorScheme.surface` | `#191C1B` | 12.8:1 vs text | Scaffold background, dark reading canvas |
| **Surface Container Lowest** | `colorScheme.surfaceContainerLowest` | `#141716` | — | Deep background wells |
| **Surface Container Low** | `colorScheme.surfaceContainerLow` | `#1F2221` | — | Standard card fill in dark mode |
| **Surface Container** | `colorScheme.surfaceContainer` | `#252827` | — | Elevated cards, contextual bottom sheets |
| **Surface Container High** | `colorScheme.surfaceContainerHigh` | `#2B2E2D` | — | Dialogs, search bar in dark mode |
| **Surface Container Highest** | `colorScheme.surfaceContainerHighest` | `#363938` | — | Selected chip fill, hover surfaces |
| **On Surface** | `colorScheme.onSurface` | `#E8E4DE` | 12.8:1 (AAA) | High-contrast note titles and headlines |
| **On Surface Variant** | `colorScheme.onSurfaceVariant` | `#A8A39C` | 6.2:1 (AAA) | Body snippets, timestamps, subheadings |
| **Outline Variant** | `colorScheme.outlineVariant` | `#484540` | — | 1px card borders in dark mode (`withValues(alpha: 0.4)`) |
| **Primary (Mint)** | `colorScheme.primary` | `#95D4CE` | 8.4:1 (AAA) | Active tab indicators, checked items, FAB accent |
| **On Primary** | `colorScheme.onPrimary` | `#003737` | 8.4:1 (AAA) | Text and icon on primary elements in dark mode |
| **Primary Container** | `colorScheme.primaryContainer` | `#164E4E` | — | Selected category pill background in dark mode |
| **On Primary Container** | `colorScheme.onPrimaryContainer` | `#B0EFE9` | 9.4:1 (AAA) | Text/icons on primary container chips |

### 3.3 ThemeExtension Implementation (`QuietJournalTokens`)
To provide tactile paper depth and container variants that Material 3 cannot natively express without overriding platform semantics, NoteHaven registers a custom `ThemeExtension<QuietJournalTokens>` in `AppTheme`:

- **Location:** [`lib/core/constants/app_tokens.dart`](file:///A:/Android%20Flutter/digital_memory/lib/core/constants/app_tokens.dart)
- **Dynamic Derivation:** Implemented via `QuietJournalTokens.fromScheme(ColorScheme scheme)` to automatically adapt when wallpaper dynamic color or user custom colors are active:
  - `warmPaperSurface`: resolves to `scheme.surface`.
  - `cardBorderColor`: resolves to `scheme.outlineVariant.withValues(alpha: dark ? 0.4 : 0.35)`.
  - `ambientShadowColor`: resolves to `dark ? Colors.transparent : scheme.onSurface.withValues(alpha: 0.05)`.
  - `cardRadiusList`: `AppRadii.lg` (16dp).
  - `cardRadiusGrid`: `AppRadii.xl` (20dp).
  - `bottomSheetRadius`: `AppRadii.sheet` (24dp).
- **Access Pattern:** `Theme.of(context).extension<QuietJournalTokens>() ?? QuietJournalTokens.fromScheme(colors)`

---

## 4. Typography Hierarchy & Rhythm

Typography is anchored on native Android **Roboto** with dynamic fallback to Google Fonts, engineered to accommodate text scaling factors up to $2.0\times$ without truncating critical labels or throwing `RenderFlex` exceptions.

| Text Style | Size | Weight | Line Height | Letter Spacing | Concrete Application |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Display Large** | `32sp` | 600 | `40sp` | `-0.25px` | Greeting headers, milestone metrics |
| **Headline Medium** | `24sp` | 700 | `32sp` | `-0.40px` | Note editor title input (borderless, single/multiline, line-height 1.33) |
| **Headline Small** | `20sp` | 700 | `28sp` | `0.00px` | Section titles (`Pinned`, `Recent notes`, `Tasks`) |
| **Title Medium** | `17sp` | 600 | `24sp` | `0.15px` | NoteCard title in grid and list view |
| **Title Small** | `15sp` | 600 | `20sp` | `0.10px` | Modal sheet section titles, list group headers |
| **Body Large** | `16sp` | 400 | `25sp` | `0.25px` | Note editor long-form text canvas ($1.56\times$ leading) |
| **Body Medium** | `14sp` | 400 | `21sp` | `0.20px` | NoteCard content preview snippets ($1.50\times$ leading) |
| **Body Small** | `12sp` | 400 | `16sp` | `0.40px` | Secondary metadata, file sizes, subtask details |
| **Label Large** | `14sp` | 600 | `20sp` | `0.10px` | Extended FAB label ("New note"), primary action buttons |
| **Label Medium** | `12sp` | 600 | `16sp` | `0.50px` | Category chips (`Personal`, `Work`, `Ideas`) |
| **Label Small** | `11sp` | 500 | `14sp` | `0.50px` | Relative timestamps, status badges |

---

## 5. Geometry, Radii, Elevation & Spacing

### 5.1 Unified Radii Scale
```
[ 4dp: xs ]  --> [ 8dp: sm ]  --> [ 12dp: md ] --> [ 16dp: lg ] --> [ 20dp: xl ] --> [ 24dp: sheet ] --> [ 9999dp: Full ]
 Status / Tab     Category         Media / Logo     List Cards /      Grid Cards /     All 18 Bottom       Pills, FAB,
  Markers          Chips          Thumbnails        Search Box        System Dialogs      Sheets           Drawer Tiles
```

- **`xs` (4dp):** Status indicator pills, scroll thumb indicators.
- **`sm` (8dp):** Category badges, tag chips (`BorderRadius.circular(8)`).
- **`md` (12dp):** Media attachments, image preview tiles, drawer logo.
- **`lg` (16dp):** Note cards in List View, search input containers, snackbars, task tiles.
- **`xl` (20dp):** Note cards in Masonry Grid View, system dialogs (`AppRadii.dialogRadius`).
- **`sheet` (24dp):** **Unified Modal Bottom Sheets** (`AppRadii.sheetTopRadius`).
- **`full` (9999dp):** Pill buttons, circular action buttons, Extended FAB, drawer items.

### 5.2 Elevation & Shadow Physics
- **Ambient Tactile Diffusion:** Soft, paper-like shadow that eliminates dark harsh drop shadows:
  ```dart
  boxShadow: [
    BoxShadow(
      color: ambientShadowColor,
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ]
  ```

---

## 6. Motion & Accessibility Standards

### 6.1 Purposeful Motion & Reduced-Motion Principle
- **Durations:** Fast micro-interactions ($180\text{ ms}$), standard transitions ($200\text{ ms}$), FAB animations ($220\text{ ms}$), modal sheets ($250\text{ ms}$).
- **Accessibility Guarantee:** All animated components dynamically evaluate `AppMotion.effective(context, duration)` to collapse to `Duration.zero` when system accessibility disables animation.

### 6.2 Responsive Navigation Invariant: Top TabBar & Slide-out Drawer
- **Strict Constraint:** The top `TabBar` (4 tabs: `All`, `Notes`, `Tasks`, `Schedule`) and slide-out `_AppDrawer` are retained across **all display widths** (320dp to 1600dp+).
- **Permanent Exclusion:** `NavigationRail` is permanently excluded.

---

## 7. EGM Design Contract Critique & Resolution

### 7.1 Independent Critique Findings

| ID | Review Target | Critique Finding | Severity | Resolution & Architectural Remedy |
| :---: | :--- | :--- | :---: | :--- |
| **EGM-01** | **Color Token Scattering** | Direct scattering of raw color literals (`#F7F6F2`, `#276863`) across screen widgets creates fragmented styling and breaks Material You dynamic wallpaper support. | **BLOCKING** | **RESOLVED:** All colors centralized within `ColorScheme` in `app_theme.dart` and derived dynamically via `QuietJournalTokens.fromScheme(scheme)`. Zero raw color literals in widget code. |
| **EGM-02** | **User Personalization Reset** | Overriding themes without honoring existing user settings risks wiping stored highlight color, custom canvas, text color, and font scaling choices. | **BLOCKING** | **RESOLVED:** `_buildScheme` strictly honors `highlightColor != null` as top priority. `_resolveAppearance` guarantees user custom canvas and text colors are preserved with display-safety contrast checks. |
| **EGM-03** | **Font Selection Divergence** | Claiming `Inter` without bundling or verifying actual rendering causes font mismatch where Settings displays 'Inter' while device renders system fallback. | **BLOCKING** | **RESOLVED:** Verified `Roboto` as canonical default; `GoogleFonts` provides dynamic typography loading without introducing unapproved font bundle bloat. |
| **EGM-04** | **NavigationRail Confusion** | Historical documentation and older PRDs suggested injecting a side `NavigationRail` at $\ge 900\text{ dp}$. | **CRITICAL** | **RESOLVED:** Zero NavigationRail invariant strictly locked across all viewports (320dp–1600dp). Top TabBar and Drawer preserved universally. |
| **EGM-05** | **Dead Theme Controller** | An unreferenced `theme_controller.dart` file using `FlexColorScheme` created dual-authority confusion. | **MODERATE** | **RESOLVED:** Deleted `lib/core/themes/theme_controller.dart`. `AppTheme` is established as the sole, single theme authority. |

---

## 8. UI Modernization Phase 2: Shared Shell, Contextual Creation & Overlay Reliability

### 8.1 Shared AppBar Architecture
- **Unified Header Identity:** The top AppBar maintains a steady, non-jumping title across all four primary tabs: `Text('NoteHaven', style: TextStyle(fontWeight: FontWeight.w700))`.
- **Context-Aware Action Hygiene:**
  - Grid/Masonry toggle and Note Sort action appear strictly on the **Notes** tab (`_tabController.index == 1`).
  - "Today" jump button appears strictly on the **Schedule** tab (`_tabController.index == 3`).
  - Duplicate, cluttering popup menu items (`Backup`, `Sort`, `Settings`) removed from the AppBar.
- **Search Affordance Placement:**
  - Search trigger is placed at the top of pane bodies rather than inside the AppBar, eliminating jumpy layout recalculations when switching between `All` and `Notes`.
  - Contextual search hints:
    - `_AllPane`: `'Search notes and tasks'`
    - `_NotesPane`: `'Search notes'`
    - `_TasksPane`: `'Search tasks'`
    - `ScheduleTab`: No fake search bar.

### 8.2 TabBar Ripple & Highlight Normalization (U3)
- **Geometry & Indicators:**
  - `indicatorSize: TabBarIndicatorSize.label` with curved capsule underline.
  - `dividerColor: Colors.transparent` removes the harsh grey baseline divider line.
  - `splashBorderRadius: BorderRadius.circular(20)` encapsulates touch ripples within pill geometry.
- **Touch Overlays:**
  - `overlayColor` configured with `WidgetStateProperty.resolveWith` using `primary.withValues(alpha: 0.12)` for hover/focused/pressed states.
  - Completely eliminates rectangular grey selection artifacts and boxy splash squares across all themes.

### 8.3 Contextual Segmented Creation Pill (U1, U8)
- **Physical Construction:**
  - Replaces clumsy dual-FAB layouts with a single cohesive segmented pill control.
  - Outer container: `Material` with `StadiumBorder`, elevation `3.0`, and primary container background.
  - Vertical divider: 24dp high subtle divider (`outlineVariant` at 30% alpha) cleanly separating actions.
- **Primary Action (Left):**
  - Contextual `FloatingActionButton.extended` with elevation 0.
  - Dynamically updates icon and label per active tab:
    - Tab 0 (`All`): `New note` (`Icons.edit_outlined`)
    - Tab 1 (`Notes`): `New note` (`Icons.edit_outlined`)
    - Tab 2 (`Tasks`): `New task` (`Icons.add_task_outlined`)
    - Tab 3 (`Schedule`): `New schedule` (`Icons.event_outlined`)
  - Direct 1-tap dispatch to the relevant editor.
- **Secondary Speed-Dial Trigger (Right):**
  - Attached `FloatingActionButton.small` with `Icons.keyboard_arrow_up_rounded` and tooltip `'More creation options'`.
  - Opens `_showCreationOptions` modal bottom sheet (`BorderRadius.vertical(top: Radius.circular(24))`).
  - Accessible vertical `ListTile` rows with clear iconography:
    - `Text note` (`Icons.description_outlined`)
    - `Task` (`Icons.check_circle_outline`)
    - `Schedule event` (`Icons.calendar_today_outlined`)
  - Guards against multi-tap race conditions and double-dispatch; zero unverified checklist schemas.

### 8.4 Dynamic Layout Clearance Contract (U6)
- **Mathematical Inset Formula:**
  - Standard FAB clearance formula:
    $$\text{Clearance} = (56.0 \times \text{textScaler}) + 32.0 + \text{viewPadding.bottom}$$
- **Application Across Panes:**
  - `_AllPane`, `_NotesPane`, and `_TasksPane`: `SliverToBoxAdapter(child: SizedBox(height: _fabClearance(context)))` at the foot of each scroll view.
  - `ScheduleTab`: Timeline scroll view and empty state padding dynamically include `(56.0 + 32.0 + bottomInset)`.
  - Guarantees zero content occlusion behind the floating creation pill on any device or orientation.

### 8.5 Overlay Reliability & Inexact Alarm Notice Suppression (U2)
- **Cold-Start Warning Hygiene:**
  - Filtered out `Exact alarms are unavailable` from `tasksVm.synchronizationWarning` upon task save and application startup.
  - Android 14+ default inexact alarm scheduling no longer triggers noisy warning banners.
- **Toast Clearance:**
  - Verified `SnackBarBehavior.floating` with rounded corners (`AppRadii.lg`) lifting cleanly above the segmented FAB.

### 8.6 Drawer Navigation Standard & Completeness (U10)
- **Visual Grouping & Touch Targets:**
  - Group headers: `Workspace` and `Personal & Preferences`.
  - All navigation destinations formatted as 28dp pill `ListTile` items with min 48dp touch heights.
- **Route Completeness:**
  - Connects real application routes without dead ends:
    - `File Manager`: `/attachments` (`AttachmentsScreen`)
    - `Private notes`: `/private` (`LockedNotesPage` / Vault)
    - `Reminders`: `/reminders` (`NotificationCenterScreen`)
    - `Settings`: `/settings` (`SettingsScreen`)
    - `About`: `/about` (`AboutScreen`)
- **Strict Invariant Maintained:** Zero `NavigationRail` injected across any viewport width (320dp to 1600dp).

---

## 9. UI Modernization Phase 3: Notes-First Dashboard, Content Discovery & Empty-State Polish

### 9.1 Notes-First Dashboard Architecture (U7)
- **Sliver Sequencing:**
  - Placed **Recent notes** immediately beneath the search pill at the top of the All dashboard, prioritizing personal thought capture over utility widgets.
  - Positioned **Focus now** (priority and near-due tasks) directly below Recent notes, maintaining daily productivity rhythm.
  - Relocated **Quick access** utilities (File Manager and Private Vault) to the bottom of the feed.
- **Section Header Standardization:**
  - Implemented unified `_DashboardSectionHeader` widget across all dashboard sections.
  - Provides semantically tagged header text (`titleMedium`, 700 weight), optional secondary subtitle, and trailing action controls (`View all`, `Open tasks`, `done_all`, sort menu).
- **Human Greeting Voice:**
  - Eradicated generic "explorer" language. Dynamic time greeting returns neutral, warm copy (`Good morning`, `Good afternoon`, `Good evening`, `Good night`).
  - Subtitle emphasizes calm personal journal utility: *"Your quiet space for notes, tasks, and daily focus."*
- **Consolidated Utilities & Removal of "Setup" (U7):**
  - Removed the oversized "Setup" card from dashboard metrics.
  - Merged conflicting, redundant privacy entry points into a single, compact `_QuickAccessCard` for Private Vault.
  - Real, accurate counts: displays `$attachmentsTotal attached files` and accurate locked note count.

### 9.2 Content Discovery & NoteCard Refinement
- **Legibility Hierarchy:**
  - Title: 2 lines maximum with ellipsis, high-contrast headline ink.
  - Readable Preview: Added 2-line plain-text snippet preview in List view ($1.4\times$ leading) matching Grid view scannability.
  - Category Badge: Compact 8dp pill badge with `secondaryContainer` styling.
  - Date Stamp: Localized relative/abbreviated date stamp alongside category.
  - Attachments Metadata: Clean badges indicating file types (`PDF`, `Image`, etc.) and overflow indicators (`+N more`).
- **Defense-in-Depth Redaction:**
  - Locked notes completely suppress titles, body previews, category tags, and attachment counts from both widget tree and accessibility semantics tree.
- **Category Filter Roadmapping:**
  - Confirmed that `HomeViewModel` does not currently maintain category filtering state.
  - Per specification, category filter chips were not added as non-functional decorative UI, and category filtering has been formally logged as a future architecture enhancement.

### 9.3 Empty-State Polish & Single Creation CTA (U14)
- **Visual Design:**
  - Calm Quiet Journal circular illustration badge (40dp icon in soft primary circle with 1.5px border).
  - Single, definitive headline: *"Every thought starts somewhere."*
  - Warm editorial guidance: *"Capture an idea, write a thought, or save something worth remembering."*
- **Single CTA Rule:**
  - Only one prominent New Note CTA is rendered (`FilledButton.icon(label: 'Create your first note')`), harmonizing with the persistent creation FAB.
  - On the All dashboard, an inline empty state (`_RecentNotesDashboardEmpty`) offers a quiet, compact row with a subtle "Write" button without duplicating full-page empty state chrome.

### 9.4 Purposeful Motion & Tactile Feedback
- **Ink Feedback:** Explicit `splashColor` (10% primary) and `highlightColor` (5% primary) applied to card surfaces.
- **Shimmer Compliance:** Shimmer animations in skeleton states explicitly query `MediaQuery.disableAnimationsOf(context)` and collapse under reduced motion.
- **Container Transitions:** Note preview routes open via smooth fade-through `OpenContainer` transitions.

---

## 10. UI Modernization Phase 4: Tasks, Calendar, Agenda & Event Interaction

### 10.1 Tasks Scan Hierarchy & Interaction Flow (U12)
- **Primary Creation Action & Clutter Removal (U1, U12):**
  - Eliminated the three-way New Task CTA duplication (banner CTA, inline header button, and floating action button).
  - Primary creation is unified under the persistent segmented FAB (`'New task'` contextual action), keeping the list clean and focused.
- **Filter Row & Live Counts Consolidation:**
  - Consolidated the overlapping `Done` filter and `Show completed` switch row into a single horizontal, scrollable filter chip row.
  - Filter chips provide real-time counts: `All (N)`, `Pending (N)`, `Done (N)`, `Priority (N)`.
  - Non-wrapping horizontal scroll ensures zero layout clipping on narrow mobile viewports (down to 320dp).
- **Task Row Scan Hierarchy:**
  - **Checkbox:** 26dp tactile circular checkbox with smooth check animation and distinct completion styling.
  - **Title:** High-contrast `titleMedium` / `bodyMedium` ink; strikethrough with muted opacity when completed.
  - **Priority Badge:** High-priority badge (`'High'`) rendered in soft `errorContainer` / warning tone when task priority is elevated.
  - **Due Date & Overdue Warning:** Formatted date stamp; dynamically highlighted in `colors.error` when past due, with urgent flag icon.
  - **Subtasks Progress:** Discrete progress badge (`X/Y` completed) shown only when subtasks exist.
  - **Linked Note Indicator:** Discrete note pill (`Icons.description_outlined`, `'Note'`) displayed when the task is associated with a note.
- **Reversible Task Completion (Undo SnackBar):**
  - Toggling a task immediately completes/re-activates it and surfaces a floating `SnackBar` with an `'Undo'` action.
  - Tapping `'Undo'` writes the captured pre-toggle state with `tasksVm.setComplete(task.id, wasCompleted)`. It must not toggle from a stale `Task` snapshot, since that can leave the task completed.
- **Distinct Empty State Hierarchy (U14):**
  - **True Empty (`_EmptyTasks`):** Shown when the user has zero tasks in the system. Features Quiet Journal circular checklist badge, warm headline (*"No tasks yet"*), editorial guidance, and a prominent `'Create your first task'` CTA.
  - **Filtered Empty (`_FilteredEmptyTasks`):** Shown when a filter returns zero matches (e.g. all pending tasks completed, or no priority tasks). Displays an encouraging status (*"All caught up!"*, *"No completed tasks"*, etc.) with a helpful `'View all tasks'` button. Strictly omits "Create your first task" to prevent misleading user expectations.

### 10.2 Streamlined Schedule Layout & Calendar Header (U9, U13)
- **Inverted Header & Calendar Hierarchy (U9):**
  - Relocated `TableCalendar` directly below the Schedule tab title and view mode toggle, ABOVE all secondary summary metrics and filter controls.
  - First agenda item / timeline hour is immediately visible above the fold on standard mobile displays (360dp–400dp height) without requiring scrolling.
- **Consolidated Legend & Filter Chips:**
  - Removed repeated zero-count badges (`_CountChip`) and redundant summary text (`_SummaryStrip`).
  - Implemented a unified horizontal `_LegendChip` strip showing live counts only when non-zero (`Events (N)`, `Tasks (N)`, `Reminders (N)`, `Focus (N)`), plus a toggle chip for `'Hide completed'`.
- **Terminology Harmonization (U13):**
  - Standardized "Event" as the user-facing term for calendar schedule items (`_AgendaItemType.schedule`).
  - Schedule tab FAB displays `'New event'` consistently across the application shell.
  - Preserved the tab label `'Schedule'` for structural routing stability.
- **Contrast & Legibility Compliance (U4):**
  - Guaranteed $\ge 4.5:1$ contrast for past dates, inactive calendar days, and legend labels in both light and dark themes.
  - Color-coded agenda chips:
    - Events: `colors.primary`
    - Tasks: `colors.secondary`
    - Notes / Reminders: `colors.tertiary`
    - Focus Blocks: `colors.primaryContainer`
- **Dynamic "Now Line" Time Indicator:**
  - Added an active "Now line" (horizontal colored indicator bar with glowing dot) in `_ScheduleDayView` when viewing today during active daily hours (6 AM to 10 PM).
  - Automatically calculates vertical offset based on the current hour and minute for instant temporal orientation.

---

## 11. Phase 5 Final Contract Update — 2026-11-05

This section is the current contract for the source candidate completed in Phase 5. It adds to the historical decisions above and does not authorize feature or data-model work.

### 11.1 Theme Authority and Stored Preference Precedence

- `AppTheme` owns semantic light/dark `ThemeData` and derives component colors from `ColorScheme`; widgets should not scatter the four brand candidates as local paint literals.
- The light surface candidate is `#F7F6F2`; Pine Teal seed is `#276863`; mint accent candidate is `#95D4CE`; reading ink candidate is `#202A28`. Dark surfaces remain carbon-like. These are scheme inputs, not promises that every derived role equals a literal.
- `ThemeMode.system`, `light`, and `dark` remain persisted and unchanged. A saved user accent overrides automatic palette selection. With Material You enabled and a platform scheme available, that scheme is used; otherwise the Pine Teal brand fallback is derived. Saved canvas/text overrides remain applied through the existing contrast-aware resolver.
- The persisted `use_dynamic_color` setting defaults to `true` when absent, preserving the behavior existing installs had before the toggle was added. No saved appearance preference is reset.
- `QuietJournalTokens` remains limited to paper border/shadow and geometry that Material 3 does not represent. Do not add another `ThemeExtension` without a genuine cross-component need.

### 11.2 Typography and Font Availability

- Roboto is the verified default and the only font family with a rendered Quill assertion in the Phase 5 host suite. The saved font-size multiplier composes with the platform `TextScaler`.
- The six existing Google Fonts-backed choices remain in Settings and remain passed through the shared theme. Their actual glyph rendering and offline delivery are **DEFERRED**: no bundled assets were added and no final-device font journey was available. The picker lists plain names and does not request all font files merely by opening the sheet.
- No font package or font assets were added. Do not claim the six non-Roboto faces are verified until the actual rendering and delivery path has evidence.

### 11.3 Motion and Shared UI Invariants

- `AppMotion.effective(context, duration)` is the shared duration gate; the production app theme transition uses zero duration when reduced motion is enabled. Repeating skeleton shimmer stays static in reduced-motion mode.
- Material page routes, dialogs, sheets, snackbars, date/time pickers, and the PIN dialog receive an `AnimationStyle.noAnimation` override when Flutter reports reduced motion. Their normal Material behavior remains in place otherwise. The selected overrides are covered by `phase5_reduced_motion_test.dart`.
- Emil Kowalski is the primary motion lens (purposeful restraint); Jakub Krehel is secondary (consistent production behavior); Jhey Tompkins is selective for action affordances. No new decorative loops or entrance choreography are part of the signature.
- The Schedule visibility chips wrap to the available width so Focus and Hide completed remain visible without a horizontal swipe at compact sizes. The 320dp/2× text viewport is covered by a focused regression.
- Keep the four workspace tabs and Drawer. Do not add NavigationRail.
- Keep the shared contextual creation control and existing creation handlers; preserve notes, tasks, events, vault, routes, reminders, and persisted behavior.
- Do not add a second task-creation CTA inside the All dashboard Focus empty state; task creation remains discoverable through the shared menu and the `Open tasks` navigation action.
- Current U1–U17 disposition and residual risks are in `QA_MATRIX.md` Section 4. Current EGM review and drift evidence are in [`evidence/phase5/goldfish_review_report.md`](evidence/phase5/goldfish_review_report.md) and [`2026-11-05_DRIFT_REPORT.md`](2026-11-05_DRIFT_REPORT.md).

### 11.5 Motion audit — 2026-11-06

The full per-lens audit is [digital-memory-2026-11-06.html](../../motion-audits/digital-memory-2026-11-06.html). It records zero Critical or Important motion findings and one remaining device-verification opportunity: exercise Android's system Reduce Motion setting. ARTEMIS execution and a physical-device journey were unavailable, so the host tests do not replace that check.

### 11.4 Evidence Boundary

The supplied Phase 5 files were transcripts rather than the original Claude/Gemini audit documents or eight phone screenshots. Final-source Android captures are emulator-only and use synthetic QA content; the README identifies their device and limits. They do not establish physical-device, ARTEMIS, private-content authorization, or release acceptance.

*End of NoteHaven Design Signature.*
