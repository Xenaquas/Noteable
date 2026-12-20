# Feature status

As of 20 December 2026 (`release/notehaven-rc-2026-12-20`). Statuses reflect inspected source and verified test evidence; they do not imply store-release approval.

| Area | Status | Notes |
|---|---|---|
| Notes landing and note CRUD | Implemented | SQLite-backed notes, category, pin, lock flag, archive/restore, list/grid and empty states. |
| Home dashboard & Upcoming Schedule | Implemented (host-verified) | Focus Today tasks, recent notes, and Upcoming Schedule (today/tomorrow local window, locked-note filtering). Unit/widget tests added (`test/home_upcoming_schedule_test.dart`, 2/2 PASS); needs native re-verification after 20 Dec edits. |
| Rich text and autosave | Implemented | Flutter Quill editor, revision-aware persistence and save feedback; native IME/lifecycle cases still need physical-device acceptance. |
| Attachments / File Manager | Partial | App-private owned media, search, category chips, sort, and list/grid views. Full physical-device picker/codec matrix remains unverified. |
| Tasks and subtasks | Implemented | Drift-backed task status, priority, ordering, due dates, reminders, subtasks, and optional linked note ID. |
| Schedule | Implemented (partial native QA) | Month/agenda/list views, event editor, calendar day-number `FittedBox` overflow fix (20 Dec). `phase4_reliability_test.dart` passed for `role=full` on API 35 emulator (8 Dec); other permission/reboot roles unrun. |
| Search | Implemented | Unified search across notes and tasks; excludes locked notes from unauthenticated results. |
| Vault / protected notes | Implemented with security limits | Authorization gates protected routes, previews, search, and Home Upcoming Schedule; SQLite rows and media remain **plaintext at rest**. |
| Capture protection (`FLAG_SECURE`) | Implemented (fail-closed scoped) | `MainActivity.kt` enables `FLAG_SECURE` on startup, pause, stop, and focus loss; `CaptureProtectionService` clears it post-frame only on verified safe public foreground screens. Tested on API 35 emulator (8 Dec, pre-20 Dec edits). |
| App lock / PIN | Partial | PIN verification uses Flutter Secure Storage; physical biometric hardware guarantees are unverified. |
| About & Privacy/Security screens | Implemented (minor copy bug) | Dedicated screens explain local-only storage and plaintext-at-rest boundary. Copy mismatch: displays `.nhbackup` instead of `.nblbackup`. |
| Theme and appearance | Implemented | Light/dark/system, dynamic color fallback, and reduced-motion support. |
| Workspace backup and restore | Implemented with boundaries | `.nblbackup` Argon2id + AES-256-GCM container and staged restore journal; Android auto-backup disabled. Dual-install SAF `phase3_recovery_test.dart` remains **BLOCKED**. |
| Audio recording | Deferred | UI defers audio recording; `RECORD_AUDIO` permission remains declared in `AndroidManifest.xml`. |
| Android branding (launcher label) | Fixed in source | `AndroidManifest.xml` sets `android:label="NoteHaven"`; pending fresh native check. |
| Android release identity / signing | Open (blocker) | `applicationId` remains `com.example.digital_memory`; release build type signs with `debug`. |
| iOS, web, desktop distribution | Unverified | Platform folders exist as Flutter scaffolding; no support commitment. |
