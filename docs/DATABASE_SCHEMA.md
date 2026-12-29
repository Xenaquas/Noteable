# Database schema

The app uses two local SQLite files in the application documents directory. Generated Drift code is checked in beside its table declarations. The schema description below follows `lib/data/local/databases/app_database.dart` and `app_drift_database.dart`.

## Notes database — `notehaven.db` (legacy `second_brain.db`, Sqflite v2)

| Table | Main columns | Relationship |
|---|---|---|
| `notes` | `id`, `title`, `category`, `content_json`, `content_plain`, `is_locked`, `is_pinned`, `is_deleted`, `created_at`, `updated_at` | Parent of attachments. Index on `updated_at`. |
| `attachments` | `id`, `note_id`, `type`, `path`, `name`, `mime`, `sort_index`, `created_at` | `note_id` references `notes(id)` with declared `ON DELETE CASCADE`; index on `(note_id, sort_index)`. |

The upgrade from v1 adds `notes.is_deleted`; the current version is 2. `PRAGMA foreign_keys = ON` is set on connection configuration.

## Productivity database — `notehaven_drift.db` (legacy `second_brain_drift.db`, Drift schema v3)

| Table | Purpose and relationships |
|---|---|
| `tasks` | Title, description, completion, priority, ordering, due/reminder dates, recurrence, notification ID, timestamps, optional `note_id`. |
| `task_subtasks` | Ordered completion items; declared cascading foreign key to `tasks`. |
| `schedules` | Event title, description, start/end, all-day, recurrence, reminder, notification ID, optional `note_id`, location, timestamps. |
| `reminders` | Polymorphic owner (`owner_type`, `owner_id`), fire time, status, notification ID, timestamps. No single SQL foreign key can represent the polymorphic owner. |
| `task_labels` | Unique label name, optional color, timestamps. |
| `task_label_links` | Composite `(task_id, label_id)` key and declared cascading references to task and label. |

Indexes cover task due date/priority, schedule start/end, reminder owner/fire time, and subtask ordering. Task and schedule `note_id` values refer to note IDs in the separate Sqflite file; SQLite cannot enforce those cross-file relationships here.

## Migration and backup boundaries

Sqflite schema version is 2. Drift schema version is 3. Drift migration code guards both `tasks.sort_index` and `schedules.note_id` under `from < 3` using `PRAGMA table_info(...)` (verified across 10 synthetic v1/v2/v3 fixtures in `test/phase4_migration_test.dart`). Restore recovery uses `notehaven_restore_journal.db` (legacy `noteable_restore_journal.db`).

Workspace backup services gather notes, productivity rows, preferences, and owned media into a versioned payload, then encrypt the portable container with Argon2id and AES-256-GCM. Restore validates the container and stages/reconciles related data through the restore journal. This boundary protects a backup file, not the live SQLite databases or files on the device.

```mermaid
erDiagram
  NOTES ||--o{ ATTACHMENTS : contains
  TASKS ||--o{ TASK_SUBTASKS : contains
  TASKS ||--o{ TASK_LABEL_LINKS : tagged_by
  TASK_LABELS ||--o{ TASK_LABEL_LINKS : labels
  TASKS ||--o{ REMINDERS : may_own
  SCHEDULES ||--o{ REMINDERS : may_own
  NOTES ||--o{ REMINDERS : may_own
  NOTES ||..o{ TASKS : optional_note_id
  NOTES ||..o{ SCHEDULES : optional_note_id
```

The dotted note links are application-level IDs across separate databases, not SQL-enforced relations. `REMINDERS` ownership is polymorphic and represented by `owner_type`/`owner_id`.

```mermaid
flowchart LR
  A[Create encrypted workspace backup] --> B[Choose destination]
  B --> C[Read and validate encrypted container]
  C --> D[Enter separate backup passphrase]
  D --> E[Authenticate and decrypt in memory]
  E --> F[Validate rows, IDs, and media]
  F --> G[Stage restore journal]
  G --> H[Apply notes, productivity rows, preferences, and media]
  H --> I[Finalize journal and refresh app state]
  C -->|Invalid, unsupported, or wrong passphrase| X[Reject without applying]
  F -->|Interruption| Y[Recovery journal supports reconciliation]
```
