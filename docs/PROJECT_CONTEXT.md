# Project context

## Product vision

NoteHaven is a personal workspace for capturing thoughts, writing and revisiting notes, tracking follow-up tasks, and keeping dated commitments visible. The intended experience is calm, private by default, and useful without a cloud account.

## Use cases

1. Capture an idea as a note, edit it with rich text, and find it later by search, category, or pin.
2. Keep a note behind an authorization flow when it should not be casually visible in the app.
3. Turn follow-up work into tasks and subtasks, optionally linked to a note.
4. Review Focus Today tasks, upcoming today/tomorrow events, and scheduled commitments in one time-oriented workspace.
5. Export a portable, passphrase-protected workspace backup (`.nblbackup`) and restore it locally.

## Product and repository identity

- Product name in Flutter and Android launcher label: **NoteHaven**.
- Existing GitHub repository: **Xenaquas/Noteable** (public).
- Flutter package: `notehaven`.
- Android `applicationId`: `com.xenaquas.notehaven` (separate install from legacy `com.example.digital_memory`).
- Persistent filenames: fresh installs use `notehaven.db`, `notehaven_drift.db`, and `notehaven_restore_journal.db`; legacy `second_brain.db` / `second_brain_drift.db` / `noteable_restore_journal.db` remain readable in place for upgrade compatibility.

## Authoritative V1 specs (locked 2026-12-27 IST)

- [PRODUCT_SPECIFICATION.md](PRODUCT_SPECIFICATION.md)
- [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md)
- [ASSET_MANIFEST.md](ASSET_MANIFEST.md)
- [V1_EXECUTION_PLAN.md](V1_EXECUTION_PLAN.md)

## Design decisions and boundaries

- Local SQLite is the primary persistence boundary; the app does not require a remote account for core workflows.
- Notes/attachments and productivity entities live in separate SQLite databases. Optional note references cross that database boundary and are not database-enforced foreign keys.
- Note locks and app lock are authorization gates. They do not encrypt database rows or media at rest.
- Android uses **fail-closed scoped `FLAG_SECURE`** (`MainActivity.kt` + `CaptureProtectionService`): enabled on startup, pause, stop, focus loss, PIN/vault/sensitive routes, and recents; cleared post-frame only on verified safe public foreground screens.
- Backup encryption (`.nblbackup`, Argon2id + AES-256-GCM) protects exported backup files; it is not equivalent to encrypted on-device storage.
- The current branch is a development preview / release-candidate review PR. Release identity, signing, native acceptance, and remaining open blockers must be resolved separately before production release.
