# NoteHaven

NoteHaven is a local-first Flutter app for writing rich-text notes, organizing tasks, and viewing scheduled commitments. It keeps app data in local SQLite databases and provides authorization-gated private notes, local attachments, search, appearance settings, and encrypted portable workspace backups.

> **Project status (20 December 2026):** Development preview / release-candidate review branch (`NO-GO` for production release). Static analysis and the host test suite pass (`554 passed, 0 failed, 1 skipped`), but permanent Android application ID, release signing, dual-install SAF backup/restore, remaining notification role variants, and physical Android acceptance remain open. See [Current status](docs/CURRENT_STATUS.md).

## Features

- Notes landing and Home dashboard with pinned/recent notes, Focus Today tasks, Upcoming Schedule (today/tomorrow with locked-note exclusion), categories, grid/list views, and create/edit flows.
- Rich-text editor (Flutter Quill) with draft revisions, debounced autosave, formatting, attachments, and contextual sheets.
- Tasks with priorities, due dates, subtasks, optional linked notes, and reminders.
- Schedule workspace with month/agenda/list views, event editor, and reminder synchronization.
- Search across notes and tasks with locked-note filtering and stale-query protection.
- Private Notes vault and app-lock authorization flows (PIN verifier stored in Flutter Secure Storage).
- Appearance preferences, including light/dark/system theme, dynamic color fallback, and reduced-motion support.
- Dedicated About and Privacy & Security screens stating local storage and backup boundaries honestly.
- Password-protected workspace backups (`.nblbackup`) using Argon2id + AES-256-GCM.

Some controls and platform behaviors remain partial or unverified. Audio recording is deferred; see the [feature matrix](docs/FEATURE_STATUS.md).

## Technology

- Flutter `3.47.5` / Dart `3.13.4`; Material 3 and Flutter Quill.
- Riverpod for dependency injection and state; repositories separate presentation from persistence.
- Sqflite (`second_brain.db`, v2) for notes and attachments; Drift (`second_brain_drift.db`, v3) for tasks, subtasks, schedules, reminders, and task labels.
- SharedPreferences for non-secret preferences and Flutter Secure Storage for the PIN verifier.
- Android-first verification. Other platform folders exist as Flutter scaffolding and are not declared supported release targets.

## Quick start

```powershell
flutter doctor -v
flutter pub get
flutter devices
flutter run -d <device-id>
```

See [Build and run](docs/BUILD_AND_RUN.md) for SDK setup and validation commands. Keep local SDK paths, signing keystores, backups, and environment overrides out of Git.

## Privacy and security

- **Access control is not encryption at rest:** Locked notes and app lock restrict application paths, and Android enforces **fail-closed scoped `FLAG_SECURE`** (ON at startup, pause, stop, focus loss, PIN/vault/sensitive routes, and recents; cleared post-frame only on verified safe public foreground screens via `CaptureProtectionService`). Live SQLite databases and app-private media remain **plaintext at rest**.
- **Portable backup encryption:** Exported `.nblbackup` archives use Argon2id key derivation and AES-256-GCM authenticated encryption. Android auto-backup and device transfer are disabled (`android:allowBackup="false"`, `credential_backup_rules.xml`, `credential_data_extraction_rules.xml`).
- **Known UI copy mismatch:** `about_screen.dart:244` and `privacy_security_screen.dart:113` display `.nhbackup`, while backup services and `MainActivity.kt` use `.nblbackup`.

See [Database schema](docs/DATABASE_SCHEMA.md) and [Current status](docs/CURRENT_STATUS.md) for full boundaries and open gates.

## Documentation

- [Agent onboarding rules](AGENTS.md)
- [Current status](docs/CURRENT_STATUS.md)
- [Feature status](docs/FEATURE_STATUS.md)
- [App workflow](docs/APP_WORKFLOW.md)
- [Application architecture](docs/APPLICATION_ARCHITECTURE.md)
- [Database schema](docs/DATABASE_SCHEMA.md)
- [Project context](docs/PROJECT_CONTEXT.md)
- [Build and run](docs/BUILD_AND_RUN.md)
- [03B-R native closure gate report](docs/rebrand/antigravity/template03/03b_native_closure/GATE_REPORT.md)

## Repository identity

- Product name in Flutter and Android launcher label (`android:label`): **NoteHaven**.
- GitHub repository: **Xenaquas/Noteable** (public).
- Flutter package: `digital_memory`.
- Android `applicationId`: `com.example.digital_memory` (**release blocker**).
