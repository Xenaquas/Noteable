# NoteHaven — Design System: Quiet Journal (V1 Canonical)

**Status:** Canonical V1 Design System (locked 2026-12-27 IST)  
**Supersedes:** Visual palette, typography, and navigation statements in historical [SIGNATURE.md](rebrand/SIGNATURE.md) (preserved for Phase 1–5 history) and reconciles Drive's `NH_DR02` (`NoteHaven Brand and Design System`, 2026-12-26) against the locked V1 product decisions.

---

## 1. Brand Essence & Anti-Skeuomorphism

**Signature:** **Quiet Journal** — *Warm Linen & Botanical Forest Ink*.
- **No skeuomorphism:** No fake leather, binder rings, torn corners, or heavy grain bitmaps.
- **No glass/blur behind scrolling prose or lists** (protects legibility and 60 fps on modest Android hardware).
- **No cloud glyphs anywhere** in autosave status or backup UI (use local checkmarks, sync/saving indicators, and encrypted-file icons to match local-first truth).

---

## 2. Theme Resolution & Precedence

1. **Explicit user custom accent** (`highlightColor != null`): highest priority (contrast-checked via `_resolveAppearance` ≥ `4.5:1`).
2. **Quiet Journal Default** (`use_dynamic_color` defaults to **`false`** for V1 so users see NoteHaven's distinct Warm Linen & Botanical Forest Ink identity immediately).
3. **Opt-in Wallpaper Color (Material You)** on Android 12+ (`use_dynamic_color == true`): applies wallpaper primary/secondary/tertiary while retaining contrast-verified `success`, `warning`, `info`, and `vault` semantic tokens.
4. **High-Contrast Mode** (`MediaQuery.highContrastOf(context)`):
   - Light: `surface #FDFBF7`, `onSurface #000000` (`20.32:1`), `primary #144235` (`10.92:1`), `outline #4F4B42` (`8.40:1`).
   - Dark: `surface #0A0A09`, `onSurface #FFFFFF` (`19.81:1`), `primary #B0E3D1` (`13.92:1`), `outline #B5AFA3` (`9.08:1`).
   - Thickens card borders from `1dp outlineVariant` to `1.5dp outline`.

---

## 3. Color Tokens (WCAG 2.2 AA/AAA Verified per `NH_DR02`)

### 3.1 Core Material 3 Palette

| M3 Role | Light | Dark | Primary Usage |
| --- | --- | --- | --- |
| `surface` | `#FAF8F4` | `#141311` | Primary screen canvas, Quill writing sheet |
| `surfaceDim` | `#EAE4DA` | `#11100E` | Recessed split backdrop (future wide layouts) |
| `surfaceBright` | `#FDFCF9` | `#36332D` | High-focus sheets, spotlight states |
| `surfaceContainerLowest` | `#FFFFFF` | `#0E0D0B` | Note cards (Light), recessed code blocks (Dark) |
| `surfaceContainerLow` | `#F4F0E8` | `#1C1A17` | Grouped Home/Schedule modules, unselected cards (Dark) |
| `surfaceContainer` | `#EEE9DF` | `#22201C` | Bottom `NavigationBar`, docked Quill IME toolbar |
| `surfaceContainerHigh` | `#E7E1D5` | `#2C2924` | Search pill bar, modal bottom sheets, dialogs, menus |
| `surfaceContainerHighest` | `#DFD8CA` | `#37342E` | Pressed fills, active toggle tracks |
| `onSurface` | `#1C1B18` | `#EDE8E0` | Titles, headings, primary prose |
| `onSurfaceVariant` | `#4F4C44` | `#BDB6AA` | Metadata, timestamps, inactive nav icons/labels |
| `outline` | `#767166` | `#8E877B` | Field borders, unchecked controls |
| `outlineVariant` | `#CFC8BA` | `#45413A` | `1dp` card borders, hairline dividers |
| `primary` | `#26594A` | `#8EC9B5` | Botanical Ink — filled buttons, active checks, focus rings |
| `onPrimary` | `#FFFFFF` | `#0A3328` | Labels/icons on `primary` |
| `primaryContainer` | `#CFE9DF` | `#1C493C` | FAB fill, active nav pill, selected chips |
| `onPrimaryContainer` | `#0D352A` | `#D6EFE5` | Icons/text inside FAB & active nav pill |
| `secondary` | `#4D5E57` | `#B6C7BF` | Quiet Sage — secondary actions, tag icons |
| `onSecondary` | `#FFFFFF` | `#22312B` | Content on `secondary` |
| `secondaryContainer` | `#D9E5DF` | `#364640` | Tonal buttons, attachment chips |
| `onSecondaryContainer` | `#1F2E28` | `#DCE8E2` | Content on `secondaryContainer` |
| `tertiary` | `#8F4E29` | `#E8AA84` | Terracotta Clay — pinned indicators, current-time line |
| `onTertiary` | `#FFFFFF` | `#462009` | Content on `tertiary` |
| `tertiaryContainer` | `#F9DFCE` | `#633214` | Pinned badge pill, warm highlights |
| `onTertiaryContainer` | `#381B09` | `#FCE3D2` | Content on `tertiaryContainer` |
| `error` | `#AC3232` | `#F29B96` | Destructive actions, overdue badges, errors |
| `onError` | `#FFFFFF` | `#561111` | Content on `error` |
| `errorContainer` | `#FADCD9` | `#74201E` | Error banners, restore failures |
| `onErrorContainer` | `#410E0B` | `#FCE0DD` | Content on `errorContainer` |
| `inverseSurface` | `#2E2C28` | `#EAE5DC` | Floating SnackBars, tooltips |
| `onInverseSurface` | `#F5F1EA` | `#23211E` | Text inside SnackBars/tooltips |
| `inversePrimary` | `#8EC9B5` | `#26594A` | `Undo` action inside SnackBars |
| `scrim` / `shadow` | `#000000` | `#000000` | Modal scrim (`32%` Light / `48%` Dark) |

### 3.2 Semantic Extensions (`NoteHavenSemanticColors` ThemeExtension)

| Group | Light (Base / On / Container / OnContainer) | Dark (Base / On / Container / OnContainer) | Strict Purpose |
| --- | --- | --- | --- |
| `success` | `#2C6639` / `#FFFFFF` / `#D8EEDB` / `#0E3117` | `#8FCF97` / `#0E3516` / `#204A28` / `#DCF2DF` | Local autosave confirmed, `.nblbackup` exported/restored, completed task |
| `warning` | `#8A5300` / `#FFFFFF` / `#FCEAC6` / `#341D00` | `#F0BE5C` / `#3D2300` / `#543500` / `#FDECC9` | Inexact alarm notice, unsaved conflict, denied notification permission |
| `info` | `#28587A` / `#FFFFFF` / `#D7E9F7` / `#0D263A` | `#91C3E6` / `#0C2B42` / `#1D425E` / `#DCECF9` | Schedule chips, linked-note badges, migration info |
| `vault` | `#3B4A78` / `#FFFFFF` / `#DDE3F6` / `#141D3C` | `#ABB9EA` / `#162142` / `#2B375E` / `#E1E6F9` | Private Vault header wash, App Lock PIN dialogs, locked-note badges |
| **Archival Paper Tints** | Sage `#ECF3EE`, Linen `#F6EFE2`, Clay `#F7ECE6`, Mist `#EAEFF4`, Ash `#EFEBF3` | Sage `#1C2621`, Linen `#26221B`, Clay `#281F1C`, Mist `#1B2229`, Ash `#221E28` | Optional calm note card washes |

**CVD Dual-Coding Rule:** Under deuteranopia, `error`, `warning`, and `success` compress toward olive-brown. **Never** communicate status, priority, overdue state, or lock state through color alone — always pair color + Material Symbol + concise text label.

---

## 4. Offline Typography System

Zero `google_fonts` runtime network fetches. Three **SIL OFL 1.1** variable fonts bundled under `assets/fonts/` (with `OFL.txt` attributed in About/Licenses); Android system fallback handles non-Latin scripts (`hi`, `zh`):

| Voice | Family | Usage |
| --- | --- | --- |
| **Editorial Serif** | `Newsreader` (variable `wght` 200–800, `opsz`, true italics) | Screen/greeting headlines, note editor H1 title, empty-state headlines, optional **Editorial Serif** editor body (`17sp`) |
| **UI & Body Sans** | `Inter` v4 (variable `wght` 100–900, `opsz`, `tnum` + `ss02`) | Navigation labels, lists, metadata, schedule times (`tnum`), default Quill body (`16sp` / `1.60` LH) |
| **Monospace** | `JetBrains Mono` (variable `wght` 100–800) | Quill code blocks, `.nblbackup` filenames/paths, SHA-256 digests |

**Reading Measure Cap:** Quill writing container capped at **`624dp` max width** (`576dp` inner measure with `24dp` horizontal padding → ~`75 CPL` at `16sp` Inter / `17sp` Newsreader).

---

## 5. Iconography & Empty-State Language

- **Icon Family:** **Material Symbols Rounded** via static constant imports (`package:material_symbols_icons/symbols.dart` — **never** `get.dart` or `Symbols.get()`, to preserve Flutter icon tree-shaking). Match `opsz` to rendered size (`20` chips, `24` controls, `48` empty states); filled (`fill: 1`) for active states; subtle negative grade (`-25` target) on dark surfaces to reduce halation.
- **No cloud icons** for save or backup states.
- **Locked media redaction:** Private Vault cards never display blurred real thumbnails — solid `vaultContainer` wash + `lock_rounded` only.
- **Spot illustrations:** 5 theme-tokenized `<4 KB` `CustomPainter` vectors (`Open Unruled Journal`, `Calm Desk Checklist`, `Sunlit Calendar Page`, `Blank Magnifying Page`, `Arched Vault Folio`) — zero `flutter_svg` dependency.

---

## 6. Layout, Navigation & Structural Defect Rules

- **Spatial grid:** `8dp` primary grid / `4dp` micro-steps.
- **Radii:** `4dp` inline/code, `8dp` chips/thumbnails, `12dp` fields/menus/SnackBars, `16dp` note cards & standard FAB, `20dp` Home/Vault module cards, `28dp` modal sheets (top corners) & dialogs, `999dp` pills.
- **V1 Navigation Invariant (UX-04A-R):**
  - Cold launch opens **Notes** (`initialTabIndex = 1`).
  - Labeled 4-tab bottom **`NavigationBar`** (`Home`, `Notes`, `Tasks`, `Schedule`; `72–80dp` tall, scales cleanly at `2×` text; centered max-width on wide screens).
  - **Zero `NavigationRail` in V1** (multi-pane tablet rail deferred to V2).
  - Secondary destinations (`Private notes`, `File Manager`, `Reminders`, `Settings`, `About`) stay in the leading **Drawer**.
- **1-Tap Contextual FAB:**
  - `Notes`, `Tasks`, `Schedule`: single tap creates Note / Task / Event directly (**1 tap**).
  - `Home` (or long-press anywhere): expands the 3-action menu (`New Note`, `New Task`, `New Event`; no audio recording).
- **Row-First 2-Column Notes Grid:** Replaces ragged column masonry so recency order reads left-to-right, top-to-bottom and TalkBack focus order matches chronology.
- **Mandatory Structural Fixes (preventing all 3 reported polish defects):**
  1. **Home FAB overlap:** Append `88dp + MediaQuery.paddingOf(context).bottom` trailing clearance on every scrollable route hosting a 56dp FAB.
  2. **Agenda time wrap:** Fixed non-wrapping `80dp` leading `tnum` time rail (`maxLines: 1, softWrap: false`); reflows cleanly to a vertical 2-line stack at `TextScaler ≥ 1.5×`.
  3. **Attachment-chip wrap:** `Wrap(spacing: 8, runSpacing: 8)`, each chip `maxWidth: min(220, viewportWidth - 48)`, single-line ellipsis, `48dp` minimum vertical hit zone.
- **IME Formatting Rail:** Single-row `48dp` `surfaceContainer` bar docked flush above `viewInsets.bottom`, non-focusable buttons (never dismisses keyboard), trailing `keyboard_hide_rounded`.
- **Single-Sheet Rule:** Never stack a second modal bottom sheet over an open sheet.

---

## 7. Purposeful Motion (Modest-Hardware & Reduced-Motion Safe)

Keep **only** feedback transitions that confirm user action or spatial continuity (local save pill crossfade, FAB 1-tap/menu expand, sheet detent, task completion + `Undo` snackbar, tab active indicator).
- Gate durations via `AppMotion.effective(context, duration)` (`Duration.zero` when `MediaQuery.disableAnimationsOf(context)` is true).
- Material routes, dialogs, sheets, snackbars, and pickers pass `AnimationStyle.noAnimation` under reduced motion.
- **No** looping shimmer/ambient motion, **no** confetti, **no** blurred backdrop transitions.
