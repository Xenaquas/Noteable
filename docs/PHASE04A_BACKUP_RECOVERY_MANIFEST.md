# Phase 04A — Dual-Install Backup, SAF Export, Crash Recovery & Upgrade Acceptance Manifest

**Base Verified Candidate:** `integration/nh-rc-combined-2026-12-25` @ `97f90acb76b211cea720b36b380edd807cc729e4 (ported from original frozen commit on 4e8bfa0)` (PR #8)  
**Feature Branch:** `integration/nh-phase06r-consolidated-2026-12-25` (orig: `fix/nh-backup-recovery-acceptance` @ `2d5733b`)  
**Backup Format (Canonical):** `.nblbackup` (AES-256-GCM + Argon2id; legacy `.zip` notes-only import preserved via `LegacyBackupReader`)  
**Data Policy:** Synthetic disposable fixture data only. Never use real user databases, private notes, real PINs, or production keystores.

---

## 1. Synthetic Fixture Provenance (`integration_test/phase3_recovery_test.dart`)

The native `source` role seeds a clean empty installation with deterministic synthetic entities and records `phase3-source-proof.json` (counts, attachment SHA-256 digests, and canonical per-table row hashes):

| Table / Domain | Synthetic Fixture Records | Key Integrity & Metadata Checks |
| :--- | :--- | :--- |
| `notes` | 2 (`id=101` public + native Quill autosave edit; `id=202` locked private) | Preserves `content_plain`, `content_json`, `is_locked`, `created_at`, `updated_at` |
| `attachments` | 2 (`Evidence 1.txt` -> note 101; `Evidence 2.txt` -> note 202; 1025 B & 1026 B) | Exact SHA-256 byte digest match & remapped `note_id` |
| `tasks` | 1 (`id=301` linked to note 101) | Preserves `due_at`, `reminder_at`, `sort_index`, `note_id` |
| `task_subtasks` | 2 (`id=401` completed, `id=402` pending -> task 301) | Preserves completion state, `sort_index`, `task_id` |
| `schedules` | 1 (`id=501` linked to locked note 202) | Preserves `start_at`, `end_at`, `note_id` |
| `reminders` | 3 (`task:301`, `schedule:501`, `note:202`) | Preserves `owner_type`, remapped `owner_id`, `fire_at` |
| `task_labels` | 1 (`id=701` `#abcdef`) | Preserves label name/color |
| `task_label_links` | 1 (`301:701`) | Preserves remapped composite link |
| Portable prefs | 4 (`locale=fr`, `font_size_scale=1.2`, `attachments_sort=nameAz`, `focus_sort=priority`) | Restored in clean mode; retained on merge |
| Credentials | Random ephemeral 6-digit synthetic PIN + random 24-byte base64 passphrase | Never exported in `.nblbackup`; never committed to Git/Drive/Notion |

---

## 2. Deterministic Dual-Install Android SAF Orchestration Sequence (Antigravity)

Run on **two authorized disposable installs/AVDs** (`AVD_SRC` and `AVD_TGT`, or sequential clean installs with recorded distinct `android_id` / install proof and verified external `.nblbackup` transfer). Do **not** mock SAF or copy raw SQLite DB files between installs.

1. **Record Build & Install Identity (Both Installs):**
   - Record exact Git SHA, standard APK SHA-256 vs integration APK SHA-256, `applicationId` (`com.xenaquas.notehaven`), AVD name/API level, and `adb shell settings get secure android_id` for both `AVD_SRC` and `AVD_TGT`.
2. **Stage 1 — `source` (on `AVD_SRC`):**
   ```powershell
   adb -s <SRC_SERIAL> shell "run-as com.xenaquas.notehaven sh -c 'mkdir -p app_flutter && printf source > app_flutter/phase3-qa.role'"
   flutter test --no-pub integration_test/phase3_recovery_test.dart -d <SRC_SERIAL>
   ```
   - Verify `phase3-source-proof.json` and `app_flutter/backup-output/*.part.nblbackup` exist.
3. **Stage 2 — `source_reopened` (on `AVD_SRC` after `am force-stop`):**
   ```powershell
   adb -s <SRC_SERIAL> shell am force-stop com.xenaquas.notehaven
   adb -s <SRC_SERIAL> shell "run-as com.xenaquas.notehaven sh -c 'printf source_reopened > app_flutter/phase3-qa.role'"
   flutter test --no-pub integration_test/phase3_recovery_test.dart -d <SRC_SERIAL>
   ```
   - Confirms committed native autosave, counts, and SHA-256 digests survive process stop.
4. **Stage 3 — `save_cancel` & `save` (Interactive Android SAF via UIAutomator on `AVD_SRC`):**
   - Set `phase3-qa.role` to `save_cancel`, launch `phase3_recovery_test.dart`, dismiss Android DocumentsUI (`KEYCODE_BACK` / Cancel via `uiautomator`), verify `nativeDestinationReadback == CANCELED` and source `.part.nblbackup` retained.
   - Set `phase3-qa.role` to `save`, launch `phase3_recovery_test.dart`, confirm Android DocumentsUI `SAVE` button via `uiautomator` into shared Downloads/Documents storage, verify `nativeDestinationReadback == PASS` (full SHA-256 readback inside `MainActivity.kt`), and pull the SAF-exported `.nblbackup` file to host staging (`<HOST_STAGING>/exported_saf.nblbackup`) with its SHA-256 digest.
5. **Stage 4 — Verify Exported SAF Artifact on Host (`test/android_exported_backup_qa_test.dart`):**
   - Run the previously skipped Android-exported QA test against the real SAF-exported synthetic `.nblbackup` (passing `NOTEHAVEN_QA_BACKUP_FILE` and `NOTEHAVEN_QA_BACKUP_PASSPHRASE` ephemerally in shell env only — never commit values).
6. **Stage 5 — `target` (on Separate Empty `AVD_TGT`):**
   - Confirm `AVD_TGT` is empty (`counts == 0`, no PIN), transfer the SAF-exported `.nblbackup`, `phase3-transfer-secret.json`, and `phase3-source-proof.json` into `AVD_TGT` app sandbox (`phase3-transfer.nblbackup`), set `phase3-qa.role` to `target`, and run `phase3_recovery_test.dart`.
   - Verifies: unauthenticated denial -> local target PIN enrollment -> clean restore -> exact counts/attachment SHA-256/canonical record hashes/preferences -> locked note denial after `relock()` -> wrong password denial -> merge non-collision -> corrupted ciphertext denial -> tampered manifest denial -> mid-restore cancellation rollback -> low-storage denial -> legacy ZIP notes-only compatibility.
7. **Stage 6 — `crash` -> `recovered` -> `target_retry` (Process-Death Crash Recovery on `AVD_TGT`):**
   - Set `phase3-qa.role` to `crash` and run `phase3_recovery_test.dart` (triggers mid-restore process death / journaled fault).
   - Set `phase3-qa.role` to `recovered` and run `phase3_recovery_test.dart` (verifies `RestoreRecovery.recover` restores exact pre-crash workspace state and clears recovery lock).
   - On a clean empty target state (retaining target PIN), set `phase3-qa.role` to `target_retry` and run `phase3_recovery_test.dart` (verifies clean retry completes with exact source proof match).

---

## 3. Evidence Matrix Template (Antigravity Device Execution)

| Case | Status (`PASS`/`FAIL`/`BLOCKED`/`UNVERIFIED`) | Command / Log Path | Artifact / Hash Notes |
| :--- | :--- | :--- | :--- |
| Host Phase 04A suite (`test/phase04a_backup_recovery_acceptance_test.dart`) | Verify on exact SHA | `flutter test --no-pub test/phase04a_backup_recovery_acceptance_test.dart` | Host only |
| Host Drift migration 10-fixture matrix (`test/phase4_migration_test.dart`) | Verify on exact SHA | `flutter test --no-pub test/phase4_migration_test.dart` | Synthetic v1/v2/v3 only |
| Dual-install SAF `source` -> `source_reopened` | Pending Antigravity AVD | `phase3_recovery_test.dart` (`AVD_SRC`) | Record `android_id` + APK SHA-256 |
| Interactive SAF `save_cancel` & `save` (UIAutomator) | Pending Antigravity AVD | `phase3_recovery_test.dart` + `uiautomator` | Record exported `.nblbackup` SHA-256 |
| `test/android_exported_backup_qa_test.dart` (real SAF artifact) | `SKIP` until SAF artifact supplied | Env-gated host check on SAF file | Unskip only with real synthetic SAF file |
| Separate empty install `target` (denial, corrupt, cancel, merge, legacy) | Pending Antigravity AVD | `phase3_recovery_test.dart` (`AVD_TGT`) | Record distinct `android_id` |
| Process-death `crash` -> `recovered` -> `target_retry` | Pending Antigravity AVD | `phase3_recovery_test.dart` (`AVD_TGT`) | Record counts/hashes after restart |
