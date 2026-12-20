# Known-failures suite (Phase 1 baseline)

These tests encode required product behaviour for the documented P0 defects.
They are expected to FAIL on the Phase 1 baseline and are deliberately kept
outside `test/` so `flutter test` remains a meaningful passing gate.

Run explicitly:

```powershell
flutter test test_known_failures --no-pub --concurrency=1
```

| Test | Finding | Status on baseline |
|---|---|---|
| `F02 known failure: restore must insert a note whose ID is absent` | F02 - restore reports success without inserting | Executable, FAILS as expected |
| `F04 known failure: delete then Undo(copyWith id null) must recreate the note` | F04 - Undo retains deleted ID | Executable, FAILS as expected |
| F01 locked-content bypass via File Manager | F01 | NOT REPRODUCIBLE at 6063142: remediated by Phase A; covered by passing tests `test/note_repository_privacy_test.dart`, `test/privacy_routes_test.dart` |
| F03 export excludes attachments/productivity data | F03 | NOT VERIFIED here: export path calls SharePlus/file picker; source-confirmed only (`lib/core/services/backup_service.dart:20-29`). Covered by `Phase1Fixture.writeNotesArchive` fixtures in Phase 2/3 |
| F05 attachment loss from temporary picker paths | F05 | NOT VERIFIED: source-confirmed risk; no runtime reproduction without device picker/cache cleanup |
| F09 weak PIN/session enforcement | F09 | NOT REPRODUCIBLE at 6063142: remediated by Phase A; covered by `test/lock_service_test.dart` |

## Phase 3 baseline reproduction

On `phase-3/recovery`, before recovery changes, all four defects fail behaviorally: F02 missing-ID restore, F04 Undo, F03 missing media/entity manifest, and F05 a committed attachment referencing a removed temporary source. See `phase3_recovery_baseline_test.dart` and [dated evidence](../docs/evidence/phase-3-2026-10-20/08-recovery-baseline-red.md). Original F02/F04 reproductions are retained. Passing replacement cases will use explicit restore APIs rather than weakening normal-update semantics.

## Phase 3 checkpoint 3.2

F04 and F05 now have permanent passing coverage in `test/owned_media_undo_test.dart` and `test/media_migration_test.dart`. Home uses an explicit identity-preserving restore instead of the historical upsert workaround. Original reproduction sources and red evidence remain unchanged. F02's old upsert expectation is historical: ordinary updates deliberately reject absent IDs; the new import boundary must prove safe insertion separately. F03 complete recovery is still open at this checkpoint.
