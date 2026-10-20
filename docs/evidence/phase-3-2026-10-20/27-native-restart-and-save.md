# Android restart and local document-provider boundary

20 October 2026, disposable source installation A, API 35. Real Android plugins; all three integration-driver executions exited 0.

| Fixture role | Actual result |
| --- | --- |
| `source_reopened` | PASS: force-stop/relaunch preserves committed rich text, all eight table counts, canonical record hashes and both media hashes |
| `save_cancel` | PASS: Back from Android CREATE_DOCUMENT returns cancellation, never a saved destination |
| `save` | PASS: Android Downloads provider accepts the encrypted file; native handler closes output and verifies exact destination byte length and SHA-256 before returning success |

The system picker was inspected using its accessibility hierarchy. Save was selected in the local Downloads directory. No cloud provider was used. The secure-window flag remained enabled; this evidence does not use screenshots of protected app content.

Fixture source: `integration_test/phase3_recovery_test.dart`. Driver: `test_driver/phase3_recovery_driver.dart`. APK updated only through explicit `adb install -r` on task-owned AVDs. No existing emulator installation was cleared, uninstalled or overwritten.
