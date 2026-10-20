# Actual process-death recovery — PASS after fixes

20 October 2026, task-only Android 15/API 35 target B. The earlier failed media-retention attempt and explicit fixture repair remain recorded in evidence 34–35.

A **fresh** `crash` run reached the flushed checkpoint, then the host force-stopped the application. The process was absent and the operational journal read `notes_written`. The task AVD was stopped for rebuilding, preserving its userdata. The normal `lib/main.dart` debug APK containing both Android journal and media-alias fixes was installed using `adb install -r`.

Before launching normal startup, all eight before-state record hashes were derived independently from the interrupted operation's pre-import SQLite copies. The host verified each copy's exact size/SHA-256 against durable journal metadata, ran SQLite integrity checks, checked before-state counts and compared the original four file hashes. It wrote only hash metadata into the QA before-state proof; no live database row changed. This completes the older crash fixture's before-state evidence. The permanent `crash` role now records these hashes itself before starting an import.

Normal production `RecoveryBootstrap` completed compensation before normal workspace use. A read-only journal check returned **zero operation rows**. The normal startup's media cleanup retained referenced bytes.

The current integration APK then ran `recovered`:

- All eight table counts exactly matched the before-state.
- Canonical record SHA-256 for every table matched the verified pre-import copies, including relationship and subtask fields.
- All four media files had their original SHA-256 values.
- All four portable fixture preferences matched.
- The operational journal contained no pending intent.

Actual Android output: `00:03 +2: All tests passed!` (one scenario plus integration-binding teardown). **Integration driver exit 0.** Result: `processDeathRecovery: PASS`.

| Entity | Before crash | After normal startup |
| --- | ---: | ---: |
| Notes | 5 | 5 |
| Attachments | 4 | 4 |
| Tasks | 2 | 2 |
| Subtasks | 4 | 4 |
| Schedules | 2 | 2 |
| Reminders | 6 | 6 |
| Labels | 1 | 1 |
| Links | 2 | 2 |

This is application process death followed by startup compensation, with an additional task-AVD shutdown/restart. It is not proof of Android notification reboot delivery or physical-device behavior; those are separate gates.
