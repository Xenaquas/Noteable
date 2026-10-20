# Phase 1 — Foundation, Quality Gates and Android Baseline

> Executed 2026-10-20 on the Noteable / Digital Memory Flutter project. Scope: Phase 1 only.
> Phase 2 (privacy) and Phase 3 (recovery) were not started.

## A. Executive summary

**Objective:** create a reproducible, testable and measurable development baseline that preserves
existing behaviour and user data, without fixing the documented P0 product defects.

**Work completed**

1. Verified repository discovery and established a Phase 1 branch plus a baseline tag.
2. Recorded toolchain, dependency and build reproducibility (Flutter 3.47.5 / Dart 3.13.4).
3. Verified and extended host test infrastructure (reusable app bootstrap, deterministic fixtures).
4. Reduced analyzer diagnostics from 28 to 0 with behaviour-preserving changes.
5. Added reusable synthetic fixtures for notes, attachments, tasks, subtasks, reminders, schedules
   and backup archives, plus a fixture self-test.
6. Added an out-of-band known-failures suite that reproduces F02 (restore) and F04 (Undo); recorded
   F01/F09 as no longer reproducible and F03/F05 as source-confirmed only.
7. Ran the full quality gates on the host and the configured integration suite on an Android emulator.
8. Executed the Android smoke matrix on the disposable API 35 AVD and verified note, task and theme
   persistence across a force-stop/relaunch.
9. Wrote this report plus sanitized evidence under `docs/evidence/phase-1-2026-10-20/`.

**Final status:** foundation gates **PASS**; known-P0 reproduction **PARTIAL** (F02/F04 executable,
F03/F05 not verified). Overall Phase 1 completion: **PASS** with the open defects listed in section F.
The app was not changed in privacy, backup or database behaviour.

## B. Repository and environment baseline

| Item | Value |
|---|---|
| Workspace root | `A:\Android Flutter\digital_memory` |
| Repository discovered | Yes, existing Git repository (no re-init needed), remote `origin` |
| Starting branch / commit | `fix/phase-a-privacy` @ `6063142` (clean tree, no stashes) |
| Phase 1 branch | `phase-1/foundation-baseline` (created from that commit) |
| Baseline tag | `phase1-baseline` -> commit `6063142` |
| Flutter / Dart | 3.47.5 stable (framework `6a19cca564`) / Dart 3.13.4, DevTools 2.60.0 |
| Android toolchain | SDK 36.1.0, build-tools 36.1.0; Gradle 8.14 (SHA pinned), AGP 8.11.1, Kotlin 2.2.20 |
| JDK used by Flutter | Android Studio JBR 21.0.10 (PATH `java` is 17; not used by the build) |
| Doctor caveat | Android toolchain reports some licenses unaccepted; unchanged during this phase |
| Dependencies | `flutter pub get` succeeded from the committed lockfile, no upgrade performed |
| Dart inventory (current) | 67 files under `lib/`, 7 under `test/`, 1 under `integration_test/` (75 total) |

Evidence: [doctor](../evidence/phase-1-2026-10-20/logs/03-flutter-doctor.txt),
[versions](../evidence/phase-1-2026-10-20/logs/04-versions.txt),
[pub get](../evidence/phase-1-2026-10-20/logs/01-pub-get.txt).

Files inspected: `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `README.md`,
`lib/main.dart`, `lib/app/app.dart`, `lib/presentation/view_models/di.dart`, both database
classes, `test/widget_test.dart`, `test/support/privacy_fixture.dart`, the note/task/schedule
repositories, Android manifest/gradle configuration, and the local review docs
(`docs/CURRENT_STATUS.md`, `APP_FEEDBACK.md`, `DART_CODE_REVIEW.md`, `VERIFICATION.md`).

## C. Changes implemented

All changes are behaviour-preserving except the explicitly noted deprecation replacements.
Full diff: 11 files, +44/−50 (the large-file diffs were kept minimal by preserving the original
mixed line endings).

### Analyzer fixes

| File | Diagnostic | Change |
|---|---|---|
| `lib/core/services/note_authorization.dart` | `curly_braces_in_flow_control_structures` | wrapped the early return in braces |
| `lib/data/local/databases/app_drift_database.dart` | 4x `use_super_parameters` | `TasksDao/SchedulesDao/RemindersDao/TaskLabelsDao` now use `super.db` |
| `lib/presentation/views/home/widgets/dashboard_metrics.dart` | `withOpacity` deprecated | `withValues(alpha: 0.6)` |
| `lib/presentation/views/home/widgets/locked_vault.dart` | redundant `!`, `withOpacity` | removed no-op assertion; `withValues(alpha: 0.3)` |
| `lib/presentation/views/note_editor/note_editor_screen.dart` | BuildContext across async gap; `onReorder`; `surfaceVariant` | `mounted` guard; `onReorderItem`; `surfaceContainerHighest` |
| `lib/presentation/views/note_preview/note_preview_screen.dart` | BuildContext across async gap; dead null check (2 warnings) | `mounted` guard; removed unreachable `bytes == null` branch |
| `lib/presentation/views/schedule/schedule_tab.dart` | closure variable; explicit null comparison | function declaration; null-aware operator |
| `lib/presentation/views/settings/notification_center_screen.dart` | 3x `withOpacity` | `withValues(alpha: ...)` |
| `lib/presentation/views/settings/settings_screen.dart` | deprecated `RadioListTile.groupValue/onChanged` | wrapped in `RadioGroup<T>` (same selection/pop behaviour) |
| `lib/presentation/views/tasks/task_editor_screen.dart` | `onReorder`; 5x `withOpacity`; unused `_friendlyDate` | `onReorderItem`; `withValues`; removed unreferenced helper |

Runtime behaviour: unchanged for all items. `onReorderItem` receives an already-adjusted index
(unlike `onReorder`), so the old manual decrement was removed. `RadioGroup` reproduces the prior
radio sheet semantics (system/light/dark selection and pop with the chosen value).

### Test infrastructure and fixtures

- `test/support/privacy_fixture.dart`: `open({bool seed = true})` so Phase 1 tests can reuse the
  isolated app bootstrap without the privacy seed rows (default unchanged).
- `test/support/phase1_fixtures.dart` (new): deterministic synthetic records with caller-supplied
  IDs and timestamps in fixture-owned temporary directories; asserts the Drift database stays
  inside that directory. Builds legacy notes archives, single-object archives, and malformed archives.
- `test/phase1_fixture_test.dart` (new): self-test of the fixture layer (notes, attachment,
  task/subtask completion, reminder row, schedule, archive shapes, isolation).
- `test_known_failures/known_p0_test.dart` (new, outside `test/`): executable F02 and F04
  reproductions that are expected to fail on this baseline.
- `test_known_failures/README.md` (new): finding status contract for the known-failures suite.
- `.gitignore`: added protections for local databases, keystores, `key.properties`, env files and
  the sanitized evidence folder's raw-data directory.

No database schema, migration, privacy, restore, export or UI-flow code was changed.

## D. Analyzer and automated tests

| Gate | Before | After |
|---|---|---|
| `flutter analyze` | 28 diagnostics: 4 warnings, 24 info (exit 1) | **No issues found!** (exit 0) |
| `flutter test` | 30/30 passing (Phase A baseline, observed this session) | **31/31 passing** (fixture self-test added) |
| `flutter test test_known_failures` | not present | **2 expected failures** (F02, F04), exit 1 by design |
| `flutter test integration_test/phase_a_privacy_test.dart -d emulator-5560` | n/a | **8/8 passed** (exit 0) |
| `flutter build apk --debug` | n/a | **PASS**; 4 builds recorded; final 101.6 s, 221,896,716 bytes |

Commands (exact):

```powershell
flutter pub get
flutter analyze                     # exit 0, no issues
flutter test --no-pub --concurrency=1   # 31/31
flutter test test_known_failures --no-pub --concurrency=1  # 2 expected failures
flutter test integration_test/phase_a_privacy_test.dart -d emulator-5560 --no-pub
flutter build apk --debug --no-pub  # exit 0
```

Logs: [analyze before](../evidence/phase-1-2026-10-20/logs/02-analyze-before.txt),
[analyze final](../evidence/phase-1-2026-10-20/logs/15-analyze-final.txt),
[test final](../evidence/phase-1-2026-10-20/logs/16-test-final.txt),
[known failures](../evidence/phase-1-2026-10-20/logs/17-known-failures.txt),
[integration](../evidence/phase-1-2026-10-20/logs/11-integration-android-retry.txt),
[final build](../evidence/phase-1-2026-10-20/logs/18-build-apk-final.txt).

Test repeatability: the full host suite was run twice consecutively with the same 31 passing
results and zero leftover fixture directories in the system temp folder
([run 1](../evidence/phase-1-2026-10-20/logs/06-test-after-fixes-run1.txt),
[run 2](../evidence/phase-1-2026-10-20/logs/07-test-after-fixes-run2.txt)).

Notes: the historical F12 defect (widget test missing the SharedPreferences override) had already
been repaired by privacy commit `6063142`; Phase 1 verified the repaired bootstrap, production-DB
isolation and repeatability, and added the Phase 1 fixture layer rather than duplicating it.
An earlier integration attempt stalled after install (no test started) and is retained as
[logs/11-integration-android.txt](../evidence/phase-1-2026-10-20/logs/11-integration-android.txt);
the retry completed with 8/8 passing.

## E. Android emulator QA

| Item | Value |
|---|---|
| Emulator | `Noteable_Privacy_API35_20261019` (disposable AVD), serial `emulator-5560` |
| Model / OS | `sdk_gphone64_x86_64`, Android 15 / API 35, x86_64, 1080x2400 |
| Build installed | debug APK from `flutter build apk --debug`, installed with `adb install -r` |
| Data used | synthetic only; note `Phase1_title`, task `Phase1_smoke_task`, dark theme |

**Smoke matrix results**

| Check | Result | Evidence |
|---|---|---|
| Cold launch to Home | PASS | uiautomator dump; no fatal exception in logcat |
| Navigation All/Notes/Tasks/Schedule | PASS | tab semantics opened each pane |
| Create note, autosave indicator | PASS | `Saved` semantics; row in database |
| Note preview (read-only) | PASS | preview shows title, body, category, date |
| Edit note persists | PASS | title edit visible in list and database |
| Create task | PASS | task row present with saved title |
| Task due date in schedule context | PASS | Schedule summary counted `Tasks 1` |
| Schedule screen opens | PASS | Today/Week, summary, day strip rendered |
| Theme change to Dark | PASS | Settings shows `Theme Dark`; pref `theme_mode=2` |
| Relaunch persistence | PASS | note, task and dark theme survived force-stop + relaunch |
| Narrow viewport (720x1280) | PASS | layout adapted; no exception; reset afterwards |
| Keyboard interaction while editing | PASS | `mInputShown=true`; no crash; typing accepted |

**Runtime exceptions:** none observed in the app logcat during the session; no RenderFlex overflow
reported. **Secure window:** `dumpsys window` shows the `SECURE` flag on the app window
([flags](../evidence/phase-1-2026-10-20/logs/14-window-flags-secure.txt)), so `adb screencap` of app
screens is intentionally black. Screenshots are therefore retained only as proof of that behaviour
([screenshots](../evidence/phase-1-2026-10-20/screenshots/)); UI evidence is the semantic dump plus
database/preference reads in [device-state.json](../evidence/phase-1-2026-10-20/device-state.json).

**Responsiveness observations (debug build, emulator only — not release measurements):**
cold start via `am start -W` reported `WaitTime` 13.3 s and 13.7 s on two launches; the Android
permission flow (notification + alarms settings) occurred before the first Home frame; no measured
frame timings or FPS values are claimed. Performance work is deferred to Phase 6.

## F. Known P0 defects

| Finding | Status at this baseline | Evidence / expected later work |
|---|---|---|
| F01 locked-content bypass | **NOT REPRODUCIBLE** — remediated by commit `6063142`; locked note/body is redacted at repository and route level | Passing tests `test/note_repository_privacy_test.dart`, `test/privacy_routes_test.dart`; no new reproduction test added |
| F02 restore cannot insert missing IDs | **REPRODUCED (known failure)** — non-null-ID upsert now throws `StateError: Note not found` (fail-closed) and inserts nothing | `test_known_failures/known_p0_test.dart` test 1; restore/import remains Phase 3 |
| F03 notes-only export | **NOT VERIFIED at runtime** — source-confirmed; export invokes the share sheet, so no host reproduction was attempted | `lib/core/services/backup_service.dart`; fixture archives prepared for Phase 3 |
| F04 delete/Undo loses the note | **REPRODUCED (known failure)** — `copyWith(id: null)` keeps the deleted ID; upsert throws and the row is not recreated | `test_known_failures/known_p0_test.dart` test 2 |
| F05 temporary attachment paths | **NOT VERIFIED** — source-confirmed risk (picker paths stored directly) | needs device picker/cache-cleanup scenario |
| F09 weak PIN/session | **NOT REPRODUCIBLE** — remediated by commit `6063142` (secure verifier, throttling, scoped grants) | Passing `test/lock_service_test.dart`, `test/note_authorization_test.dart` |

The known-failures suite is deliberately outside `test/`; `flutter test` therefore stays green
while the failing reproductions are run explicitly.

## G. Remaining risks

1. **P0 product defects remain open** (F02, F03, F04, F05) and block release; Phase 1 did not fix them.
2. **No physical-device verification**: biometrics, real alarms/Doze, performance and talkback were
   not tested. Only the disposable API 35 emulator was used.
3. **Screenshots of app screens cannot be captured** because `FLAG_SECURE` is active; UI claims rely
   on semantic dumps, database and preference reads.
4. **Debug-only performance numbers** (e.g. ~13 s cold start on the loaded emulator) are not release
   measurements and must not be cited as performance results.
5. **One integration attempt stalled** after install before any test started; the retry passed.
   The failure mode was not diagnosed (no code change made in response).
6. **Android licenses are not fully accepted** on this machine; unrelated to app code, but CI/other
   machines must resolve this to reproduce unsigned debug builds with full platform components.
7. **F02 behaviour changed by the privacy commit**: a missing-ID restore now fails closed with an
   exception instead of silently reporting success. Phase 3 must define the intended restore
   error handling; this report records the current behaviour, not a fix.

## H. Phase readiness

**Phase 1 gates: PASS.** Repository baseline and rollback tag exist, the environment is documented,
host tests are reproducible, the analyzer is clean, fixtures are reusable, the Android debug build
succeeds, and the smoke/persistence matrix passed on an isolated emulator.

**Known-P0 reproduction: PARTIAL** (2 executable reproductions, 2 already remediated, 2 not verified).
**Android acceptance: PASS for this emulator only; NOT VERIFIED for physical devices and other
platforms.**

**Recommended next action:** obtain approval to start Phase 2 (Privacy & Authentication), carrying
forward the open F02/F03/F04/F05 work into Phase 3 recovery. Do not mark the app release-ready.
