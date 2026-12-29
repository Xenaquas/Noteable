# NoteHaven — Scoped V1 Execution Plan

**Status:** Drafted after locked Grill Session (2026-12-27 IST) — **NO slice is authorized for production code edits yet.**  
**Starting Base:** PR #10 (`integration/nh-phase06r-consolidated-2026-12-25` @ `023d83aa31ec5dd48d46dbe6e0929563103fc806`)  
**Rule:** One writer per branch/file. Each slice gets its own reviewable branch/PR targeting the active consolidated RC branch, secret scan, `flutter analyze`, focused + negative-control tests, Gradle JVM tests, and hosted dual-job CI before starting the next slice. Never merge to protected `main` without Hamza's explicit approval.

---

## Slice Overview

| Slice | Scope | Risk | Est. Size |
| --- | --- | --- | --- |
| **S1 — Dependencies, Audio & PDF License** | Prune 13 dead/replaced packages + `flutter_sound` + `RECORD_AUDIO`; delete dead `router.dart` & `ContextualCreateControl`; replace `syncfusion_flutter_pdfviewer` | Medium | 1 PR |
| **S2 — Design Tokens & Offline Typography** | Warm Linen palette, `use_dynamic_color` default `false`, `NoteHavenSemanticColors`, high-contrast overrides, bundled variable TTFs + `OFL.txt`, contrast test suite | Low–Medium | 1 PR |
| **S3 — Navigation, 1-Tap FAB, Editor & Polish Fixes** | Labeled 4-tab `NavigationBar`, 1-tap contextual FAB, 3 layout polish fixes, row-first 2-col grid, `624dp` editor cap + IME rail, Material Symbols Rounded, Vault register | Medium | 1–2 PRs |
| **S4 — Brand Assets, Illustrations, Orphan Check & Test Hygiene** | Sanctuary Folio adaptive/monochrome icon, `ic_stat_notehaven.xml`, dark-safe splash, 5 `CustomPainter` empty states, cross-DB purge orphan check, 3 test-oracle fixes | Low–Medium | 1 PR |
| **S5 — Physical Android 14/15/16 QA & Portfolio Captures** | Real hardware acceptance, Gate 03B perf, TalkBack, `2×` text, reduced motion, OEM alarms, Recents `FLAG_SECURE`, 6 synthetic captures | Low (QA) | Evidence report |
| **S6 — Owner-Gated Production Release** | Keystore (`key.properties`), permanent ID/version/channel sign-off, PR #2–#10 reconciliation, `main` merge, signed release APK/AAB | Owner-gated | Hamza approval |

---

## Detailed Slice Specifications

### S1 — Dependency Pruning, Deferred Audio Removal & PDF License Fix
- **Files:** `pubspec.yaml`, `pubspec.lock`, `android/app/src/main/AndroidManifest.xml`, `lib/app/router.dart` (delete), `lib/presentation/shell/contextual_create_control.dart` (delete), `lib/presentation/views/note_editor/note_editor_screen.dart` (remove `FlutterSoundRecorder` & deferred record UI), `lib/presentation/views/note_preview/` / `attachments_screen.dart` (replace Syncfusion PDF with Flutter 3.47-compatible MIT `pdfrx`, or `open_file` system viewer fallback if `pdfrx` requires Flutter 3.50+). Optional: evaluate dropping `flutter_animate` (2 imports).
- **Acceptance criteria:**
  1. Final merged Android manifest (`build/app/intermediates/merged_manifests/...`) contains **zero** `RECORD_AUDIO` permission.
  2. Zero `syncfusion_*`, `flutter_sound`, `record`, `just_audio`, `go_router`, or zero-import package references remain in `pubspec.yaml` / `lib/`.
  3. Existing audio attachment playback (`audioplayers`) and PDF viewing/opening continue working on API 35.
  4. `flutter analyze`, full hosted CI (`privacy` + JVM), and API 35 smoke build pass.
- **Negative control:** Confirm `aapt2 dump permissions` on the built debug APK fails the check if `RECORD_AUDIO` reappears transitively.

### S2 — Warm Linen Tokens, Semantic Extensions & Offline Fonts
- **Files:** `assets/fonts/*` + `OFL.txt`, `pubspec.yaml` (register fonts; remove `google_fonts`), `lib/core/constants/app_tokens.dart`, `lib/core/themes/app_theme.dart`, `lib/presentation/view_models/app_settings_vm.dart` (default `use_dynamic_color = false`; preserve saved custom accents & explicit user choices), `lib/presentation/views/settings/settings_screen.dart` (Clean Sans / Editorial Serif / Wallpaper Color toggle), `lib/presentation/views/about/about_screen.dart` (OFL attribution), new `test/design_system_contrast_test.dart`.
- **Acceptance criteria:**
  1. Automated contrast unit tests pass all Light/Dark core + Fixed + `success`/`warning`/`info`/`vault` + high-contrast pairings (`≥ 4.5:1` text, `≥ 3:1` UI).
  2. Zero network calls or `google_fonts` references remain; `Newsreader`, `Inter`, and `JetBrains Mono` render offline; `hi`/`zh` fall back cleanly to system fonts.
  3. Reduced motion (`disableAnimations`) collapses theme/route durations to `Duration.zero`.

### S3 — Labeled Nav, 1-Tap FAB, Polish Fixes & Editor Ergonomics
- **Files:** `lib/presentation/shell/adaptive_navigation.dart` (visible labels `Home`/`Notes`/`Tasks`/`Schedule`, `72–80dp`, centered wide-screen width, zero `NavigationRail`), `lib/presentation/shell/radial_quick_create.dart` (1-tap direct on `Notes`/`Tasks`/`Schedule`; 3-action menu on `Home` or long-press), `lib/presentation/views/home/home_screen.dart` & `widgets/home_dashboard.dart` (`88dp+` FAB clearance, `80dp` `tnum` time rail reflowing at `≥ 1.5×`, `AppMotion`), `lib/presentation/views/schedule/schedule_tab.dart` (Agenda `tnum` time rail + `≥ 1.5×` reflow), `lib/presentation/views/home/widgets/notes_library_components.dart` (row-first 2-col chronological grid), `lib/presentation/views/note_editor/note_editor_screen.dart` (`624dp` max measure, bounded attachment-chip `Wrap` with `48dp` target, non-focusable docked IME formatting rail, zero cloud save glyphs), `lib/presentation/views/home/locked_notes_page.dart` & `widgets/locked_vault.dart` (`vault` register + CVD dual-coding), `integration_test/android_e2e_safe_smoke_test.dart` (adapt for 1-tap `New note` FAB).
- **Acceptance criteria:**
  1. Cold launch opens `Notes`; tapping FAB creates a note in **1 tap**; zero bottom-item overlap on `Home`/`Notes`/`Tasks`/`Schedule` at `320dp` + `2.0×` text.
  2. Zero mid-word Agenda time wrap and zero overlapping attachment chips at `320dp` + `2.0×` text.
  3. Locked-note / linked-schedule privacy tests (`03A`, `home_privacy_lifecycle_test`, `schedule_privacy_lifecycle_test`, `search_schedule_privacy_test`) all stay green.

### S4 — Sanctuary Folio Assets, Illustrations, Orphan Check & Test Hygiene
- **Files:** `android/app/src/main/res/` (adaptive icon XMLs, monochrome vector, legacy PNGs, `ic_stat_notehaven.xml`, light/dark splash `styles.xml`), `lib/presentation/widgets/empty_state_illustrations.dart` (5 `CustomPainter` vectors), `lib/data/repositories/note_repository.dart` (cross-DB orphan check invoked only on permanent purge, **never** on soft-delete), `integration_test/phase3_recovery_test.dart` (model `reconcile()` cancellation of completed-task reminders or seed `is_completed=0`), `test/android_exported_backup_qa_test.dart` (parameterize expected fixture text), `test/phase05a_home_today_acceptance_test.dart` (override `driftDbProvider`).
- **Acceptance criteria:**
  1. API 35 launcher renders adaptive + monochrome *Sanctuary Folio* cleanly; cold start shows `#141311` dark splash (no white flash); reminder notification uses `ic_stat_notehaven.xml`.
  2. Full `04A` dual-install `recovered` check passes **8/8** `recordSha256` tables without false oracle failure.
  3. Permanent purge cleans/reports orphaned cross-DB `note_id` references without touching soft-deleted Undo notes.

### S5 — Physical Device Acceptance & Portfolio Captures (NO Code Changes)
- Install frozen debug/profile APK (distinct hash from integration test binary) on physical Android 14/15/16 hardware using **synthetic data only**.
- Record: TalkBack traversal (incl. masked Vault semantics), `2×` text scale at `320dp`, Android Reduce Motion toggle, Material You toggle, OEM Doze/reboot alarm delivery, cold-start/frame-jank profile (Gate 03B), hardware biometric unlock/cancel, compositor Recents `FLAG_SECURE` check, and 6 synthetic portfolio captures (`512×512` icon + `1024×500` feature graphic).

### S6 — Owner-Gated Production Candidate & Release (Hamza Approval Required)
- Supply local `android/key.properties` + release keystore outside Git/Drive/Notion (fail-closed in `build.gradle.kts`).
- Confirm permanent `applicationId` (`com.xenaquas.notehaven`), `versionCode`/`versionName`, privacy-policy URL, license review, and distribution channel.
- Reconcile/close PRs `#2`–`#10`, merge approved candidate to protected `main`, tag release, build signed APK/AAB, re-verify signature/hash/upgrade-path on synthetic device, and publish only upon Hamza's sign-off.
