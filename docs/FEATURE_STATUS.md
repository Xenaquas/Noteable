# Feature status

As of 27 December 2026 (PR #10 `integration/nh-phase06r-consolidated-2026-12-25` @ `023d83a`, app `d24e414`). Statuses reflect inspected source and verified test evidence; they do not imply store-release approval. See [PRODUCT_SPECIFICATION.md](PRODUCT_SPECIFICATION.md) and [V1_EXECUTION_PLAN.md](V1_EXECUTION_PLAN.md) for locked V1 decisions.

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
| About & Privacy/Security screens | Implemented | Dedicated screens explain local-only storage and plaintext-at-rest boundary; UI copy accurately says `.nblbackup`. |
| Theme and appearance | Implemented (upgrade planned `S2`) | Light/dark/system, dynamic color fallback, and reduced-motion support. V1 switches default to Warm Linen + offline `Newsreader`/`Inter`/`JetBrains Mono` (dropping `google_fonts`). |
| Workspace backup and restore | Implemented & API 35 exercised | `.nblbackup` Argon2id + AES-256-GCM container and staged restore journal; Android auto-backup disabled. Dual-install SAF (`save`/`save_cancel`, `target` 10/10, `crash` + startup journal clear) exercised on API 35; `recovered` matched 7/8 `recordSha256` (`reminders` delta from `reconcile()` canceling 2 completed-task reminders; oracle fix queued in `S4`). |
| Audio recording | Deferred (removal queued `S1`) | UI defers audio recording; `flutter_sound`, `record` (force-merging `RECORD_AUDIO`), `just_audio`, and `RECORD_AUDIO` queued for removal in `S1`, keeping MIT `audioplayers` playback-only. |
| Android branding (launcher label) | Fixed in source | `AndroidManifest.xml` sets `android:label="NoteHaven"`; Sanctuary Folio adaptive/monochrome icon & dark splash queued in `S4`. |
| Android release identity / signing | Partial (keystore owner-gated) | `applicationId` is `com.xenaquas.notehaven` (`package:notehaven`); `build.gradle.kts` fails closed without `android/key.properties` / release keystore. |
| iOS, web, desktop distribution | Unverified | Platform folders exist as Flutter scaffolding; no support commitment. |
