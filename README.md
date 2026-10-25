# NoteHaven

NoteHaven is a local-first Flutter app for writing rich-text notes, organizing tasks, and viewing scheduled commitments. It keeps app data in local SQLite databases and provides a protected-note flow, local attachments, search, theme settings, and encrypted workspace backup.

> **Project status:** This is a development preview. The current source has passing static analysis, but release signing, app identity, device acceptance, and other release gates remain open. See [Current status](docs/CURRENT_STATUS.md).

## Features

- Notes landing with pinned and recent notes, categories, grid/list views, and create/edit flows.
- Rich-text editor with draft revisions, autosave, formatting, attachments, and note options.
- Tasks with priorities, due dates, subtasks, optional linked notes, and reminders.
- Schedule views for events and task/note commitments.
- Search across notes and tasks with locked-note filtering.
- A vault route and note-level/app-lock authorization flows.
- Appearance preferences, including light/dark/system theme and text settings.
- Password-protected workspace backups with authenticated encryption.

Some controls and platform behaviors remain partial or unverified. Audio recording is deferred; see the [feature matrix](docs/FEATURE_STATUS.md).

## Screenshots

Curated screenshots are not included yet. The existing captures in local audit folders are historical or have an unverified relationship to the current source, and the available emulator could not start because the system drive is low on free space. The host-rendered editor captures are visibly obscured and unsuitable for a portfolio README. No user content or insecure capture was used. See the [screenshot capture status](docs/assets/screenshots/README.md) and [current status](docs/CURRENT_STATUS.md) for the limitation.

## Technology

- Flutter / Dart; Material 3 and Flutter Quill.
- Riverpod for dependency injection and state; repositories separate presentation from persistence.
- Sqflite for notes and attachments; Drift for tasks, subtasks, schedules, reminders, and task labels.
- SharedPreferences for non-secret preferences and Flutter Secure Storage for the PIN verifier.
- Android-first verification. Other platform folders are present, but their support has not been established by this publication run.

## Quick start

Install Flutter and the Android SDK, then from the repository root:

```powershell
flutter doctor -v
flutter pub get
flutter devices
flutter run -d <device-id>
```

See [Build and run](docs/BUILD_AND_RUN.md) for SDK setup, validation commands, and platform limits. Keep local SDK paths, signing files, and environment overrides out of Git.

## Privacy and security

The app supports authorization-gated locked notes and an Android `FLAG_SECURE` window. Those controls restrict app routes and ordinary Android screen capture; they do **not** encrypt the SQLite databases or app-private media at rest. The PIN verifier is stored through Flutter Secure Storage. Portable workspace backups use Argon2id key derivation and AES-256-GCM encryption; backup encryption is separate from on-device database encryption. See [Database schema](docs/DATABASE_SCHEMA.md) and [Current status](docs/CURRENT_STATUS.md) for boundaries and known risks.

## Documentation

- [Current status](docs/CURRENT_STATUS.md)
- [Feature status](docs/FEATURE_STATUS.md)
- [App workflow](docs/APP_WORKFLOW.md)
- [Application architecture](docs/APPLICATION_ARCHITECTURE.md)
- [Database schema](docs/DATABASE_SCHEMA.md)
- [Project context](docs/PROJECT_CONTEXT.md)
- [Build and run](docs/BUILD_AND_RUN.md)

## Repository identity

The source package is still named `digital_memory` and the Android application ID remains `com.example.digital_memory`. The product-facing name in Flutter is NoteHaven; launcher branding and a production application ID are release follow-ups. The GitHub repository remains **Noteable**.
