# NoteHaven Design Signature: The Quiet Journal

**Document Version:** 1.4.0  
**Phase:** Phase 5 — Tasks, Schedule, Sheets, Navigation & Personalization  
**Date:** November 2026  
**Audited Baseline Commit:** `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`  
**Implemented Milestone Commit:** `c2426ed`  
**Project:** `A:\Android Flutter\digital_memory`  
**Execution Mode:** Notes Landing, Search & Content Discovery implemented; full discovery, landing, empty-state, and responsive suites (106/106) passing.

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
  - **Color temperature:** Unbleached, warm off-white reading surfaces (`#FBF9F5` in light mode) and deep carbon obsidian (`#191C1B` in dark mode) that reduce optical glare.
  - **Typographic breathing room:** Relaxed paragraph line-height ($1.56\times$) mimicking editorial book typography.
  - **Tactile depth:** Subtly warm 1px borders (`outlineVariant` at 35% alpha) paired with soft ambient diffusion (`blurRadius: 10`, alpha `0.05`), providing cards with a physical "resting on a wooden desk" presence.

---

## 2. Multi-Tier Theme Architecture

NoteHaven enforces a three-tier theme hierarchy that preserves full Material 3 compliance, device-level wallpaper color matching (Android 12+), and user appearance preferences:

```mermaid
flowchart TD
    Tier1["Tier 1: Dynamic Color (Android 12+)\nDynamicColorBuilder\nWallpaper-derived Material You Tonal Palette"] --> Resolution
    Tier2["Tier 2: Brand Fallback Scheme\nQuiet Journal Pine Teal Seed (#2D6A6A)\nWarm Alabaster Surface (#FBF9F5)"] --> Resolution
    Tier3["Tier 3: User Personalization Layer\nAppSettingsViewModel (Canvas, Highlight, Font Scale, Font Family)"] --> Resolution
    Resolution["Resolved ThemeData\nApplied to NoteHaven Flutter Widgets"]
```

1. **Tier 1 (Android 12+ Material You Dynamic Color):** When `DynamicColorBuilder` provides system wallpaper schemes (`lightDynamic` / `darkDynamic`), NoteHaven harmonizes UI elements with the user's OS palette.
2. **Tier 2 (Quiet Journal Pine Teal Seed & Warm Canvas):** When dynamic color is unavailable or disabled, the canonical Quiet Journal palette takes effect, seeded from Pine Teal (`#2D6A6A`) anchored on warm alabaster surfaces.
3. **Tier 3 (User Personalization Overlays):** User overrides in `AppSettingsState` (explicit highlight color, custom canvas color, font scale, or font family) overlay cleanly onto the active `ThemeData`.

---

## 3. Semantic Color Palette

### 3.1 Light Mode Palette (Warm Alabaster Canvas)

| Role | Semantic Token | Hex Code | Contrast Ratio | Usage in NoteHaven |
| :--- | :--- | :---: | :---: | :--- |
| **Surface** | `colorScheme.surface` | `#FBF9F5` | 13.5:1 vs text | Primary scaffold background, main reading paper canvas |
| **Surface Container Low** | `colorScheme.surfaceContainerLow` | `#F5F2EB` | — | Search input fill, pinned note card surface |
| **Surface Container** | `colorScheme.surfaceContainer` | `#EFECE5` | — | Standard note card surface, bottom sheet background |
| **Surface Container High** | `colorScheme.surfaceContainerHigh` | `#E9E6DF` | — | Dialog background, active filter pill fill |
| **Surface Container Highest** | `colorScheme.surfaceContainerHighest` | `#E3DFD8` | — | Search bar background, attachment thumbnail border |
| **On Surface** | `colorScheme.onSurface` | `#1D1C1A` | 13.5:1 (AAA) | High-contrast note titles, section headers, primary icons |
| **On Surface Variant** | `colorScheme.onSurfaceVariant` | `#524C46` | 6.8:1 (AAA) | Snippet body text, timestamps, secondary navigation labels |
| **Outline** | `colorScheme.outline` | `#857F78` | 3.2:1 (UI) | Input borders, active selection boundaries |
| **Outline Variant** | `colorScheme.outlineVariant` | `#D8D2C9` | — | 1px card boundaries (`outlineVariant.withAlpha(0.35)`) |
| **Primary** | `colorScheme.primary` | `#2D6A6A` | 5.4:1 (AA) | Extended FAB, active TabBar indicator, checked checkboxes |
| **On Primary** | `colorScheme.onPrimary` | `#FFFFFF` | 5.4:1 (AA) | Text and icon inside Primary FAB and primary buttons |
| **Primary Container** | `colorScheme.primaryContainer` | `#D5E8E4` | — | Selected category chip fill, folder badges |
| **On Primary Container** | `colorScheme.onPrimaryContainer` | `#04201F` | 11.2:1 (AAA) | Text/icons on primary container chips |
| **Error** | `colorScheme.error` | `#BA1A1A` | 5.1:1 (AA) | Destructive actions, trash confirmations, alarm alerts |
| **On Error** | `colorScheme.onError` | `#FFFFFF` | 5.1:1 (AA) | Text on error snackbars and dialog buttons |

### 3.2 Dark Mode Palette (Carbon Obsidian & Muted Sage)

| Role | Semantic Token | Hex Code | Contrast Ratio | Usage in NoteHaven |
| :--- | :--- | :---: | :---: | :--- |
| **Surface** | `colorScheme.surface` | `#191C1B` | 12.8:1 vs text | Scaffold background, dark reading canvas |
| **Surface Container Low** | `colorScheme.surfaceContainerLow` | `#1F2221` | — | Standard card fill in dark mode |
| **Surface Container** | `colorScheme.surfaceContainer` | `#252827` | — | Elevated cards, contextual bottom sheets |
| **Surface Container High** | `colorScheme.surfaceContainerHigh` | `#2B2E2D` | — | Dialogs, search bar in dark mode |
| **Surface Container Highest** | `colorScheme.surfaceContainerHighest` | `#363938` | — | Selected chip fill, hover surfaces |
| **On Surface** | `colorScheme.onSurface` | `#E8E4DE` | 12.8:1 (AAA) | High-contrast note titles and headlines |
| **On Surface Variant** | `colorScheme.onSurfaceVariant` | `#A8A39C` | 6.2:1 (AAA) | Body snippets, timestamps, subheadings |
| **Outline Variant** | `colorScheme.outlineVariant` | `#484540` | — | 1px card borders in dark mode (`withAlpha(0.4)`) |
| **Primary** | `colorScheme.primary` | `#94D3CD` | 8.2:1 (AAA) | Active tab indicators, checked items, FAB accent |
| **On Primary** | `colorScheme.onPrimary` | `#003737` | 8.2:1 (AAA) | Text and icon on primary elements in dark mode |
| **Primary Container** | `colorScheme.primaryContainer` | `#164E4E` | — | Selected category pill background in dark mode |
| **On Primary Container** | `colorScheme.onPrimaryContainer` | `#B0EFE9` | 9.4:1 (AAA) | Text/icons on primary container chips |

### 3.3 ThemeExtension Implementation (`QuietJournalTokens`)
To provide tactile paper depth and container variants that Material 3 cannot natively express without overriding platform semantics, NoteHaven registers a custom `ThemeExtension<QuietJournalTokens>` in `AppTheme.build()`:

- **Location:** [`lib/core/constants/app_tokens.dart`](file:///A:/Android%20Flutter/digital_memory/lib/core/constants/app_tokens.dart)
- **Token Properties:**
  - `warmAlabasterSurface` (`#FBF9F5`) / `warmAlabasterContainerLow` (`#F5F2EB`) / `warmAlabasterContainer` (`#EFECE5`) / `warmAlabasterContainerHigh` (`#E9E6DF`)
  - `carbonObsidianSurface` (`#191C1B`) / `carbonObsidianContainerLow` (`#1F2221`) / `carbonObsidianContainer` (`#252827`) / `carbonObsidianContainerHigh` (`#2B2E2D`)
  - `cardBorder`: 1px solid border with semantic alpha (`outlineVariant` at 35% alpha in light, 40% in dark).
  - `cardShadow`: Soft paper diffusion shadow (`onSurface` at 5% alpha, `blurRadius: 10`, `offset: Offset(0, 4)`).
- **Access Pattern:** `Theme.of(context).extension<QuietJournalTokens>() ?? (brightness == Brightness.dark ? QuietJournalTokens.dark : QuietJournalTokens.light)`
- **Interpolation:** Full `lerp` support for smooth theme mode switching animations.

---

## 4. Typography Hierarchy & Rhythm

Typography is anchored on native Android **Roboto** with dynamic fallback to Google Fonts, engineered to accommodate text scaling factors up to $2.0\times$ without truncating critical labels or throwing `RenderFlex` exceptions.

| Text Style | Size | Weight | Line Height | Letter Spacing | Concrete Application |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Display Large** | `32sp` | 600 | `40sp` | `-0.25px` | Greeting headers, milestone metrics |
| **Headline Medium** | `24sp` | 700 | `32sp` | `-0.40px` | Note editor title input (borderless, single/multiline) |
| **Headline Small** | `20sp` | 700 | `28sp` | `0.00px` | Section titles (`Pinned`, `Recent Notes`, `Tasks`) |
| **Title Medium** | `17sp` | 600 | `24sp` | `0.15px` | NoteCard title in grid and list view |
| **Title Small** | `15sp` | 600 | `20sp` | `0.10px` | Modal sheet section titles, list group headers |
| **Body Large** | `16sp` | 400 | `25sp` | `0.25px` | Note editor long-form text canvas ($1.56\times$ leading) |
| **Body Medium** | `14sp` | 400 | `21sp` | `0.20px` | NoteCard content preview snippets ($1.50\times$ leading) |
| **Body Small** | `12sp` | 400 | `16sp` | `0.40px` | Secondary metadata, file sizes, subtask details |
| **Label Large** | `14sp` | 600 | `20sp` | `0.10px` | Extended FAB label ("New note"), primary action buttons |
| **Label Medium** | `12sp` | 600 | `16sp` | `0.50px` | Category chips (`Personal`, `Work`, `Ideas`) |
| **Label Small** | `11sp` | 500 | `14sp` | `0.50px` | Relative timestamps (`10m ago`, `Yesterday`), status badges |

---

## 5. Geometry, Radii, Elevation & Spacing

### 5.1 Unified Radii Scale
Reconciles historical inconsistencies (18dp, 20dp, 24dp, 28dp) into a clean, predictable scale:

```
[ 4dp: xs ]  --> [ 8dp: sm ]  --> [ 12dp: md ] --> [ 16dp: lg ] --> [ 20dp: xl ] --> [ 24dp: 2xl ] --> [ 9999dp: Full ]
 Indicator        Category         Media            List Card        Grid Card       Unified Modal       Pills & FAB
  Markers          Chips          Thumbnails       Search Bars        Dialogs        Bottom Sheets
```

- **`xs` (4dp):** Status indicator pills, scroll thumb indicators.
- **`sm` (8dp):** Category badges, tag chips (`BorderRadius.circular(8)`).
- **`md` (12dp):** Media attachments, image preview tiles, subtask rows.
- **`lg` (16dp):** Note cards in List View, search input containers, snackbars.
- **`xl` (20dp):** Note cards in Masonry Grid View, system dialogs.
- **`2xl` (24dp):** **Unified Modal Bottom Sheets** (`BorderRadius.vertical(top: Radius.circular(24))`). Eliminates conflicting 18dp/20dp/28dp sheet implementations across the app.
- **`full` (9999dp):** Pill buttons, circular action buttons, Extended FAB.

### 5.2 Elevation & Shadow Physics
- **Ambient Tactile Diffusion:** Soft, paper-like shadow that eliminates dark harsh drop shadows:
  ```dart
  boxShadow: [
    BoxShadow(
      color: colors.onSurface.withValues(alpha: 0.05),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ]
  ```
- **Definition Border:** 1px boundary stroke using `colors.outlineVariant.withValues(alpha: 0.35)` ensures cards have crisp tactile boundaries against warm backgrounds without visual heaviness.

### 5.3 Spacing Grid
Based on a strict 4dp unit, 8dp standard step:
- **`space-2` (2dp):** Micro-spacing between icon and badge label.
- **`space-4` (4dp):** Tight horizontal chip spacing, icon padding.
- **`space-8` (8dp):** Standard gap between chips, vertical card margins.
- **`space-12` (12dp):** Card internal padding for compact viewports, list tile gaps.
- **`space-16` (16dp):** Standard screen horizontal gutter, modal sheet padding.
- **`space-24` (24dp):** Wide-screen horizontal gutter, section separations.

---

## 6. Motion Philosophy & Accessibility Constraints

### 6.1 Curves & Timing Tokens
- **Standard Micro-Interaction:** `200ms`, `Curves.easeOutCubic` (chip selection, card hover, icon state transitions).
- **Sheet Entry / Exit:** `250ms`, `Curves.easeOutQuad` slide-up with subtle alpha cross-fade.
- **FAB Retraction / Deployment:** `220ms`, `Curves.easeOut` (`Offset(0, 0.4)` downward slide with opacity fade).
- **View Mode Switcher (Grid <-> List):** `180ms` rotational flip with simultaneous fade transition.

### 6.2 Motion Sensitivity & Accessibility Guard
All animated components must inspect `MediaQuery.disableAnimationsOf(context)`:
```dart
final duration = MediaQuery.disableAnimationsOf(context) 
    ? Duration.zero 
    : const Duration(milliseconds: 200);
```
When accessibility settings disable motion, transitions collapse immediately to zero duration to prevent motion-triggered disorientation.

---

## 7. Component Density & Responsive Layout Principles

### 7.1 Breakpoints & Invariants
- **Non-negotiable architectural invariant:** The application strictly retains its top `TabBar` (4 tabs: `All`, `Notes`, `Tasks`, `Schedule`) and slide-out `_AppDrawer`. **No NavigationRail is permitted on any display width.**
- **Compact Mobile ($< 600\text{ dp}$):**
  - Single-column list view or 2-column masonry grid for notes.
  - Full-width search bar anchored in AppBar.
  - Extended FAB anchored at bottom-right (adapts to 56dp circular FAB on ultra-narrow viewports $< 360\text{ dp}$ with $\ge 1.8\times$ text scale).
- **Medium / Tablet ($\ge 600\text{ dp}$):**
  - Expanded screen gutters (24dp).
  - 3-column masonry grid for notes.
  - Centered modal sheets with maximum width constrained to 560dp.
- **Wide / Desktop ($\ge 900\text{ dp}$):**
  - 4-column masonry grid for notes.
  - Dashboard metrics display horizontal summary cards rather than vertical stack.
  - Drawer remains drawer; top TabBar remains top TabBar.

### 7.2 Writing Canvas Constraints (The Quiet Journal Signature)
The Note Editor (`NoteEditorScreen`) embodies the primary tactile writing sanctuary:
- **Max Content Width Constraint:** On displays wider than 808dp, the writing canvas is constrained to `maxContentWidth = 760.0`, computing symmetric horizontal gutters `(viewportWidth - 760.0) / 2`. This guarantees an optimal line length of 65–85 characters, preventing eye fatigue and over-extended reading lines.
- **Mobile and Tablet Adaptation:** Standard 16dp horizontal padding on compact screens ($< 600\text{ dp}$); 24dp tablet gutters on medium screens ($600\text{ dp} \le \text{width} \le 808\text{ dp}$).
- **Title Typography & Rhythm:** Borderless title input formatted with `headlineMedium` (24sp / weight 700) and calibrated line-height `1.33` for both active text and hint placeholder, matching the relaxed leading of the body canvas.
- **Sparse Top Bar Hierarchy:** Minimalist AppBar containing Back button, honest status badge (Unsaved, Saving..., Saved, Save failed), Pin toggle, Lock toggle, More options menu, and explicit manual Save icon.
- **Docked Bottom Toolbar:** Floats immediately above the IME keyboard; houses dedicated Undo and Redo icon buttons directly wired to `QuillController`, primary inline formatting tools, and triggers for media attachments and the extended formatting sheet.
- **Modal Bottom Sheet Standardization:** All 6 editor modal sheets (Voice Recording, Attachment Source, Attachment Context, Note Options, Category Picker, More Toolbar) strictly render `AppRadii.sheetTopRadius` (24dp).
- **Reduced-Motion Awareness:** The bottom bar animation and save state badges dynamically inspect `AppMotion.effective(context, duration)` to collapse transitions to `Duration.zero` when system accessibility settings disable animations.

### 7.3 Notes Landing, Search & Content Discovery (Phase 4 Signature)
The Notes Landing screen (`_NotesPane`) and Content Discovery (`SearchScreen`) balance rapid retrieval with quiet paper-like tactility:
- **Search Pill Architecture:** A tactile entry point styled with `surfaceContainerLow` fill, 1px subtle boundary (`outlineVariant` with alpha 0.35), `StadiumBorder` geometry, and standard search semantics (`find.byIcon(Icons.search)`).
- **NoteCard Elevation & Radii Harmonization:**
  - **List View:** 16dp corner radius (`AppRadii.lgRadius`), rendering a horizontal row with 12dp media thumbnail (`AppRadii.mdRadius`), relaxed line-heights (1.3 title, 1.5 body preview), and standardized 8dp chips/pills (`AppRadii.smRadius`).
  - **Masonry Grid View:** 20dp corner radius (`AppRadii.xlRadius`), rendering a vertical column with tactile 1px boundary (`Border.all(color: borderColor, width: 1.0)`) and soft ambient paper diffusion (`BoxShadow(color: ambientShadowColor, blurRadius: 10, offset: Offset(0, 4))`).
- **Defense-in-Depth Private Note Redaction:**
  - Across both List and Grid views, locked notes replace all private titles, snippet bodies, tags, and media with a dignified circular shield icon, "Locked Note" headline, and "Tap to unlock" / "Tap to authenticate" prompt.
  - In `SearchScreen`, locked notes strictly redact search previews to 'Locked Note' and require explicit biometric or PIN authorization (`lockServiceProvider.authorizeNote`) before opening.
- **Responsive Section Headers:** Section titles (`Pinned`, `Recent notes`) render with unbounded-free typography inside `SliverToBoxAdapter` slivers, preventing horizontal `RenderFlex` overflows at $1.8\times$ and $2.0\times$ font scales on 320dp viewports.
- **Creation FAB Motion:** Floating action button deployment and retraction utilizes `AppMotion.effective(context, AppMotion.fab)` (220ms, `Curves.easeOut`) collapsing cleanly under reduced motion.

### 7.4 Supporting Surfaces Conformance (Phase 5 Signature)
The supporting planning, management, and personalization screens share unified Quiet Journal design tokens without modifying their existing business logic:
- **Tasks & Task Editor (`TasksScreen`, `TaskEditorScreen`):**
  - Search pill styled with `surfaceContainerLow` and 1px outline stroke; filter chips standardized to `AppRadii.smRadius` (8dp); task tiles use `AppRadii.lgRadius` (16dp) with `Border.all(color: outlineVariant @0.35)` and priority-tinted backgrounds (`error` with alpha 0.05 for high priority); link badges use `colors.primary`.
  - In `TaskEditorScreen`, input fields use `AppRadii.lgRadius` with `surfaceContainerLow` and 1px borders; chips use `AppRadii.smRadius` (8dp); linked note cards use `AppRadii.lgRadius` (16dp); bottom sheets (`_pickNote`, `_pickDueSheet`, `_pickReminderSheet`, `_showPrioritySheet`) strictly render `AppRadii.sheetTopRadius` (24dp); subtask and delete dialogs use `AppRadii.dialogRadius` (20dp).
  - Empty states render calm circular badge with `headlineSmall` / `bodyMedium` and `StadiumBorder` action buttons.
- **Schedule & Event Sheets (`ScheduleTab`):**
  - Timeline grid maintains calibrated 6 AM to 10 PM daily rhythm with note/task reminder chips.
  - All event creation, detail, note picker, and all-day bottom sheets strictly render `AppRadii.sheetTopRadius` (24dp).
  - Event deletion dialogs standardized to `AppRadii.dialogRadius` (20dp) with `StadiumBorder` confirmation buttons.
  - Empty state renders `StadiumBorder` button with reduced-motion awareness.
- **Settings & Personalization (`SettingsScreen`, `NotificationCenterScreen`):**
  - All 7 modal bottom sheets (Notification channels, Note picker, Language, Theme mode, Font family, Font size, Auto-lock timer) strictly render `AppRadii.sheetTopRadius` (24dp).
  - All system dialogs (Notification info, Restore mode, Restore verified, Passphrase entry, Backup progress) strictly render `AppRadii.dialogRadius` (20dp).
  - Settings grouped cards and notification info/reminder tiles standardized to `AppRadii.lgRadius` (16dp).
  - Theme mode cards and radio choice tiles feature Quiet Journal circular avatars and tactile border boundaries.
- **Private Vault & Locked Notes (`LockedVault`, `LockedNotesPage`):**
  - Quick vault card standardized to `AppRadii.lgRadius` (16dp) with 1px border.
  - Quick vault bottom sheet standardized to `AppRadii.sheetTopRadius` (24dp).
  - Search bar in `LockedNotesPage` standardized to `AppRadii.fullRadius` (28dp pill) with `surfaceContainerLow` and 1px border.
- **Navigation Drawer (`_AppDrawer`):**
  - Standardized tile shape to `AppRadii.fullRadius` (28dp pill) with `surfaceContainerLow` and `primaryContainer` active indicators.
  - Branding header logo uses `AppRadii.mdRadius` (12dp).

---

## 8. Screenshot & Screen-Recording Policy (Approved Product Decision)

### 8.1 Removal of App-Controlled Capture Restrictions
By approved product decision, NoteHaven permits unrestricted screen capture and screen recording throughout the application:
- **Scope:** All routes and surfaces, including Notes Landing, Note Editor, Tasks, Schedule, Search, Vault, Settings, system dialogs, bottom sheets, and attachment previews.
- **Android Window Flag:** Native `window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)` in `MainActivity.kt` has been permanently replaced with `window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)`.
- **Flutter Privacy Shielding:** `PrivacyHost` in `lib/presentation/widgets/privacy_host.dart` previously applied a full-screen shield during `AppLifecycleState.inactive`. This lifecycle check has been decoupled from capture blocking; shielding now activates exclusively when `_authorization.blocked` is true (explicit session lock or PIN timeout).

### 8.2 Privacy Implications & Threat Model Boundaries
- **Task Switcher & Recents Previews:** When authenticated, the current NoteHaven view may appear in Android's recent apps switcher preview. Users who step away from their device are protected by the automated inactivity timeout and biometric/PIN re-lock.
- **Screenshots & Recordings:** Users can freely capture screenshots and screen recordings for portfolio reviews, bug reports, and knowledge sharing.
- **Preserved Security Guarantees (Non-Regressions):**
  - **PIN Validation & Biometrics:** Private notes remain strictly gated behind `VaultSession.unlocked` and `NoteAuthorization`. Unauthenticated sessions cannot access private note text.
  - **Encrypted Storage:** AES-256 database encryption and encrypted backup archives are untouched.
  - **Masked PIN Entry:** PIN input fields remain obscured (`obscureText: true`).
  - **External Sandbox Boundaries:** NoteHaven never modifies or intercepts another application's or the Android OS's secure flags.

---

*End of NoteHaven Design Signature.*
