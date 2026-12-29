# NoteHaven — V1 Product Specification

**Status:** Locked via Product & Engineering Grill Session (2026-12-27 IST)  
**Baseline Codebase:** PR #10 (`integration/nh-phase06r-consolidated-2026-12-25` @ `023d83aa31ec5dd48d46dbe6e0929563103fc806`, app `d24e414884c26b79c1b4602c1da630549a79862f`)  
**Production Release Status:** **NO-GO** until authorized execution slices, physical-device/OEM QA, release signing, and owner approvals complete.  
**Production Code Rule:** This specification authorizes **no** `lib/`, `android/`, or `pubspec.yaml` edits by itself. Execute only explicitly authorized slices in [V1_EXECUTION_PLAN.md](V1_EXECUTION_PLAN.md).

---

## 1. Product Positioning & Target User

**Positioning:** *Calm, local-first capture and daily desk for Android.*

**Primary User:** Privacy-conscious Android users who want an account-free, ad-free, offline-capable place to capture ideas instantly, organize simple follow-up tasks and events, protect sensitive notes from casual eyes, and control encrypted portable backups without cloud lock-in.

**Fastest Valuable User Journey (North Star):**
1. Cold-launch NoteHaven directly onto **Notes** (`initialTabIndex = 1`).
2. Tap the **1-tap contextual FAB** (`New note`) → start typing immediately in a calm, distraction-free editor.
3. Auto-save locally with clear **local** status feedback (zero cloud glyphs, zero network dependency).

---

## 2. Locked V1 Feature Scope

| Area | V1 Decision | Evidence / Current Code Baseline |
| --- | --- | --- |
| **Notes Library & Editor** | **Ship** (Notes-first landing, row-first 2-col chronological grid + list view, categories, pin, soft-delete Undo, Quill rich text, `624dp` max measure, focus-preserving IME formatting rail) | Built in `home_screen.dart` / `note_editor_screen.dart`; UI upgrades scoped in `S3` |
| **Home / Today** | **Ship** (peer tab 0: `Focus Today` due/overdue tasks, `Upcoming Schedule` with local-date/all-day handling, recent notes, `Add event` CTA) | Phase 05A integrated in PR #10 (`023d83a`) |
| **Tasks & Subtasks** | **Ship** (peer tab 2: status, priority, ordering, due/reminders, subtasks, labels, optional linked note ID, Undo toggle) | Drift-backed; Phase 04B 6/6 API 35 roles PASS |
| **Schedule & Reminders** | **Ship** (peer tab 3: month/agenda/list views, reminders, inexact-alarm honest delay notice, double-tap snooze guard, redacted OS notification text) | Phase 04B integrated & verified on API 35 |
| **Search** | **Ship** (unified notes/tasks search; locked notes & locked-linked events excluded fail-closed while unauthorized) | Verified in host + Phase 03A API 35 |
| **Private Vault & App Lock** | **Ship** (PIN/device auth via `NoteAuthorization` + `PinStore`, fail-closed `relock()` requiring `resume()`, scoped `FLAG_SECURE` via `CaptureProtectionGuard.kt`) | Verified in JVM (11/11), hosted CI, and Phase 03A API 35; Recents compositor pixels remain **UNVERIFIED** |
| **Attachments (Read/Import/Preview)** | **Ship** (app-private owned media: images, files, video playback, **MIT audio playback only** via `audioplayers`, **MIT PDF viewing** via compatible `pdfrx` or `open_file` system viewer) | Replacing `syncfusion_flutter_pdfviewer` and removing `flutter_sound`/`record`/`RECORD_AUDIO` scoped in `S1` |
| **Backup & Restore (`.nblbackup`)** | **Ship** (Argon2id `19 MiB / t=2 / p=1` + AES-256-GCM export/restore, legacy `NOTEABLE1` / `.zip` read compat, restore journal crash recovery) | Phase 04A dual-install SAF + crash recovery exercised on API 35; test-oracle hygiene follow-up in `S4` |
| **Navigation & Shell** | **Ship** (labeled 4-tab bottom `NavigationBar`: `Home`, `Notes`, `Tasks`, `Schedule`; drawer for secondary routes; 1-tap contextual FAB on Notes/Tasks/Schedule, 3-item menu on Home or long-press; **zero `NavigationRail` in V1**) | UX-04A-R retained; replaces icon-only bar & 2-tap `RadialQuickCreate`; drops dead `go_router` & `ContextualCreateControl` |
| **Appearance & Offline Typography** | **Ship** (Warm Linen default, opt-in Material You, bundled offline `Newsreader`/`Inter`/`JetBrains Mono`, high-contrast overrides, reduced-motion compliance) | Replaces cool mint + broken release `google_fonts`; scoped in `S2` |
| **Audio Recording & `RECORD_AUDIO`** | **Deferred to V2** (remove `flutter_sound`, `record`, `just_audio`, and `RECORD_AUDIO` permission) | Eliminates unmaintained MPL-2.0/JitPack dep & unjustified Play Store mic permission |
| **Multi-pane Tablet `NavigationRail`** | **Deferred to V2** (keep centered bottom nav on tablets/foldables) | Avoids high-risk layout rewrite prior to validated tablet demand |
| **Single-DB Consolidation & Live DB Encryption** | **Deferred to V2** (`sqlcipher_flutter_libs` is EOL `0.7.0+eol`; V2 evaluates `package:sqlite3` 3.x `sqlite3mc`/SQLCipher 4 + encrypted media streaming) | Zero migration/lockout risk for V1; honest privacy boundary |
| **Cloud Sync / Accounts / Telemetry** | **Non-goal** (strictly local-first; no `INTERNET` permission in main Android manifest) | Matches brand trust and zero-account positioning |
| **iOS / Web / Desktop Distribution** | **Out of scope (V1)** (scaffolding retained, Android-first support commitment only) | Unverified platforms |

---

## 3. Defensible Privacy & Security Contract

NoteHaven **must** state only claims proven by source and verification:

1. **Local-only storage:** No accounts, no analytics/telemetry, no remote cloud database, and no `INTERNET` permission declared in `android/app/src/main/AndroidManifest.xml`.
2. **App Lock & Private Vault = authorization gates, NOT at-rest encryption:** Live SQLite databases (`notehaven.db`, `notehaven_drift.db`, `notehaven_restore_journal.db`) and app-private media files remain **plaintext at rest** inside Android's sandbox (protected by Android file-based device encryption and `android:allowBackup="false"`). Never market live notes as "encrypted".
3. **Encrypted portable backups (`.nblbackup`):** Only exported `.nblbackup` containers are cryptographically sealed using **Argon2id (`19 MiB`, `iterations=2`, `parallelism=1`) + AES-256-GCM** with a separate passphrase (minimum 12 characters).
4. **Fail-closed authorization & capture protection:** Direct `authorize()` calls stay blocked after `relock()` until `resume()` re-authenticates. Locked notes and their linked schedules remain hidden across Home, Schedule, Search, and OS notifications (redacted text). `FLAG_SECURE` stays fail-closed on startup, pause, stop, focus loss, and protected routes; zero-frame Recents compositor pixels remain **UNVERIFIED** until frame-level hardware checks run.
5. **Cross-DB integrity:** `notes`/`attachments` live in `notehaven.db` (Sqflite v2) and `tasks`/`schedules`/`reminders`/`labels` live in `notehaven_drift.db` (Drift v3). Cross-file `note_id` links have no SQL foreign keys; soft-delete retains IDs for Undo, and permanent purge must run an explicit cross-DB orphan check (scoped in `S4`).

---

## 4. Modest-Hardware Performance Guardrails

Target baseline: mid-range and modest 3–4 GB RAM Android phones (API 29–36), **60 fps** local interaction:
- **Zero blur/glassmorphism** behind scrolling content or text layers.
- **Zero looping ambient animations**; all transitions honor `MediaQuery.disableAnimationsOf(context)`.
- **Lean native footprint:** prune 13 dead/replaced packages + 3 unused/legacy audio packages + `RECORD_AUDIO`; evaluate `flutter_animate` (2 imports) for optional removal.
- **Row-first grids** (avoid ragged column masonry that breaks chronological reading & TalkBack traversal) and `const` widgets + scoped Riverpod watchers.
- **Zero runtime font network requests** (all 3 variable TTFs bundled offline; system fallback handles `hi`/`zh` scripts).

---

## 5. Owner-Gated Release Criteria (NO-GO Until Satisfied)

1. All authorized V1 slices (`S1`–`S4`) green on `flutter analyze`, full host tests, Gradle JVM tests, hosted dual-job CI, and exact-SHA API 35 smoke/privacy/recovery/reminder checks.
2. Physical Android 14/15/16 acceptance (`S5`): TalkBack, `2×` text at `320dp`, reduced motion, Material You toggle, OEM Doze/alarm behavior, cold-start/jank profile, hardware biometrics, and Recents `FLAG_SECURE` observation.
3. Private release keystore (`android/key.properties` kept outside Git/Drive/Notion), permanent `applicationId` (`com.xenaquas.notehaven`), `versionCode`/`versionName`, and distribution channel confirmed by Hamza.
4. PR reconciliation (`#2`–`#10`) and merge into protected `main` approved by Hamza.
