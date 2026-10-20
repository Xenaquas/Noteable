# Checkpoint 4.4 verified scope

Five official-validator/populated SQLite tests PASS (1s scenario execution), repeated after a combined task/migration PASS. All rows/defaults/FK declarations/integrity survive supported synthetic branch cases and actual current-v3 reopen; duplicate-sort upgrade failure preserves schema, version and rows. No schema version, FK enforcement setting or generated model change was made.

Authentic historical v1/v2 fixtures cannot be recovered from Git. They remain NOT VERIFIED, not accepted based on synthetic fixtures. Existing absent named indexes and unenforced FKs are documented; explicit coordinated task deletion/save protects new task operations. A later index/enforcement migration needs its own data/provenance review. This checkpoint completes available evidence and safe verification, not the missing historical release gate. See the migration report for exact provenance and fixture derivation.
