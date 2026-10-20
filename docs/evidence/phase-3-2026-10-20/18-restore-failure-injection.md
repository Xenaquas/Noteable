# Restore Failure Injection

20 October 2026. 18 restore tests passed; validation run had one fixture error; corrected and covered by full suite.

Command: `flutter test test/workspace_restore_test.dart test/workspace_validation_test.dart --no-pub --concurrency=1 --reporter expanded`

Sanitized command progress; repetitive plugin diagnostic banners omitted. Original private fixture payloads/credentials are not evidence artifacts.

```text
00:00 +0: loading <workspace>/test/workspace_restore_test.dart
00:00 +0: <workspace>/test/workspace_restore_test.dart: (setUpAll)
00:02 +0: <workspace>/test/workspace_restore_test.dart: startup retries an interrupted rollback before normal readers can resume
00:03 +1: <workspace>/test/workspace_restore_test.dart: canceling after the first database commit rolls back and never reports success
00:03 +2: <workspace>/test/workspace_restore_test.dart: F02: complete snapshot inserts into empty target and maps every relationship
00:04 +3: <workspace>/test/workspace_restore_test.dart: merge never overwrites colliding IDs and clean mode never clears an existing workspace
00:05 +4: <workspace>/test/workspace_restore_test.dart: wrong password and cancellation leave both databases unchanged
00:06 +5: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before staging
00:06 +6: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: during media staging
00:07 +7: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: after validation
00:07 +8: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: during note writes
00:08 +9: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: between databases
00:09 +10: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before media publication
00:10 +11: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before verification
00:12 +12: <workspace>/test/workspace_restore_test.dart: legacy list and single-object ZIPs import safely as notes-only snapshots
00:13 +13: <workspace>/test/workspace_restore_test.dart: fresh-device private restore requires target PIN and an authenticated session
00:35 +14: <workspace>/test/workspace_restore_test.dart: private restore rolls back when its session is revoked between databases
00:52 +15: <workspace>/test/workspace_restore_test.dart: clean restore rolls portable preferences back after their writes fail verification
00:53 +16: <workspace>/test/workspace_restore_test.dart: durable completion remains completed when its acknowledgement path fails
00:54 +17: <workspace>/test/workspace_restore_test.dart: merge allocation avoids IDs referenced by pre-existing dangling links
00:56 +18: <workspace>/test/workspace_restore_test.dart: (tearDownAll)
00:56 +18: loading <workspace>/test/workspace_validation_test.dart
00:58 +18: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects unsupported schema even with a valid data checksum
00:58 +19: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects wrong count even with a valid data checksum
00:58 +20: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects fractional count even with a valid data checksum
00:58 +20 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects fractional count even with a valid data checksum [E]
00:58 +20 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects negative ID even with a valid data checksum
00:58 +21 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects duplicate ID even with a valid data checksum
00:58 +22 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects invalid lock flag even with a valid data checksum
00:58 +23 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects malformed rich text even with a valid data checksum
00:58 +24 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects invalid timestamp even with a valid data checksum
00:58 +25 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects credential preference even with a valid data checksum
00:58 +26 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects wrong preference type even with a valid data checksum
00:58 +27 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects out of range font scale even with a valid data checksum
00:58 +28 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects unsafe media path even with a valid data checksum
00:58 +29 -1: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects dangling relationship even with a valid data checksum
00:58 +30 -1: <workspace>/test/workspace_validation_test.dart: media SHA-256 mismatch is rejected
00:58 +31 -1: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name ../notes.json
00:58 +32 -1: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name /notes.json
00:58 +33 -1: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name folder/notes.json
00:58 +34 -1: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name folder\notes.json
00:58 +35 -1: <workspace>/test/workspace_validation_test.dart: legacy archive rejects multiple members and damaged CRC
00:58 +36 -1: Some tests failed.
```
