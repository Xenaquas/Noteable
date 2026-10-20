# Reproducing the Phase 3 Android acceptance boundary

This workflow is for **synthetic-only disposable AVDs**, never a user's phone or existing data-bearing emulator. The fixture includes a bounded real low-storage test. Keep the device-preview APK separate from integration APKs.

## Devices and safety

The runner `test_driver/phase3_android_qa.py` accepts only:

| Serial | Required AVD name | Purpose |
| --- | --- | --- |
| `emulator-5560` | `Noteable_Recovery_A_API35_20261020` | Source A |
| `emulator-5562` | `Noteable_Recovery_B_API35_20261020` | Independent target B |

Provision new Android 15/API 35 x86-64 AVD directories outside the repository. The actual guest `/data` partition was approximately 6 GiB even though configuration requested 2 GiB. Verify the actual free space. The storage test refuses a target with 6 GiB or more free, writes only its generated `phase3-qa-storage-filler`, and deletes that fixture in `finally`. No database reset, uninstall, clear-data or install fallback exists in the runner. Installation checks exact AVD identity, completed boot, available space and an existing fixture role marker before `adb install -r`.

`NOTEABLE_ADB_BINARY` and `NOTEABLE_FLUTTER_BINARY` can select local executable paths. Otherwise the runner uses PATH/Android SDK settings, with the recorded Windows SDK fallback. Run Flutter CLI operations serially to avoid shared-cache compiler contention.

## Source and portable boundary

Build the integration APK using `flutter build apk --debug -t integration_test/phase3_recovery_test.dart --no-pub`; keep a separate copy. Build the ordinary application APK from `lib/main.dart` separately.

Use the Python runner with these actions, providing the explicit serial:

1. `install --apk <integration-apk>` on new source A.
2. `run --role source`, then `result --role source`. Require driver exit 0 and the PASS result. Source setup refuses nonempty databases or an existing source PIN.
3. `run --role source_reopened` performs actual force-stop/relaunch and verifies committed body, counts and hashes.
4. `run --role save_cancel`, cancel the Android document picker, require driver exit 0. Repeat `run --role save`, select **local Downloads**, and require native destination size/hash verification. Do not use a cloud provider.
5. `capture` retains the encrypted archive, runtime-generated synthetic passphrase fixture and hash-only proof in a private host temporary directory. Source PIN/verifier and database files are not copied.
6. Stop only the verified source AVD if memory requires it. Boot independent target B, explicitly `install` its integration APK and `receive`. The runner transports ASCII base64 and verifies exact read-back bytes, avoiding Windows ADB stdin's Ctrl-Z truncation.
7. `run --role target` and `result --role target`. This requires empty target databases and no source credential, enrolls its own new PIN, verifies clean restore, semantic record/media hashes, preferences, private access, collision merge, malformed input, cancellation, low storage and bounded legacy import.

`target_retry` exists only to retain an already locally enrolled target QA PIN after a rejected attempt **while all eight target tables remain empty**. It requires the explicit role and target-only credential fixture. It does not turn a populated target into an empty one. Initial failed runs and the reason for retry remain in the evidence.

The `launch` action starts a role without a Flutter driver; `drive` later connects to the existing VM URI stored in ignored build output. This allows independent native execution while one host Flutter command runs. A passing result marker alone is insufficient: check native test output and require driver exit 0.

## Actual process termination and startup recovery

After the successful target scenarios, retain the target's before-state counts, file hashes and all four fixture preference values. Start `crash`. Wait for the flushed `app_flutter/phase3-crash-ready` marker at the `between databases` checkpoint, then force-stop **only this task package on B**. This deliberately leaves the durable journal after the notes commit.

Install the current ordinary `main.dart` debug APK using the runner's explicit update checks. Launch the normal activity. `RecoveryBootstrap` must finish compensation before normal providers use the workspace; do not call recovery directly from a verification fixture as a substitute.

Update B with the current integration APK and run `recovered`. Require empty operational intent, exactly the before-state counts/media hashes and portable preferences, native test success and driver exit 0. Run `integration_test/phase_a_privacy_test.dart` separately for the eight privacy regressions; its secure-storage test uses a separate QA namespace, while route fixtures use real Sqflite with isolated fixture directories and mock preference/channel boundaries.

## Evidence and limits

Record SDK/ABI, install/update outcomes, driver exit codes, sanitized assertion output, entity counts, canonical hashes, media SHA-256, low-space byte count and actual secure-window flags. Never commit synthetic PINs, passphrases, raw private payloads, VM authentication URIs or private transfer fixtures. Do not disable `FLAG_SECURE` for screenshots.

The [canonical report](PHASE_03_BACKUP_RECOVERY_REPORT.md) records what actually ran and the final verdict. This protocol describes reproduction; it is not itself a passing test result. Physical-device/OEM-provider performance remains a separate gate.
