# App workflow

The diagrams and flows below describe the current source structure as of 20 December 2026 (`release/notehaven-rc-2026-12-20`).

## Notes and editor

The Home/Notes surface displays pinned and recent notes, Focus Today tasks, Upcoming Schedule (today/tomorrow local calendar window excluding locked-note events unless authorized), search, layout toggle, category/filter, drawer navigation, and contextual create actions.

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

## Authentication, protected-note access, and capture protection

App-level lock state is handled by `PrivacyHost`; protected note operations are separately authorized by `NoteAuthorization` and repository/service gates. Android `MainActivity.kt` and `CaptureProtectionService` enforce **fail-closed scoped `FLAG_SECURE`**: protected on startup, pause, stop, focus loss, and any active auth/PIN/sensitive scope; cleared post-frame only after confirming a safe public foreground state. The user-facing lock is access control, not database encryption.

```mermaid
flowchart TD
  A[Open locked note or protected route] --> B{App lock active?}
  B -- Yes --> C[PrivacyHost presents unlock gate + FLAG_SECURE ON]
  C --> D{PIN or device authentication accepted?}
  D -- No --> E[Keep protected content hidden]
  D -- Yes --> F[Resume authorized session]
  B -- No --> F
  F --> G{Requested note operation authorized?}
  G -- No --> C
  G -- Yes --> H[Read protected content with FLAG_SECURE ON]
  H --> I[On pause/stop/focus loss: FLAG_SECURE forced ON]
```

## Search and navigation

The adaptive shell switches between Home, Notes, Tasks, and Schedule. Drawer routes include Vault, Attachments/File Manager, Settings, About, and Privacy & Security. Search uses a dedicated view model and omits locked notes from ordinary results.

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
  H -->|drawer| V[Vault, Attachments, Settings, About]
```
