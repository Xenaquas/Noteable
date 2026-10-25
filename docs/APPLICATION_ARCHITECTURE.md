# Application architecture

NoteHaven is a Flutter application organized by presentation, data, and service concerns. Riverpod providers in `lib/presentation/view_models/di.dart` supply repositories and services to screens and view models. Repositories encapsulate Sqflite and Drift access; platform plugins provide storage, authentication, media, notifications, and sharing.

```mermaid
flowchart TB
  UI[Flutter screens and widgets] --> VM[Riverpod view models / providers]
  VM --> Repo[Data repositories]
  VM --> Svc[Core services]
  Repo --> Notes[(Sqflite notes and attachments)]
  Repo --> Prod[(Drift productivity database)]
  Svc --> Media[Owned app-private media]
  Svc --> Secure[Flutter Secure Storage]
  Svc --> Prefs[SharedPreferences]
  Svc --> Plugins[Android and Flutter plugins]
  Plugins --> Notifications[Local notifications]
  Plugins --> Platform[File picker, share, auth, media]
  Svc --> Backup[Encrypted backup and restore]
  Backup --> Notes
  Backup --> Prod
  Backup --> Media
  Backup --> Prefs
```

## Main layers

- **Presentation:** `lib/presentation/views` and `lib/presentation/widgets` implement Notes, editor, search, tasks, schedule, vault, settings, and reusable UI.
- **State and dependency wiring:** `lib/presentation/view_models` contains feature view models and Riverpod providers. Some older notifier patterns remain alongside newer providers.
- **Repositories:** `lib/data/repositories` coordinate entity reads/writes and related service behavior for notes, files, tasks, schedules, and reminders.
- **Persistence:** `lib/data/local/databases` contains the Sqflite notes database and generated Drift productivity database.
- **Core services:** `lib/core/services` includes authorization, PIN storage, owned media, notifications, workspace snapshot, backup encryption, restore journal, and restore orchestration.
- **Platform boundary:** Flutter plugins and Android `MainActivity` implement native authentication/media/notification behavior and a method channel for durable encrypted-backup file output.

The UI is Android-first. Other platform directories are Flutter scaffolding and are not asserted as supported production targets.
