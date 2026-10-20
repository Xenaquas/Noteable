# Android journal PRAGMA regression

20 October 2026. Corrected transport retry reached native journal setup, then **FAILED**, integration driver exit 1. No completed import was reported.

Actual Android error:

```text
DatabaseException: Queries can be performed using SQLiteDatabase query or rawQuery methods only.
sql 'PRAGMA journal_mode=DELETE' args [] during open, closing...
Expected: RestoreStatus.completed
Actual: RestoreStatus.failed
```

Root cause: `RestoreJournal.open` used `execute` for a row-returning PRAGMA. The host FFI adapter accepted that call; Android's native SQLite wrapper rejected it. The error occurred before activation of imported records.

Fix: use `rawQuery('PRAGMA journal_mode=DELETE')`, retain the FULL synchronous setter, then read/verify both values. Unsupported durability fails explicitly. The source change is confined to `lib/core/services/restore_journal.dart`.

Host follow-up command:

```text
flutter test --no-pub --concurrency=1 test/restore_journal_test.dart test/workspace_restore_test.dart
00:52 +19: All tests passed!
```

**19/19 PASS, exit 0.** The new real-SQLite regression opens/reopens the journal and checks DELETE/FULL. The 18 existing restore cases cover complete restore, collisions, cancellations, seven fault checkpoints, rollback/recovery, credentials and preference compensation. Native re-execution remains necessary; this host pass does not erase the native failure.

The QA runner also now prints failed-driver logs safely on Windows consoles that cannot encode Flutter's diagnostic border characters. No application PIN or passphrase is printed.
