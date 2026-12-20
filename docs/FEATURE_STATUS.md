# Feature status

Statuses describe inspected source behavior. They do not imply that every native or release path passed on this machine.

| Area | Status | Notes |
|---|---|---|
| Notes landing and note CRUD | Implemented | SQLite-backed notes, category, pin, lock flag, archive/restore, list/grid and empty states. |
| Rich text and autosave | Implemented | Flutter Quill editor, revision-aware persistence and save feedback; native IME/lifecycle cases still need device verification. |
| Attachments | Partial | App-private owned media and viewer/import paths exist. Platform picker, codecs and every file type were not exercised here. |
| Tasks and subtasks | Implemented | Drift-backed task status, priority, ordering, due dates, reminders, subtasks, and optional linked note ID. |
| Schedule | Implemented | Event creation/editing and calendar/timeline views are present. Native notification delivery is unverified here. |
| Search | Implemented | Search view model covers notes and tasks and excludes locked notes from ordinary results. |
| Vault / protected notes | Implemented with security limits | Authorization gates protected routes and content access; SQLite rows and media remain plaintext at rest. |
| App lock / PIN | Partial | PIN verification uses Flutter Secure Storage; physical biometric behavior and hardware-backed guarantees are not established. |
| Theme and appearance | Implemented | System/light/dark choices and appearance preferences are present. Platform-specific dynamic color behavior is not verified in this run. |
| Workspace backup and restore | Implemented with boundaries | Encrypted backup container and staged restore services cover workspace data. Android SAF interaction and full cross-version restore remain device/release checks. |
| Audio recording | Deferred | UI describes the action as unavailable/deferred; no recording flow is claimed. Dependencies may still affect merged permissions. |
| Localization | Partial | Framework/editor localization exists; full application translation is not established. |
| Android release identity/signing | Deferred | Example application ID and debug-oriented signing configuration block a store release. |
| iOS, web, desktop distribution | Unverified | Platform folders exist; no support commitment is made by this repository status. |
