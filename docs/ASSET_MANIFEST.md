# NoteHaven — V1 Production Asset & Licensing Manifest

**As-of Date:** 2026-12-29 IST  
**Branch:** `feat/nh-phase08-assets-acceptance-2026-12-29` (based on PR #10 `023d83a`)  
**Policy:** Zero unverified third-party binaries, zero runtime network font fetches, zero commercial/GPL-viral V1 dependencies, zero real user content in captures.

---

## 1. User-Supplied Brand Mark & Launcher Icons (`assets/images/`, `android/app/src/main/res/`)

| Asset Path | Source | Dimensions / Spec | Purpose |
| --- | --- | --- | --- |
| `assets/notehaven-logo.svg` | User-supplied master | `3,350 B` vector SVG | Canonical Honey Notepad master (kept untouched) |
| `assets/images/notehaven_logo.png` | Rasterized from `notehaven-logo.svg` via headless Edge | `256×256 px`, `15,859 B` | In-app `NoteHavenBrandMark` (Drawer, About, License dialog, Privacy & Security) |
| `screen_previews/store_icon_512.png` | Rasterized from `notehaven-logo.svg` | `512×512 px`, `36,519 B` | Play Store icon candidate (local preview; not committed to GitHub if binary excluded) |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | Native adaptive icon XML | `108×108dp` canvas | Background `#FFF9EC` + Honey Notepad vector foreground (`66×66dp` safe zone) + monochrome |
| `android/app/src/main/res/drawable/ic_launcher_background.xml` | Native vector | Warm Ivory `#FFF9EC` | Adaptive launcher backdrop |
| `android/app/src/main/res/drawable/ic_launcher_foreground.xml` | Native vector | Honey Amber / Warm Ivory | Adaptive launcher foreground inside safe zone |
| `android/app/src/main/res/drawable/ic_launcher_monochrome.xml` | Native vector | Single-layer monochrome | Android 13–16 themed launcher icons |
| `android/app/src/main/res/drawable/ic_notification.xml` | Native vector | `24×24dp` alpha-only white | Status-bar notification silhouette |
| `android/app/src/main/res/mipmap-{mdpi..xxxhdpi}/ic_launcher.png` | Rasterized from `notehaven-logo.svg` | `48–192 px` | Legacy launcher fallbacks |
| `android/app/src/main/res/values{,-night,-v31,-night-v31}/styles.xml` & `drawable{,-night}-v21/launch_background.xml` | Native splash XML | `#FAF8F4` Light / `#141311` Dark | Eliminates white cold-start flash in Dark mode (Android 12+) |

---

## 2. User-Supplied Quiet Journal Illustrations (`assets/illustrations/`)

Originals remain untouched in `assets/` (`1254×1254` PNGs) and are downsampled cleanly to `384×384` PNGs inside `assets/illustrations/` (rendered via `QuietJournalIllustration` with seamless canvas blend in Light mode and `#F4F0E8` stationery card framing in Dark mode):

| Bundled Path | Original Supplied File | Used On |
| --- | --- | --- |
| `assets/illustrations/empty_notes.png` | `Ivory note with honey pencil-4.png` | Notes empty state (`home_screen.dart`) |
| `assets/illustrations/empty_tasks.png` | `Empty task checklist card-5.png` | Tasks empty state (`tasks_screen.dart`, `tasks_workspace_components.dart`) |
| `assets/illustrations/empty_schedule.png` | `Quiet ivory monthly calendar-2.png` | Schedule empty state & Home Upcoming Schedule empty card |
| `assets/illustrations/empty_attachments.png` | `Honey folder with blank sheet-3.png` | File Manager / Attachments empty state (`attachments_screen.dart`) |
| `assets/illustrations/backup_success.png` | `Honey archive box with ivory folder-1.png` | Verified encrypted backup success dialog (`settings_screen.dart`) |

---

## 3. Typography (Offline-Safe, Zero Network Fetches)

- `google_fonts` has been **removed** from `pubspec.yaml`.
- `AppTypography` defines `Inter`, `Newsreader`, `Roboto`, and `JetBrains Mono` with offline platform fallback chains (`Noto Sans`, `Noto Serif`, `Roboto Mono`, `sans-serif`/`serif`/`monospace`) plus Devanagari/CJK system fallback.
- Bundling standalone SIL OFL 1.1 variable TTF binaries in `assets/fonts/` remains a **tracked follow-up** (no network font fetch occurs at runtime in any case).

---

## 4. Dependency License & Permission Prune (`pubspec.yaml` Verified 2026-12-29)

| Action | Packages | Result |
| --- | --- | --- |
| **Removed (14 direct, 44 total resolved deps)** | `cupertino_icons`, `go_router`, `flutter_localization`, `flex_color_scheme`, `flutter_svg`, `lottie`, `percent_indicator`, `searchable_listview`, `record`, `just_audio`, `flutter_sound`, `syncfusion_flutter_pdfviewer`, `google_fonts`, `flutter_speed_dial` | Removed dead `lib/app/router.dart` & `contextual_create_control.dart`; removed `RECORD_AUDIO` from `AndroidManifest.xml` and transitive `record_android`; eliminated commercial Syncfusion license gate and legacy MPL-2.0 `flutter_sound` (`Taudio` GPL v3 risk) |
| **Kept (verified active in `lib/`)** | `shimmer` (`23` refs), `flutter_staggered_grid_view` (`SliverMasonryGrid` for variable-height notes), `audioplayers` (MIT, playback-only, zero forced permissions), `open_file` (Android system PDF handoff), SDK `flutter_localizations` | Active and permission-clean |
| **Tracked V2 item** | `sqlite3_flutter_libs 0.5.40` (`0.6.0+eol` upstream) | Migrate to `sqlite3` 3.x native hooks alongside DB consolidation/encryption in V2 |
