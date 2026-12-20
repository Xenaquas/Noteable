# App workflow

The diagrams and flows below describe the current source structure. Android screenshots are intentionally omitted until current, synthetic captures can be made without weakening the secure-window setting.

## Notes and editor

The Notes landing displays pinned and recent notes, with search, layout, category/filter, drawer navigation, and a create-note action. The editor loads or creates a note, tracks title/body/metadata changes, writes revisions through the note view model/repository, and exposes save status and contextual sheets.

```mermaid
sequenceDiagram
  actor User
  participant Landing as Notes landing
  participant Editor as Note editor / Quill
  participant VM as Note editor view model
  participant Repo as Note repository
  participant DB as Sqflite notes DB
  User->>Landing: Create or open note
  Landing->>Editor: Push editor route
  Editor->>VM: Load note or initialize draft
  User->>Editor: Edit title, body, or metadata
  Editor->>VM: Notify changed revision
  VM->>Repo: Debounced save / flush on navigation
  Repo->>DB: Insert or update note + attachment rows
  DB-->>Editor: Save completion
  Editor-->>User: Saved state
```

## Authentication and protected-note access

App-level lock state is handled by `PrivacyHost`; protected note operations are separately authorized by `NoteAuthorization` and repository/service gates. The user-facing lock is access control, not database encryption.

```mermaid
flowchart TD
  A[Open locked note or protected route] --> B{App lock active?}
  B -- Yes --> C[PrivacyHost presents unlock gate]
  C --> D{PIN or device authentication accepted?}
  D -- No --> E[Keep protected content hidden]
  D -- Yes --> F[Resume authorized session]
  B -- No --> F
  F --> G{Requested note operation authorized?}
  G -- No --> C
  G -- Yes --> H[Read protected content or attachment]
  H --> I[Android window retains FLAG_SECURE]
```

## Search and navigation

The home surface switches between overview, Notes, Tasks, and Schedule. Drawer routes include Vault and Settings. Search uses a dedicated view model and search screen for note/task results; ordinary results omit locked notes.

```mermaid
flowchart LR
  H[Home / Notes] -->|search action| S[Search screen]
  S --> VM[Search view model]
  VM --> N[Note repository]
  VM --> T[Task repository]
  N --> R[Visible note results]
  T --> R
  R -->|select| P[Destination preview/editor]
  P -->|locked note| A[Authorization gate]
  H -->|tabs| W[Tasks or Schedule]
  H -->|drawer| V[Vault or Settings]
```

## Tasks, schedule, vault, and settings

- **Tasks:** Home Tasks tab shows task filters and completion controls. The task editor saves task fields and optional subtasks through repositories backed by Drift.
- **Schedule:** Home Schedule tab shows calendar/timeline periods, event creation, and task/note items where supported. Reminder delivery depends on Android notification setup and was not verified in this publication session.
- **Vault:** The drawer opens the private-note destination. Unlock state is maintained for a bounded authorization session; note access checks still apply.
- **Settings:** The drawer opens appearance, lock, notification, storage/backup, and about controls. Some platform and distribution options remain partial or deferred; consult the [feature matrix](FEATURE_STATUS.md).
