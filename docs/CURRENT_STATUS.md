# Current status

**As of:** 25 December 2026 (IST)
**Consolidated branch:** `feat/notehaven-rename-consolidate-2026-12-25` (branched from verified combined PR #8 head `4e8bfa008149f4965634f3ee1ae117b8a7d3d837`, which integrates PR #3 + #4 + #5 + #6 + #7 and already contains all app code from PR #2).
**Release decision:** **NO-GO** for production Play Store release. Owner-approved private sideload debug APK is built locally inside `A:\Android Flutter\NoteHaven - Prod-app\` (NOT release-signed, NOT uploaded to public GitHub or Drive).

## Changes completed on 25 December 2026 (Rename & Consolidation)

- **Full identity & package rename:** `pubspec.yaml` (`name: notehaven`), 83 Dart files (`package:notehaven/`), Android (`com.xenaquas.notehaven`, Kotlin sources moved under `com/xenaquas/notehaven/`), iOS/macOS (`com.xenaquas.notehaven`, `NoteHaven`), Linux (`notehaven`, `com.xenaquas.notehaven`), Windows (`notehaven`, `NoteHaven`), Web (`NoteHaven`), MethodChannels (`notehaven/privacy_capture`, `notehaven/backup_io`), and backup filename prefix (`notehaven_*.nblbackup`).
- **Backward-compatible storage/crypto fallbacks:**
  - `AppConstants.resolveDatabasePath`: fresh installs use `notehaven.db`, `notehaven_drift.db`, and `notehaven_restore_journal.db`; existing installs keep opening legacy `second_brain.db`, `second_brain_drift.db`, and `noteable_restore_journal.db` in place (zero split-brain/WAL copy risk).
  - `PinStore`: primary key `notehaven.pin.v2` with automatic verified migration and cleanup from `noteable.pin.v2`, `noteable.pin.v1`, and legacy `app_pin` (preserving failure counters and lockouts).
  - `BackupArchive` / `WorkspaceSnapshot`: writes `NOTEHAVEN1\n` / `notehaven.workspace` and reads legacy `NOTEABLE1\n` / `noteable.workspace` archives.
  - UI copy fixed: `about_screen.dart` and `privacy_security_screen.dart` now accurately say `.nblbackup`.
- **Fail-closed release signing:** `android/app/build.gradle.kts` reads owner-supplied `android/key.properties` only when present and rejects `*Release*` assemble/bundle/package tasks when absent (no silent debug-key fallback for production).
- **CI updated:** `.github/workflows/flutter-privacy.yml` now runs `com.xenaquas.notehaven.CaptureProtectionGuardTest`.
- **Compatibility regression coverage:** Added `test/notehaven_rename_compat_test.dart` and updated `test/lock_service_test.dart` and `test/capture_protection_test.dart`.

## Open release blockers (NO-GO)

1. **Private release signing custody:** No `android/key.properties` or release keystore configured; owner must supply securely outside Git/Drive/Notion.
2. **In-place upgrade note:** Changing `applicationId` from `com.example.digital_memory` to `com.xenaquas.notehaven` creates a separate Android install rather than updating an older `com.example.digital_memory` install in place. Users with real data on an older install should export an encrypted `.nblbackup` and restore (once Phase 04A passes).
3. **Dual-install SAF recovery (Phase 04A):** **BLOCKED / OPEN**.
4. **Notification role matrix (Phase 04B):** Only `role=full` passed on historical emulator; `denied`, `regranted`, `inexact`, `reopened`, and `rebooted` remain unrun.
5. **Physical Android acceptance & Gate 03B performance baseline (Phase 05):** **BLOCKED / OPEN**.
6. **Storage encryption at rest:** Live SQLite databases and app-private media remain **plaintext at rest**; only exported `.nblbackup` archives use Argon2id + AES-256-GCM.
7. **Deferred audio recording & `RECORD_AUDIO`:** Declared in `AndroidManifest.xml` while audio recording remains deferred.
8. **Zero one-frame transition / Recents compositor pixels / Dart-only restart vs live guard:** **UNVERIFIED**.
9. **Owner approvals:** Merge to protected `main`, tag/version bump, store listing, privacy policy URL, and Play Console submission remain gated on Hamza.

---

## Historical snapshot — 20 December 2026

**Release-candidate branch:** `release/notehaven-rc-2026-12-20` (based on local commit `74007ed36be180b70a4edfcce6d9634367b4f7ce`, which descends directly from `origin/main` `cf557f2cb4d174fda2098dca77479ded5e7f08b3` and `codex/notehaven-v1-ux` `80e9cb28e8c40d633249a5c6e4d3dd9e420379cb`).  
**Release decision:** **NO-GO** for production release. This PR prepares a reviewable source-and-docs candidate only; it does not mean the app is signed, deployed, or store-released.

## Validation executed on 20 December 2026

Toolchain: Flutter `3.47.5` (`6a19cca564`), Dart `3.13.4` (`windows_x64`), matching `.github/workflows/flutter-privacy.yml`.

| Check | Result | Notes |
|---|---|---|
| `git diff --check` | **PASS** | Exit 0 (0 whitespace issues) |
| `flutter analyze --no-pub` | **PASS** | Exit 0 — `No issues found! (ran in 47.8s)` |
| `flutter test --no-pub test/home_upcoming_schedule_test.dart` | **PASS** | 2/2 passed (1s) |
| `flutter test --no-pub --reporter compact` | **PASS** | **554 passed, 0 failed, 1 skipped** (`161.5s`, exit 0). Skipped: `test/android_exported_backup_qa_test.dart` (requires explicit synthetic Android artifact via env vars). |
| Secret & sensitive-file scan | **PASS** | 0 private key/API/token hits in `origin/main..74007ed`, working-tree diff, or untracked text files; 0 `.env`/keystore/DB/APK/AAB/backup files staged. |
| Android emulator / physical device | **BLOCKED** | `adb devices -l` returned empty and `emulator -list-avds` returned empty on this host on 20 Dec 2026. |
| Fresh APK build / release signing | **BLOCKED / OPEN** | No `android/key.properties` or keystore present; `release` build type still signs with `debug` config. |

## Prior Template 03B-R evidence (8 December 2026, historical emulator baseline)

Recorded in `docs/rebrand/antigravity/template03/03b_native_closure/`:

- Frozen debug APK `app-debug-03b-frozen.apk` (`SHA-256: 106FE935E598793925275A9DA37C1A9D530B8E8FF6681E3D8015A32092A98414`, archived locally outside Git) passed on API 35 `emulator-5554` (`NoteHaven_E2E_20261205_Clean`):
  - `integration_test/android_e2e_safe_smoke_test.dart`: 1/1 PASS
  - `integration_test/phase_a_privacy_test.dart`: 8/8 PASS
  - `integration_test/notehaven_ux_03c_native_test.dart`: 3/3 PASS
  - `integration_test/phase4_reliability_test.dart` (`role=full`): 1/1 PASS (variants `denied`, `regranted`, `inexact`, `reopened`, `rebooted` remain unrun)
  - Scoped `FLAG_SECURE` verified ON in Recents (`c1_flags_recents.txt`) and PIN setup, OFF on public foreground screens.
- **Manifest drift since 03B-R (verified 20 Dec 2026):** `test_input_manifest.txt` matches 76/76 entries, while `build_input_manifest.txt` matches 103/106. Three files were modified on 20 Dec 2026 (18:17–18:29 IST) after 03B-R:
  - `lib/presentation/views/home/home_screen.dart`
  - `lib/presentation/views/home/widgets/home_dashboard.dart` (adds `homeTodaySchedulesProvider`, `filterVisibleTodaySchedules`, and Upcoming Schedule section)
  - `lib/presentation/views/schedule/schedule_tab.dart` (`FittedBox` overflow fix on calendar day numbers)
  - Plus new `test/home_upcoming_schedule_test.dart` and `.gitignore` updates.
  - Because these edits occurred after 03B-R, the 8 Dec emulator APK no longer represents the latest source tree; native re-verification is required before release.

## Provenance note — active local environment

During the 20 Dec 2026 audit, IDE/agent processes (`Code`, `codex`, `MiniMax Code`, `qwen-code-desktop`) were running on the host while the 18:17–18:29 IST edits landed in `A:\Android Flutter\digital_memory`. To preserve safety and follow the one-writer rule, this release-candidate branch was assembled and committed from a **separate isolated worktree** after capturing a verified non-secret recovery snapshot (`A:\Android Flutter\_notehaven_recovery_snapshot_20261220`). Before merging this PR, confirm no concurrent local session has unsaved follow-up edits.

## Open release blockers and limits

1. **Android `applicationId`:** Still `com.example.digital_memory` in `android/app/build.gradle.kts`.
2. **Release signing:** `buildTypes.release` still uses `signingConfigs.getByName("debug")`; no release keystore or `key.properties` configured.
3. **Storage encryption at rest:** Live SQLite databases (`second_brain.db`, `second_brain_drift.db`) and local media are **plaintext at rest**. App lock / locked notes are authorization gates, not database encryption.
4. **Drift v2-to-v3 migration gap:** `app_drift_database.dart` adds `tasks.sortIndex` only when `from == 1` and `schedules.noteId` when `from < 3`. No separate `from == 2` branch exists for `tasks.sortIndex`.
5. **Dual-install SAF recovery (`phase3_recovery_test.dart`):** **BLOCKED** — requires multi-role `source`/`target`/`crash` orchestration with Android SAF picker automation.
6. **Notification role matrix (`phase4_reliability_test.dart`):** Only `role=full` passed on emulator; `denied`, `regranted`, `inexact`, `reopened`, and `rebooted` remain unrun.
7. **Physical Android acceptance & performance baseline (Gate 03B):** **BLOCKED** — no physical Android device attached.
8. **Deferred audio recording & permissions:** Audio recording is deferred, yet `RECORD_AUDIO` remains declared in `AndroidManifest.xml`.
9. **Backup extension copy mismatch (Low):** `about_screen.dart:244` and `privacy_security_screen.dart:113` say `.nhbackup`, while `backup_service.dart:266`, `encrypted_backup_destination.dart:13,28`, `settings_screen.dart:569`, and `MainActivity.kt:104,109` use `.nblbackup`.
10. **Historical launcher-label bug resolved in source:** `AndroidManifest.xml` now uses `android:label="NoteHaven"`, and zero `Digital Memory` / `Second Brain` user-facing strings remain in `lib/` (pending device confirmation).
11. **Store/distribution materials:** Play Console eligibility, privacy notice, and release assets remain Hamza's review/approval gates.

## Existing Git history note

Earlier remote commits on `origin/main` (including `b2bd2c3` and `6063142`) remain untouched. No force-push or history rewrite was performed. Raw screenshot/XML/archive bundles remain excluded from this PR via `.gitignore` and preserved in the local recovery snapshot.
