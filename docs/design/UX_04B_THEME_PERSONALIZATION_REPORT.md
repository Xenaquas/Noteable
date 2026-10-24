# NoteHaven V1 — UX-04B Design & Architecture Report
## Material You, Dark Theme & Appearance Personalization

**Milestone:** UX-04B  
**Date:** October 25, 2026  
**Primary Agent / Implementer:** Antigravity Coding IDE / Codex  
**Branch:** `codex/notehaven-v1-ux`  
**Starting HEAD:** `f3d40ed`  
**Target:** Production-grade Material 3 Appearance System, Monet Dynamic Color Engine, Low-Glare Dark Mode, and Contextual Theme Settings.

---

## 1. Baseline Audit & Precedence Contract

### Audit Findings
Prior to UX-04B, NoteHaven's theme handling relied on an incomplete architecture:
- `lib/core/themes/theme_controller.dart` contained a legacy ChangeNotifier controller that was disconnected from the application's Riverpod state tree (`appSettingsProvider`).
- `lib/app/app.dart` consumed `AppSettingsViewModel` and generated `AppTheme.light` and `AppTheme.dark`. However, dynamic colors provided by the system Monet engine (`baseScheme`) had inconsistent fallback behavior, and user-selected custom accent colors (`highlightColor`) failed to propagate a fully consistent Material 3 tonal palette across component sub-themes.
- Surface colors in dark mode suffered from contrast contamination: hardcoded light grey tints (`Colors.grey.shade200`) in skeleton placeholders resulted in blinding glare on OLED and dark displays.
- The Appearance configuration in `SettingsScreen` lacked a dedicated, accessible Material 3 selection sheet with descriptive subtitles and clear status badges explaining whether dynamic color was active or if Pine Teal fallback was being used.

### Deterministic Precedence Contract
Under UX-04B, theme resolution follows a strict 3-tier deterministic precedence order:

```
┌────────────────────────────────────────────────────────┐
│ Priority 1: User-Selected Accent (`highlightColor`)    │
│ -> Overrides all dynamic and brand colors.             │
│ -> Generates full M3 tonal palette via ColorScheme.    │
└──────────────────────────┬─────────────────────────────┘
                           │ null
                           ▼
┌────────────────────────────────────────────────────────┐
│ Priority 2: Platform Dynamic Color (Material You/Monet)│
│ -> Adopted on Android 12+ (API 31+) from wallpaper.    │
│ -> Preserves device personalization seamlessly.       │
└──────────────────────────┬─────────────────────────────┘
                           │ null
                           ▼
┌────────────────────────────────────────────────────────┐
│ Priority 3: NoteHaven Pine Teal Fallback               │
│ -> Canonical brand seed: `Color(0xFF2D6A6A)`           │
│ -> Guarantees consistent, calm, cohesive brand identity│
└────────────────────────────────────────────────────────┘
```

---

## 2. Material You Dynamic Color Implementation

In `lib/core/themes/app_theme.dart`, the color scheme resolution engine was rewritten to implement the precedence contract directly:

```dart
class AppTheme {
  /// NoteHaven Pine Teal primary brand seed.
  static const Color pineTealSeed = Color(0xFF2D6A6A);

  static ColorScheme _buildScheme({
    required Brightness brightness,
    ColorScheme? baseScheme,
    Color? highlightColor,
  }) {
    // 1. Explicit user-selected accent
    if (highlightColor != null) {
      return ColorScheme.fromSeed(
        seedColor: highlightColor,
        brightness: brightness,
      );
    }

    // 2. Platform dynamic palette (Material You Monet)
    if (baseScheme != null) {
      return baseScheme;
    }

    // 3. NoteHaven pine-teal seed fallback
    return ColorScheme.fromSeed(
      seedColor: pineTealSeed,
      brightness: brightness,
    );
  }
}
```

This guarantees that:
1. When dynamic colors are provided by the operating system (via `dynamic_color` in `app.dart`), they are faithfully honored across all surfaces.
2. If the user overrides the theme with a custom accent in settings, `ColorScheme.fromSeed` constructs an entire harmonized palette where primary, secondary, tertiary, container, and on-container roles are mathematically aligned.
3. If neither is present, NoteHaven falls back to its signature Pine Teal brand identity without graphical glitches or missing tokens.

---

## 3. Dark Mode Ergonomics & Glare Reduction

### The Content is the Product
In dark mode, high contrast between pitch-black backgrounds and stark white or bright grey elements causes eye fatigue and "glare flash." UX-04B eliminates harsh contrasts through purposeful surface layering:

1. **Surface Elevation & Tonal Hierarchy:**
   - Background / Scaffold: `scheme.surface` (dark base).
   - Card Containers: `scheme.surfaceContainerLow`.
   - Dialogs: `scheme.surfaceContainerHigh`.
   - Popup Menus: `scheme.surfaceContainerHighest`.
   - Modals & Bottom Sheets: `scheme.surface` with rounded top corners (24dp) and subtle outline border.

2. **Skeleton Glare Elimination:**
   - Previous code in `lib/presentation/views/home/home_screen.dart` used `Colors.grey.shade200` for skeleton loading placeholder bars. On dark surfaces, this produced a glaring white flash while notes were loading.
   - Refined to: `colors.onSurface.withValues(alpha: 0.08)`, creating a subtle, calm, low-glare charcoal tint in dark mode while retaining an unobtrusive soft grey in light mode.

3. **Search Empty States & Drag Handles:**
   - Search empty state illustration changed from hardcoded `Colors.grey.shade600` to `colors.onSurfaceVariant`.
   - Bottom sheet drag handles across home, note editor, and settings changed from hardcoded `Colors.grey.shade400` to `colors.outlineVariant`.

---

## 4. Appearance Settings UX & Bottom Sheet Architecture

### Refined Appearance Tile
The Appearance tile in `SettingsScreen` now presents:
- Dynamic leading icon (`Icons.brightness_auto_outlined` for System, `Icons.light_mode_outlined` for Light, `Icons.dark_mode_outlined` for Dark).
- Primary-colored title (`colors.primary`).
- Clear descriptive subtitle reflecting the currently active mode ("System default", "Light", or "Dark").

### Dedicated `_ThemeModeSheet`
When tapped, a dedicated Material 3 modal bottom sheet (`_ThemeModeSheet`) is displayed:
- **Title & Description:** Clear title "Appearance" and subtitle "Choose how NoteHaven renders across all screens".
- **Three Dedicated Option Tiles:**
  1. *System default:* "Matches device appearance and system brightness"
  2. *Light:* "Clean, bright surfaces for daytime writing"
  3. *Dark:* "Calm, low-glare dark surfaces for focus and night"
- **Active State Indication:** The currently active mode receives a highlighted container (`colors.primaryContainer`), primary icon, and active checkmark badge (`Icons.check_circle_rounded`).
- **Engine Status Badge:** A discreet card at the bottom of the sheet informs the user: *"Color engine: Material You dynamic color with NoteHaven Pine Teal fallback."*
- **Scrollable Safety:** Wrapped in `SingleChildScrollView` within `SafeArea` and `isScrollControlled: true` to prevent any `RenderFlex` overflow even at 320dp width and 2.0x font scaling.

---

## 5. Responsive Invariants (UX-04A-R Continuity)

UX-04B strictly maintains the responsive architecture established in UX-04A-R:
- **No NavigationRail:** `NavigationRail` is completely eliminated across all window widths (compact phone, tablet, desktop, ultra-wide 1280dp+).
- **No Split-Pane / Secondary Placeholder:** Wide screens use the full canvas width for adaptive note grids and clean workspace layouts.
- **Universal Top Tabs & Drawer:** The 4 top tabs (Vault, Notes, Tasks, Schedule) and universal drawer hamburger remain accessible regardless of window dimensions.
- **Dynamic Resize Resilience:** Resizing the window while dark theme is active preserves the active tab index and view modes without rebuild glitches.

---

## 6. Unsaved Note Edits & State Continuity Verification

A critical requirement of UX-04B is that changing the theme live while actively composing a note must never drop unsaved edits:
- `NoteEditorScreen` manages its title through a `TextEditingController` and note body via `QuillController`.
- Riverpod state updates trigger a rebuild of `MaterialApp(themeMode: ...)` which propagates updated `Theme` inherited widgets down the element tree without unmounting or disposing the active route.
- Verified in automated test `T12`: A user enters "Edited Theme Title", dirty state is flagged as "Unsaved", the theme is switched from Light to Dark, and the title and unsaved status remain fully intact while dark surfaces are applied instantly.

---

## 7. Accessibility, High Contrast & Text Scaling

- **Touch Targets:** All option tiles in `_ThemeModeSheet` meet the Material 3 minimum 48x48dp touch target standard.
- **Text Scaler Support:** Verified under extreme accessibility settings (`TextScaler.linear(2.0)` at 320dp compact width). All options, text labels, and subtitles wrap cleanly without clipping or truncation.
- **Contrast Ratios:** Contrast between text (`onSurface`, `onSurfaceVariant`) and underlying containers complies with WCAG 2.1 AA (4.5:1 for body text, 3:1 for large text).
- **Semantics & Screen Readers:** Checkmarks, radios, and action tiles have clear semantic labels for accessibility services (TalkBack).

---

## 8. Reduced Motion Compliance

- `MaterialApp` is configured with:
  ```dart
  themeAnimationDuration: disableAnimations ? Duration.zero : kThemeAnimationDuration
  ```
- When `disableAnimations: true` (system "Reduce Motion" setting enabled), animated theme color transitions collapse immediately to zero duration (`Duration.zero`), avoiding motion sickness and providing instantaneous visual state changes. Verified in test `T14`.

---

## 9. Automated Test Matrix & Evidence

The test suite `test/notehaven_theme_ux_04b_test.dart` executes 14 comprehensive tests:

| Test ID | Test Case Description | Result |
| :--- | :--- | :--- |
| **T01** | System mode follows device brightness (light vs dark) | **PASS** |
| **T02** | Explicit Light mode remains light even under dark platform brightness | **PASS** |
| **T03** | Explicit Dark mode remains dark even under light platform brightness | **PASS** |
| **T04** | Preference persistence across restart and local source hydration | **PASS** |
| **T05 & T06** | Dynamic Color adoption and NoteHaven Pine Teal fallback | **PASS** |
| **T07** | Precedence contract: User custom accent > Platform dynamic > Brand fallback | **PASS** |
| **T08** | Settings screen appearance UI and live theme switching | **PASS** |
| **T09** | Compact screen (320dp / 2x text) renders appearance controls cleanly | **PASS** |
| **T10** | Wide responsive layout (1280dp) maintains no rail and no split pane | **PASS** |
| **T11** | Live window resize (390 -> 800 -> 1280 -> 390dp) maintains dark theme and active tab | **PASS** |
| **T12** | Unsaved note editor edits preserved across live theme switch | **PASS** |
| **T13** | Dark contrast on skeleton bars, empty states, and drag handles | **PASS** |
| **T14** | Reduced motion collapses animation duration to zero | **PASS** |
| **Visual Evidence** | 10 synthetic host captures generated in `docs/evidence/ux-04b/` | **PASS** |

### Regression Suite Verification
All existing test suites pass cleanly with zero regressions:
- `test/notehaven_responsive_ux_04a_r_test.dart`: 5/5 passed.
- `test/notehaven_navigation_ux_04a_test.dart`: 13/13 passed.
- `test/notehaven_navigation_resilience_test.dart`: 4/4 passed.
- `test/phase5_settings_test.dart`: 4/4 passed.
- **Total Regression Suite:** 26/26 passed.

---

## 10. Visual Evidence Catalog

The 10 high-resolution visual evidence artifacts generated in `docs/evidence/ux-04b/`:

1. `01-notes-landing-light.png`: Notes landing screen in light mode (Pine Teal brand theme).
2. `02-notes-landing-dark.png`: Notes landing screen in dark mode with calm surface layering.
3. `03-note-editor-light.png`: Note editor in light mode with focused writing canvas.
4. `04-note-editor-dark.png`: Note editor in dark mode with low-glare dark canvas.
5. `05-settings-appearance-selection.png`: Settings appearance bottom sheet with active dark mode checkmark and engine status badge.
6. `06-insert-sheet-dark.png`: Dark mode insert bottom sheet with rounded top corners.
7. `07-drawer-dynamic-color.png`: Universal navigation drawer under Material You dynamic color scheme.
8. `08-compact-dark-320dp-2x.png`: Compact 320dp screen with 2.0x accessibility text scale in dark mode.
9. `09-wide-responsive-light.png`: Wide responsive layout (1280x800) in light mode with full-width note grid and no rail.
10. `10-wide-responsive-dark.png`: Wide responsive layout (1280x800) in dark mode with full-width note grid and no rail.

---

## 11. Production Code Diffs & File Inventory

### Modified Production Files:
1. `lib/core/themes/app_theme.dart`:
   - Defined `pineTealSeed = Color(0xFF2D6A6A)`.
   - Implemented 3-tier deterministic theme precedence contract.
   - Guarded textTheme against unnecessary runtime font fetching.
   - Configured comprehensive Material 3 component themes (appBar, drawer, bottomSheet, dialog, card, tabBar, divider, snackBar, popupMenu).
2. `lib/presentation/views/home/home_screen.dart`:
   - Updated `_NoteSkeleton` loading bars from hardcoded `Colors.grey.shade200` to `colors.onSurface.withValues(alpha: 0.08)`.
   - Updated sort sheet drag handle to `colors.outlineVariant`.
3. `lib/presentation/views/note_editor/note_editor_screen.dart`:
   - Updated audio recording sheet drag handle to `colors.outlineVariant`.
4. `lib/presentation/views/search/search_screen.dart`:
   - Updated empty search state icon from `Colors.grey.shade600` to `colors.onSurfaceVariant`.
5. `lib/presentation/views/settings/settings_screen.dart`:
   - Enhanced Appearance action tile with dynamic icon, colored title, and active mode subtitle.
   - Implemented Material 3 `_ThemeModeSheet` with rich subtitles, active checkmark badges, and engine status note.
   - Made sheet scrollable with `SingleChildScrollView` to eliminate overflows on 320dp / 2x text scale.

### Test & Evidence Files:
1. `test/notehaven_theme_ux_04b_test.dart`: Complete 14-test suite with automated image capture.
2. `docs/evidence/ux-04b/*.png`: 10 captured visual evidence PNGs.
3. `docs/design/UX_04B_THEME_PERSONALIZATION_REPORT.md`: This comprehensive report.

---

## 12. Independent Reviewer Verification Guide

To independently verify UX-04B:

```bash
# 1. Verify working directory and HEAD
cd "A:\Android Flutter\digital_memory"
git status
git log -1 --oneline

# 2. Run static analysis (0 issues expected)
flutter analyze --no-pub

# 3. Check git diff for whitespace integrity
git diff --check

# 4. Execute UX-04B Theme Test Suite (14 tests passed expected)
flutter test test/notehaven_theme_ux_04b_test.dart --concurrency=1 --no-pub

# 5. Execute Full Regression Suite (26 tests passed expected)
flutter test test/notehaven_responsive_ux_04a_r_test.dart test/notehaven_navigation_ux_04a_test.dart test/notehaven_navigation_resilience_test.dart test/phase5_settings_test.dart --concurrency=1 --no-pub

# 6. Inspect visual evidence
ls docs/evidence/ux-04b/
```

---

## 13. Next Milestone Scope & Stop Boundary

- **UX-04B Status:** Fully completed, tested, and verified.
- **Invariants Preserved:**
  - No `NavigationRail` or secondary placeholder.
  - Universal 4 tabs and drawer across all window widths.
  - Unsaved note editor edits preserved across live theme changes.
  - Zero modifications to database schemas, encryption, auth, or package identity.
- **Stop Boundary:** Stopping execution here as instructed. Do NOT begin UX-04C, UX-05, or any other milestone without separate authorization.
