# Native Role AVD Runbook & Execution Status (03B-R)

## 1. Host Environment & Capacity
- **Disk**: `A:\` `100.41 GB` free, `C:\` `19.4 GB` free
- **AVDs Available**: `NoteHaven_E2E_20261205_Clean` (disposable, `sdk_gphone64_x86_64`, API 35), `NoteHaven_E2E_20261204`, `NoteHaven_E2E_20261204_R2`, `NoteHaven_Phase5_QA`, `NoteHaven_Schedule_Settings_QA`, `Pixel_6a`.
- **Target Disposable Serial**: `emulator-5554` (`NoteHaven_E2E_20261205_Clean`). Historical AVDs were left untouched.

## 2. `integration_test/phase4_reliability_test.dart` — **EXECUTED & PASSED**
- **Provisioning Commands**:
  ```powershell
  adb -s emulator-5554 shell "run-as com.example.digital_memory sh -c 'mkdir -p app_flutter && printf recovered > app_flutter/phase3-qa.role && printf full > app_flutter/phase3-phasefour.role'"
  adb -s emulator-5554 shell pm grant com.example.digital_memory android.permission.POST_NOTIFICATIONS
  adb -s emulator-5554 shell appops set com.example.digital_memory SCHEDULE_EXACT_ALARM allow
  flutter test --no-pub integration_test/phase4_reliability_test.dart -d emulator-5554
  ```
- **Result**: **PASS** (`00:41 +1: All tests passed!`, `phase4_exit=0`, integration APK `SHA-256: 5F620721AF2F41A3D118FBA27EDB8E13A95E9FA91C37C95EA91389A74E03E356`, raw log `evidence/int_phase4_reliability.log`).
- **Remaining Role Variants**: Additional single-AVD role passes (`denied`, `regranted`, `inexact`, `reopened`, `rebooted`) require sequential re-provisioning of `phase3-phasefour.role` + permission revocation/reboot between runs.

## 3. `integration_test/phase3_recovery_test.dart` — **BLOCKED (Multi-Role SAF / Dual-Install Contract)**
- **Exact Contract**: Requires sequential multi-role orchestration across `source` -> `source_reopened` -> `save` (interactive Android SAF `EncryptedBackupDestination` export) -> `target` (separate empty target AVD) -> `crash` (kill mid-restore) -> `recovered` -> `target_retry` using `phase3-qa.role`.
- **Blocker**: Interactive Android SAF picker export/import across separate `source` and `target` AVD installations cannot be driven end-to-end inside `flutter test` without external SAF UI automation (`uiautomator`) across two clean installs.
