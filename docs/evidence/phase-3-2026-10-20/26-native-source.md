# Native Android source installation

20 October 2026. Disposable AVD `Noteable_Recovery_A_API35_20261020`, Android 15/API 35, x86-64. Existing data-bearing emulator was not modified.

Command: integration APK explicitly installed using `adb install -r`; `flutter drive --use-existing-app` with `test_driver/phase3_recovery_driver.dart`. Fixture: `integration_test/phase3_recovery_test.dart`, role `source`.

**PASS:** driver exit 0; Android log reports `All tests passed`. Real Sqflite, background Drift, app-owned files and Android secure storage; no replacement database or secure-storage plugins.

| Entity | Records |
| --- | ---: |
| Notes | 2 |
| Attachments | 2 |
| Tasks | 1 |
| Subtasks | 2 |
| Schedules | 1 |
| Reminders | 3 |
| Labels | 1 |
| Label links | 1 |
| Portable preferences | 4 |

The fixture edits the real rich-text editor, verifies autosaved content, deletes and restores the original note identity, imports files into owned storage, deletes their temporary sources, authorizes protected export and creates an encrypted complete snapshot.

Attachment SHA-256 values: `43da262c945a88ec7c735fe53b1130acbee8d54127ad65d34d1d713d5cede7d7`, `01aef6ca527f58b1a0b9fcaa1f5021c0edd4dfe5505dd8da3ddd7037f2ee47d6`.

Runtime-generated PINs and backup passphrase are excluded from this record. Debug emulator skipped-frame logs are not a physical-device performance measurement. Cross-install restoration and actual interrupted-import recovery require separate results.
