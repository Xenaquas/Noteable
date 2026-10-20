# Phase 2 — P0 Privacy, Authentication and Security Hardening

> Executed 2026-10-20 on the Noteable / Digital Memory Flutter project.
> Phase 3 (backup/recovery) was not started. No schema, dependency or architecture changes were made.

## A. Executive summary

**Objective:** prove that every protected note, attachment and sensitive record is unreachable
without valid authorization, across all application entry points, and harden any gap found.

**Initial privacy state:** the Phase A privacy commit `6063142` already provided centralized
scoped authorization, repository-level redaction, secure PIN storage/migration and lifecycle
revocation; Phase 1 (commit `cbaad25`) established the clean, tested baseline (31/31 host tests,
8/8 Android integration tests, zero analyzer diagnostics, debug APK and persistence verified).

**Findings verified this phase:**

- **F01 (locked-content access): VERIFIED FIXED.** Repository, list/preview/editor, File Manager,
  search, task/schedule-linked routes, notification center, in-app banners and export/share
  boundaries all enforce the same policy. Redaction is verified at the repository level and live on
  the emulator.
- **F09 (PIN/session security): VERIFIED FIXED.** PBKDF2-HMAC-SHA256 (600k iterations, random salt,
  256-bit verifier) in secure storage, legacy plaintext migration, persistent throttling, scoped
  grants, timeout and background revocation all verified by existing tests plus new semantics tests.
  No plaintext PIN exists in ordinary preferences (live preference dump).
- **New finding P2-01 (FIXED THIS PHASE):** the Schedule tab read full notes via a fail-closed
  repository method for display-only reminder markers. A reminder owned by a locked note threw
  `StateError: Unlock required` outside any error handling, so the Schedule tab failed to load
  (denial of service, and an unhandled async exception). Fixed by using the redacted, non-throwing
  summary reader for display; locked reminders now show only the "Locked note" placeholder.
- Two latent defense-in-depth gaps were documented, not changed (section C, P2-02/P2-03).

**Final assessment:** the privacy boundary is verified across identified entry points. Privacy
release gate: **PASS for automated and emulator verification**; physical-device and live
notification-delivery acceptance remain NOT VERIFIED. The application is still not release-ready
overall because Phase 3 recovery defects (F02/F03/F04/F05) remain open.

## B. Security architecture (as implemented)

- **Access control:** one injected `NoteAuthorization` holds in-memory capabilities keyed by note id
  and `NoteOperation` (read, edit, attachment, changeLock, delete, share, export). UI never supplies
  a trusted unlock boolean. `NoteRepository` consults the persisted lock flag and requires the
  capability for protected reads/mutations; mutations re-check inside a transaction.
- **Scoping:** read/edit include attachment; attachment-only does not include read; share/export/
  delete/changeLock are separate capabilities. Vault unlock is an explicit authenticated
  vault-wide read policy for currently locked ids.
- **Lifecycle:** monotonic timeout (default 5 min, configurable; "Off" disables foreground expiry
  only), background relock suspends capabilities, resume requires fresh authentication, generation
  counters and a single in-flight attempt prevent late/duplicate results from granting access. The
  root `PrivacyHost` shield covers the whole navigator, removes focus and hides semantics; Android
  `FLAG_SECURE` blocks capture and recents snapshots.
- **Credentials:** `PinStore` serializes verification/migration, stores a salted PBKDF2 verifier in
  platform secure storage, migrates and deletes legacy plaintext only after verified persistence,
  retries interrupted migration and persists failed-attempt counters/blockout.
- **Auth fallback:** device authentication first; configured PIN fallback; no PIN and no device
  credential fails closed with an explanatory message. Unavailable biometrics never enable access.
- **Protected data flow:** locked lists/summaries expose only id, locked flag and a generic
  placeholder; attachment enumeration joins the owning note and drops unauthorized rows; search
  excludes locked rows; notifications and banners use generic text/summaries.
- **Threat model boundary:** this is application-level authorization, **not encryption at rest**.
  SQLite/Drift databases and media files remain plaintext; filesystem/root/device extraction,
  backups, screenshots of other apps and compromised OS credentials are out of scope.

## C. Finding-level status

| ID | Finding | Status | Evidence |
|---|---|---|---|
| F01 | Locked content reachable through alternative paths | **VERIFIED FIXED** | `test/note_repository_privacy_test.dart`, `test/privacy_routes_test.dart`, `test/widget_test.dart`, live scenarios T1-T7 |
| F09 | Weak PIN storage/session handling | **VERIFIED FIXED** | `test/lock_service_test.dart`, `test/note_authorization_test.dart`, `test/privacy_host_test.dart`, live T8-T10 |
| P2-01 | Locked-note reminder broke the Schedule tab (fail-closed read used for display; unhandled `StateError`) | **FIXED THIS PHASE** | red test [logs/02](../evidence/phase-2-2026-10-20/logs/02-schedule-privacy-red.txt) -> green [logs/03](../evidence/phase-2-2026-10-20/logs/03-schedule-privacy-green.txt) |
| P2-02 | Unused alternate `note_editor_vm.dart` reads a note without authorization | **OPEN (low, unreachable)** | source review; not wired into any screen; recommend removal with the Phase 3 cleanup |
| P2-03 | `BackupService.listNotes()` exposes repository summaries without an authorization parameter | **OPEN (low, defense in depth)** | current sole caller guards locked notes; Phase 3 should move backup behind explicit authorization |
| P2-04 | Live locked-attachment metadata hiding | **NOT VERIFIED (unit-verified)** | host tests cover attachment queries; no synthetic attachment was added on device |
| P2-05 | OS notification delivery/lock-screen content | **NOT VERIFIED** | generic note title/body and redacted notification-center display verified in code + host test; no reminder was scheduled live |
| P2-06 | Physical biometric/device-credential behavior | **NOT VERIFIED** | emulator has no enrolled biometrics |

Accepted product decision: locked items may disclose their **existence** and count (for example
"Locked note" tiles and the "2 secured" dashboard metric). Titles, bodies, categories, timestamps,
attachment names/paths and reminder text are not disclosed.

## D. Code implementation

One product change was necessary; the rest is regression coverage.

**P2-01 root cause:** `ScheduleTab._loadWeek` loaded reminder owners with
`noteRepo.getNote`, which correctly throws `NoteAccessDenied` for locked notes. The call was
outside any error handling, so one locked-note reminder aborted the whole week load (spinner stuck,
unhandled async exception) even though the screen only needs a display marker.

**Correction (minimal):** `lib/presentation/views/schedule/schedule_tab.dart` now uses
`noteRepo.getNoteSummary` for the display path. Summaries return full entities for unlocked notes
(no behaviour change) and redacted placeholders for locked notes, and never throw. A comment records
why a fail-closed reader must not be used for optional presentation data.

| File | Change |
|---|---|
| `lib/presentation/views/schedule/schedule_tab.dart` | display-only note reminder owner read switched to `getNoteSummary` (+ explanation) |
| `test/support/privacy_fixture.dart` | optional task/schedule/reminder repository overrides for matrix tests (test infra only) |
| `test/schedule_privacy_test.dart` | **new**, test-first red -> green regression for P2-01 |
| `test/security_hardening_test.dart` | **new**, 7 coverage-gap regressions |

Compatibility: no database, schema, dependency, migration or navigation changes; the redacted
placeholder remains visible for locked reminders, so the Calendar still shows that a reminder
exists without exposing content.

Tests proving the corrections: all 8 new tests pass; the existing 31 tests still pass.

## E. Security test matrix

| ID | Entry point | Initial state | Expected | Actual | Result | Evidence |
|---|---|---|---|---|---|---|
| T1 | Note list / dashboard | no grants | locked title/body/file hidden; placeholder allowed | "Locked note" tiles only | PASS | [logs/13](../evidence/phase-2-2026-10-20/logs/13-cancel-denied-back-to-list.txt) |
| T2 | Note preview (locked) | no grants | PIN prompt, no content | `Enter PIN` shown | PASS | [logs/12](../evidence/phase-2-2026-10-20/logs/12-locked-note-pin-prompt.txt) |
| T3 | Cancel authentication | prompt open | denial, no grant, no content | back to redacted list | PASS | [logs/13](../evidence/phase-2-2026-10-20/logs/13-cancel-denied-back-to-list.txt) |
| T4 | Wrong PIN | prompt open | rejection message, no access | "PIN not accepted..." + list | PASS | [logs/14](../evidence/phase-2-2026-10-20/logs/14-wrong-pin-denied.txt) |
| T5 | Correct PIN | prompt open | only intended note content | `SECRET_ALPHA_9173` visible | PASS | [logs/15](../evidence/phase-2-2026-10-20/logs/15-note-a-authenticated.txt) |
| T6 | Second locked note after authenticating the first | grant for A only | fresh prompt for B | `Enter PIN` shown again | PASS | [logs/16](../evidence/phase-2-2026-10-20/logs/16-scoped-prompt-for-note-b.txt) |
| T7 | File Manager | no grants | no locked attachment metadata | "No attachments found", no private titles/paths | PASS (no attachment existed -> P2-04) | [logs/20](../evidence/phase-2-2026-10-20/logs/20-file-manager-no-private-metadata.txt) |
| T8 | Search | no grants | locked content never returned | "No matches" for locked-only word | PASS | [logs/19](../evidence/phase-2-2026-10-20/logs/19-search-locked-word-empty.txt) |
| T9 | Session timeout with preview open | authorized, 1-min timer | relock and hide cached content | root shield "Digital Memory is locked" | PASS | [logs/18](../evidence/phase-2-2026-10-20/logs/18-session-timeout-while-preview-open.txt) |
| T10 | Background/resume | active grant | relock shield; fresh auth required | shield + "Unlock with PIN" | PASS | [logs/17](../evidence/phase-2-2026-10-20/logs/17-background-relock-shield.txt) |
| T11 | Notification Center | no reminders | no private text | "No scheduled reminders." | PASS (display); delivery NOT VERIFIED | [logs/21](../evidence/phase-2-2026-10-20/logs/21-notification-center.txt) |
| T12 | Public workflows | normal | public note/task/search/schedule/persistence work | public note, task and settings persisted after relaunch | PASS | session log / device-state |

Automated equivalents cover the same boundaries without UI: repository summary redaction,
lock-transition authorization, attachment scoping, relock/resume, invalid id sets, malformed PIN
input and notification-center redaction (`test/security_hardening_test.dart`), plus the schedule
regression (`test/schedule_privacy_test.dart`).

## F. Android emulator report

| Item | Value |
|---|---|
| Emulator | `Noteable_Privacy_API35_20261019` (disposable AVD, synthetic data only) |
| Serial | `emulator-5556` (detected; the previous 5560 instance had stopped) |
| OS / API | Android 15 / API 35, x86_64, 1080x2400 |
| Build | `flutter build apk --debug`, 221,897,232 bytes, SHA-256 `A11E6B8F...26895DCC` |
| Secure screen | `SECURE` flag on the app window; screencaps are black ([logs/22](../evidence/phase-2-2026-10-20/logs/22-window-flags-secure.txt)) |

Authentication/navigation results: locked notes prompted for a 6-digit PIN, cancellation and wrong
PIN denied access, correct PIN opened only the requested note, a second locked note prompted again,
search/File Manager/Notification Center disclosed nothing private, and both a 1-minute timeout with
the preview open and a background/resume cycle produced the root shield. No app fatal exception or
RenderFlex overflow appeared in the session logcat. Public workflows remained functional.

Infrastructure note: one integration attempt failed because the emulator went offline mid-run
(`adb uninstall ... device offline`, tests "did not complete"); the AVD was relaunched (new serial
5556) and the suite then passed 8/8. This is recorded as infrastructure, not product, failure.

## G. Regression testing

| Gate | Result |
|---|---|
| `flutter analyze` | **No issues found** (exit 0) |
| `flutter test` | **39/39 passing** (31 existing + 1 schedule regression + 7 hardening) |
| `flutter test test_known_failures` | **2 expected failures retained** (F02, F04 — Phase 3) |
| Android integration suite | **8/8 passing** ([logs/09](../evidence/phase-2-2026-10-20/logs/09-integration-android.txt)) |
| Debug APK | **PASS** |
| Flaky/unreproduced | The integration offline failure above (environment, not product) |
| Analyzer suppressions | None added |

## H. Security decision record

1. **Threat model.** Protect private note content from other users of the unlocked device and from
   casual in-app discovery. Out of scope: root/ADB data extraction, device-forensics of plaintext
   SQLite/media, malicious OS/IME, cloud/sync compromise, screenshots taken by other apps.
2. **Authorization policy.** Capabilities are per note id and per operation; UI flags never grant
   access; repository re-checks the persisted lock flag; mutations re-check transactionally;
   attachment-only cannot read the owner body; cross-note leakage is prevented.
3. **Session/revocation.** Timeout (default 5 min; "Off" disables foreground expiry only), background
   relock suspends grants, resume requires fresh authentication, generation counters reject stale
   callbacks; the root shield hides pushed content and semantics until re-authentication.
4. **PIN policy.** Six numeric digits, PBKDF2-HMAC-SHA256 600k iterations with a random 16-byte salt
   and constant-time comparison, verifier and counters in platform secure storage, 30 s..1 h
   escalating blockout starting at five failures, legacy migration with verified persistence before
   plaintext removal, no unauthenticated PIN reset/replacement.
5. **Biometric fallback.** Device authentication first, configured PIN fallback; unavailability or
   cancellation fails closed; enabling app lock does not disable protection when biometrics fail.
6. **Attachments.** Inherit the owner note policy; enumeration joins the note and filters; opening a
   file requires the attachment capability; locked-note reminders display a generic placeholder.
7. **Navigation/background.** The root shield plus `FLAG_SECURE` prevent stale UI, semantics, focus,
   clipboard shortcuts and task-switcher disclosure; background transitions revoke pending grants.
8. **Notifications/exports.** Note notifications use fixed generic title/body and never become an
   authentication grant; locked content is excluded from backup/export, and bulk export is blocked
   with an accurate message until encrypted Phase 3 backup exists.
9. **Limitations.** Application-level authorization is not encryption at rest; plaintext databases
   and media remain; existence/count disclosure for locked items is intentional; physical biometrics
   and notification delivery on a lock screen are not verified.

## I. Phase verdict

**Phase 2 privacy gate: PASS (automated host + Android emulator verification).**
- Passed: F01 and F09 verification across entry points; scoped capabilities; fail-closed behavior;
  PIN/migration/throttling; timeout and background relock; search/File Manager/notification-surface
  redaction; one real defect found and fixed; full regression suite; clean analyzer; Android build;
  public workflows intact.
- Not verified: physical-device biometric/credential behavior (P2-06), live locked-attachment
  metadata (P2-04), live OS notification delivery/lock-screen content (P2-05).
- Known open defects: P2-02 and P2-03 (low, documented); F02/F03/F04/F05 remain Phase 3.

**Git:** branch `phase-2/privacy-hardening`; Phase 1 and privacy commits preserved
(`6063142`, `cbaad25`); rollback point `phase1-baseline` / `cbaad25`; Phase 2 commit hash is
recorded in the hand-off message. No push, no branch rewrite.

**Next phase:** Phase 3 — Backup, Recovery and Data Protection (F02/F03/F04/F05), including
encrypted backup and an authorization-aware backup API (P2-03).
