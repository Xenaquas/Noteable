# Startup media retention failure and canonical-alias regression

20 October 2026, task-only API 35 target B. The first actual process-death/startup comparison **FAILED**, integration driver exit 1: referenced media was missing after normal startup, despite matching database counts and a cleared recovery intent. It is not a passing recovery result.

Tracing the startup path identified `OwnedMediaStore.collectUnused`: saved references were canonicalized, but candidate paths from directory enumeration were only lexically normalized. A read-only VM expression using the actual Dart runtime confirmed:

```text
enumerated root: /data/user/0/com.example.digital_memory/app_flutter/media
Dart canonical root: /data/data/com.example.digital_memory/app_flutter/media
path style: posix
```

These Android paths alias the same directory. Comparing canonical references against noncanonical candidates incorrectly classified referenced files as garbage. SQL records and the original encrypted source backup were retained; the damage was confined to synthetic media on the disposable target. No existing data-bearing emulator or physical installation ran this cleanup during this execution.

The new host regression creates a real directory alias (NTFS junction on Windows, symbolic link on POSIX), imports media and verifies referenced bytes survive while an actual orphan is removed. Initial test setup used a `.ps1` file rejected by local execution policy; the helper was changed to a normal inline PowerShell filesystem command with separately supplied environment paths. No execution policy was changed. The actual old-code regression then failed `Expected true, Actual false` when the referenced file was deleted.

Fix: canonicalize each eligible candidate before comparing it with canonical references. Generated-name/owned-root checks remain in effect. No privacy authorization or database schema changes were introduced.

```text
flutter test --no-pub --concurrency=1 test/owned_media_alias_test.dart test/owned_media_undo_test.dart
00:10 +10: All tests passed!
```

**10/10 PASS, exit 0.** A QA-only `repair_fixture_media` role is used to reconstruct only missing synthetic attachment bytes from the original authenticated archive, checking the before-state hashes and retaining all SQL records. That fixture repair is explicitly separate from recovery acceptance. The crash/startup test must be repeated with the fixed production cleanup before any PASS verdict.

The normal startup also opened the existing notification permission dialog; an emulator System UI ANR obscured it. After Wait, the actual dialog was inspected and denied. The subsequent startup comparison still failed for the separate media defect above. Later task-only QA notification/exact permission states were configured explicitly and read back to keep permission dialogs from obscuring recovery verification. Permission-denied lifecycle acceptance belongs to Phase 4.
