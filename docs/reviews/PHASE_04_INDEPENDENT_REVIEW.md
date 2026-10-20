# Phase 4 Independent Engineering Review

**Reviewer:** DeepSeek Harness independent review role (read-only, separate worktree)
**Date:** 2026-10-20 (Asia/Kolkata)
**Reviewed commit:** `ca528836b5854cd5d44b4985912ffd51bb7cc21a`
**Baseline:** `6dc2d92ccc1bbae521e7fba7af7c79dc5012a0c9` (Phase 3 checkpoint)
**Branch:** `phase-4/task-reminder-reliability` (5 commits, 24 files, unpushed)

> This report is the independent review deliverable. It does not modify application source,
> schema, branches or history. Independent tests exist only in the review worktree
> (`A:\dm-review-phase4`) and are copied to `docs/reviews/evidence/phase4/`.

---

## A. Reviewed commit, baseline and change inventory

| Item | Value |
|---|---|
| Reviewed HEAD | `ca52883` test(database): verify populated migration contracts and record provenance gaps |
| Baseline (Phase 3) | `6dc2d92` test(recovery): verify Android restore and preserve canonical media |
| Commits under review | `0e9a76e` baseline red, `d993ca6` subtask identity, `5771519` reminder cancellation, `9ccb48a` reconciliation, `ca52883` migration contracts |
| Files changed | 24 (12 application/test Dart, 2 reports, 1 architecture spec, 6 evidence files, 3 misc) |
| Raw diff | +5342 / -3369 lines |
| Whitespace-insensitive diff | +2450 / -477 lines |
| Schema version | unchanged (`schemaVersion => 3`); no DDL, dependency or manifest change in Phase 4 |
| Working tree | **DIRTY**: `M test/responsive_routes_test.dart`; untracked `integration_test/phase4_reliability_test.dart`, `test_driver/phase4_android_qa.py`, `docs/evidence/phase-4-2026-10-20/05-native-fixture-first-run.md` |

**Change inventory (application code):**

| File | Real change | Assessment |
|---|---|---|
| `lib/data/repositories/task_repository.dart` | +184 net: `saveTask` transaction, `SubtaskEdit`, identity-preserving `_saveSubtasks`, `_syncReminderIntent`, explicit delete, `WorkspaceAccess` wrappers | Sound; transactional and tested |
| `lib/data/local/databases/app_drift_database.dart` | DAO methods wrapped in `WorkspaceAccess`, `inDirectory` test constructor; +212/- lines, largely reformat | No schema change; wrappers sound |
| `lib/core/services/notification_sync_service.dart` | +520 net: shared init, serialized reconcile, payload v2, ID mapping, permission/exact state, foreground fallback | Substantial and mostly sound; two design findings below |
| `lib/presentation/view_models/tasks_vm.dart` | +125 net: editor save boundary, reminder offset, post-commit warning | Reminder-offset logic sound; stale-state issue P4-01 |
| `lib/presentation/views/tasks/task_editor_screen.dart` | +174 net: hydrate IDs/completion, disable Save during hydration/failure, typed edits | Meets F06 editor requirements |
| `lib/presentation/views/tasks/subtask_draft.dart` | typed draft with id/completed/key | Sound |
| `lib/presentation/widgets/in_app_reminder_host.dart` | +86 net: repo-backed task lookup, completion guard, lifecycle | Sound |
| `lib/presentation/views/settings/notification_center_screen.dart` | +84 net: issue display, enable/retry actions | Sound but 30-day horizon P4-07 |
| `lib/presentation/views/note_preview/note_preview_screen.dart` | +10 real lines (rest reformat) | No behavioural regression found |
| `lib/app/app.dart` | removed startup `init()` call | Correct; initialization is now single-path via the host |
| `lib/data/repositories/reminder_repository.dart` | +19 net helper methods | Sound |
| `lib/presentation/view_models/di.dart` | dispose notification service; soft-deleted notes included for vault lock list | Sound |

Unrelated modifications: the committed diff contains mass reformatting (raw 5342 insertions vs 2450 whitespace-insensitive).
No dependency, Android manifest, privacy, attachment, backup or recovery file is touched.

---

## B. Skills and tools actually used

| Capability | Status |
|---|---|
| Read-only git history/diff inspection | Used (`git log`, `git diff`, `git worktree`) |
| Isolated checkout | Created `A:\dm-review-phase4` at `ca52883` (detached); production tree untouched |
| Flutter analyzer/tests | Used in the worktree: `flutter analyze --no-pub lib` -> **No issues found**; `flutter test --concurrency=1` -> **182/182 passed** (2:56) |
| Independent adversarial tests | Written and executed in the worktree (12 tests across 3 files); results below and in `docs/reviews/evidence/phase4/` |
| Source cross-checks | Flutter 3.47.5 SDK source inspected for `onReorderItem` contract; Drift 2.29 generated schema inspected |
| Context7 | **NOT AVAILABLE** in this session. Plugin/API claims were checked against installed package versions and official Android documentation instead. |
| Android emulator | **NOT USED for mutation or test execution.** `emulator-5562` holds the implementer application (installed, foreground) and Phase 4 is still in progress; the review instruction forbids concurrent use. Native gates are recorded as NOT VERIFIED. |
| Practical SQLite/Drift validation | Used `sqlite_master`, `PRAGMA foreign_keys`, `PRAGMA user_version` in the independent test |

Limitation: no physical device, no reboot, no OEM power manager, no lock-screen/capture inspection, and no independent native notification delivery observation.

---

## C. Source-level review summary

Verified by reading the full Phase 4 application diff and the affected call sites:

* The task save path is a single Drift transaction covering parent, children and reminder intent; child identities are validated against the parent; empty list means delete; null means unchanged.
* Reminder intent converges from the database: one scheduled row per task, future-only, completed owners excluded, deletion explicit.
* Notification reconciliation now compares persisted intent with native pending requests instead of blindly cancelling; payloads are versioned and generic; exact/inexact mode is chosen from capability, not requested blindly.
* Initialization is one shared future with retry after failure; the startup permission request was removed; permission and exact-alarm state are surfaced in Notification Center.
* No schema, dependency, manifest, privacy-engine, media, backup or restore source changed.

Findings from source review are consolidated in section J.

---

## D. F06 independent verification (subtasks)

Method: fresh `AppDriftDatabase.inDirectory` in a temp directory, real `TaskRepository`, process-restart by closing and reopening the database file. Test: `review_phase4_findings_test.dart` (2 tests).

| Audit question | Result |
|---|---|
| Existing subtask IDs preserved | **PASS** — reordered/retained rows keep IDs after save and after reopen |
| Parent title edit preserves completion | **PASS** — completed middle child stayed completed |
| Deleting the final subtask is durable | **PASS** — empty edit list leaves zero rows after save |
| Ordering preserved | **PASS** — `sort_index` 0..n-1 in the submitted order |
| Parent + subtask writes transactional | **PASS** — committed suite includes a real SQL-trigger rollback test; source wraps one transaction |
| Rapid double-submit duplicates | **PASS (UI)** — Save disabled while `_saving`; provider save returns the committed identity |
| Stale UI overwrites newer changes | **FAIL — P4-01** — no version/CAS check; a stale editor save clears a completion made elsewhere and reactivates the reminder (reproduced) |
| Owner IDs validated | **PASS** — foreign/duplicate/unknown IDs throw and roll back |
| Rollback restores pre-edit state | **PASS** — committed trigger test; independent save/read consistency confirmed |
| Orphaned/detached subtasks | **PASS on application paths** — `deleteTask` removes children explicitly; FK cascade is inert (see F10) |

Independent evidence (verbatim results): `F06 exact review scenario ... PASS`; `F06 removing every subtask is durable ... PASS`.

---

## E. F07 independent verification (reminders)

Method: real Drift reminders plus the host-level fake native boundary from the implementation suite; 5 independent tests (`review_phase4_f07_f08_test.dart`) plus 6 in `review_phase4_findings_test.dart`.

| Scenario | Result |
|---|---|
| DB is authoritative reminder source | **PASS** — reconciliation derives expected state from `reminders` |
| Complete just before delivery | **PASS (host)** — DB rows canceled in the same transaction; reconcile removes pending registration |
| Change reminder time twice rapidly | **PASS** — exactly one scheduled row, matching the last requested instant; repeated reconcile schedules once |
| Complete then reopen | **PASS** — future matching intent reactivated, overdue intent never recreated (committed suite) |
| Bulk completion with multiple alerts | **PASS** — both registrations removed; DB all canceled |
| Delete while scheduling is pending | **PASS (host)** — pending registration canceled, rows deleted |
| Platform cancellation exception | **PASS (host)** — DB cancellation durable; retry converges |
| Restart during rescheduling | **NOT VERIFIED** — no independent process-death test; native integration is uncommitted and not passing |
| Repeated reconcile creates duplicates | **PASS** — second reconcile performs no new schedule |
| Completed task cannot alert later | **PARTIAL** — while app runs and reconciles, yes; cross-resource race remains (P4-F07-1) |

Independent evidence: `long-horizon reminder (30 days) is registered once with generic text`; `permission denial withholds native scheduling, regrant restores it`; `deletion removes persisted intent and the pending registration`; `platform cancellation failure keeps DB cancellation and retries cleanly`; `bulk completion cancels every owned registration in one pass` — all PASS.

**P4-F07-1 (LOW/MEDIUM):** completion/deletion commits before native cancellation. If the process dies between commit and `reconcile`, or every reconcile attempt fails until after the fire time, a completed or deleted owner can still produce one stale OS alert (generic text only). The spec acknowledges no cross-resource atomicity but does not state this user-visible consequence or a mitigation. Record explicitly; optionally have the tap handler show completed/deleted state.

---

## F. F08 lifecycle and Android restrictions

Verified in source and host tests:

| Requirement | Result |
|---|---|
| One shared async initialization path | **PASS** — `init()` returns `_initializing`; committed test asserts one plugin initialization |
| Retry after initialization failure | **PASS** — `_initializing` cleared in `finally`; retry re-initializes (committed test) |
| Duplicate scheduler initialization | **PASS** — same future; no second `_plugin.initialize` |
| Lost initialization errors | **PASS** — `issue` retains a retry message; callers do not silently ignore |
| Foreground/background transitions | **PASS (host)** — foreground keeps native registrations; background reconciles; in-app fallback only when notifications are denied |
| No cancellation of all reminders at cold start | **PASS (source/host)** — startup reconciles, cancel-all was removed |
| Permission denial and regrant | **PASS (independent host)** — denial schedules nothing, keeps intent and surfaces issue; regrant schedules exactly one |
| Exact-alarm denial | **PASS (source/host)** — capability check selects `inexactAllowWhileIdle`; no startup request |
| All-future scheduling (including >7 days) | **PASS (independent host)** — 30-day reminder registered once |
| Generic privacy-safe payload | **PASS (independent)** — payload `v2:` carries IDs/instant/mode/tone only; title/body contain no title or private text |
| Reboot recovery | **NOT VERIFIED** — `ScheduledNotificationBootReceiver` + `BOOT_COMPLETED` + `RECEIVE_BOOT_COMPLETED` are present, but no independent reboot test |
| Clock/timezone changes | **NOT VERIFIED** — one-shot UTC instants are correct; behaviour after a wall-clock change is untested |
| Force-stop / Doze / OEM limits | **NOT VERIFIED** — correctly documented as limits, not guarantees |

Manifest confirmed: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM`, boot/package-replace receivers, `allowBackup=false` (Phase 3). No `USE_EXACT_ALARM` (Play policy).

**P4-F08-3 (MEDIUM, reproduced):** `reconcile()` holds the global `WorkspaceAccess` lease while awaiting `pendingNotificationRequests`, `zonedSchedule`, `cancel` and `getActiveNotifications`. A slow or hung platform channel therefore blocks every workspace read/write (UI). Independent test `review_phase4_lease_test.dart` gates the plugin call and shows `TaskRepository.getTask` timing out; it completes only after the plugin is released. Minimal fix: snapshot persisted intent under the lease, release it, perform native I/O outside, then re-acquire briefly for mapping/status writes.

**P4-F08-1 (MEDIUM):** on Android 13+ notification permission is denied by default. The only request path is Notification Center. A user who creates a reminder in the task editor receives a warning snackbar but no permission prompt; reminders stay silent until the user finds Notification Center. Minimal fix: request permission contextually on first reminder creation (still no startup overlay) and/or offer an inline action in the editor warning.

**P4-F08-2 (LOW):** `NotificationCenterScreen` lists only reminders within 30 days (`dueUntilUtc(now + 30 days)`), while Phase 4 deliberately schedules all future intent. Long-horizon reminders are invisible in the only reminder UI and past/missed ones are absent entirely. Minimal fix: remove the artificial cap or add a horizon label plus a missed section.

**P4-F08-4 (LOW):** on iOS, `resolvePlatformSpecificImplementation<Android...>()` is null, so `_allowed` defaults to true and permission denial is never surfaced. Out of current Android scope but should be explicit.

---

## G. F10 migration integrity

Current committed evidence:

* No schema change, no reset, no destructive fallback; `schemaVersion` remains 3.
* Synthetic v1/v2 contracts are derived from current DDL; the official Drift validator runs on fresh v3; all six tables are populated; rows, defaults, FK declarations, integrity and a second open are checked; duplicate-column failure preserves file, schema, version and rows.
* **Historical v1/v2 acceptance: NOT VERIFIED.** No authentic old schema, database, export or old APK exists in reachable history; the implementation report states this and does not claim compatibility. A synthetic contract cannot certify a real upgrade.
* The app ships schema v3 as its first source commit, so there is no evidence any user install predates v3. This supports scoping F10 to synthetic contracts, but the release gate as written (upgrades from each historical schema) cannot pass without provenance.

Independent confirmation of two documented gaps (`review_phase4_findings_test.dart`):

1. **P4-04 (MEDIUM, performance/honesty):** the seven `Table.indexes` getters (`idx_tasks_due`, `idx_tasks_priority`, `idx_schedule_start`, `idx_schedule_end`, `idx_reminder_owner`, `idx_reminder_fire`, `idx_subtasks_task`) are ordinary getters, not `@TableIndex`; fresh databases contain **zero** `idx_*` indexes. Queries such as subtask-by-task and reminders-by-owner fall back to scans. Fix: add an explicit index migration with its own provenance, or delete the dead declarations and document the scan.
2. **P4-05 (MEDIUM, integrity assumption):** `PRAGMA foreign_keys` is **0**; `ON DELETE CASCADE` is inert. Task delete/save compensate in application code, but any other delete path (raw SQL, future feature) leaves orphan children; cross-database `noteId` references are still unenforced. Fix: decide and test one policy (enable FK in `beforeOpen` with populated migration tests, or keep explicit deletes and document).

**P4-F10-1 (MEDIUM):** a failed upgrade (for example the tested duplicate-column v1 shape) throws when Drift opens; the test proves the file is preserved, but there is no reviewed user-facing failure path. The note database still opens, while task/schedule providers fail; the app should surface a recovery/backup action rather than a loading/exception state. Verification needed on device with a populated invalid database.

---

## H. Privacy and recovery regression results

| Check | Result |
|---|---|
| Locked-note reminder titles remain generic | **PASS** — host payload/title/body assertions; source uses `Note reminder` / `A reminder is due` |
| Schedule does not crash on locked-note reminder | **PASS** — Phase 2 `getNoteSummary` retained; full route suite passes |
| Notifications cannot unlock private notes | **PASS (source)** — tap routes to preview/editor which re-authorize; no grant path added |
| Payload contains no private text/paths | **PASS** — independent payload assertion; only reminder/owner IDs, instant, mode, tone |
| Attachment authorization unchanged | **PASS** — Phase 4 does not modify note repository, attachment repository or attachment UI; privacy suite passes |
| `FLAG_SECURE` remains enabled | **PASS** — `MainActivity` and manifest unchanged by Phase 4 |
| Background session revocation | **PASS** — `PrivacyHost`/authorization unchanged; privacy tests in the 182-test suite pass |
| Phase 3 recovery regressions | **PASS at host level** — the full 182-test suite includes workspace validation/recovery tests |
| Phase 3 native recovery gate | **NOT VERIFIED here** — Phase 4 report asserts Phase 3 native recovery passed, but the committed Phase 3 report states checkpoint 3.5 and the P0 Android gate remain NOT VERIFIED, and no Phase 3 native evidence is committed in Phase 4. Evidence conflict (P4-12). |

No privacy regression attributable to Phase 4 was found. The broader open risk from earlier reviews (local SQLite/media are not encrypted at rest; `allowBackup=false` mitigates cloud exposure) is unchanged and out of Phase 4 scope.

---

## I. Independent Android QA matrix

**Status: NOT EXECUTED.** Reason: the implementer holds `emulator-5562` with `com.example.digital_memory` installed and foreground, Phase 4 is explicitly IN PROGRESS, and the review instruction forbids concurrent work against the same emulator. The implementer native artifacts are uncommitted and record two failed runs, not a PASS.

| Test | Independent result |
|---|---|
| Edit parent with completed subtask | Host PASS; native NOT VERIFIED |
| Remove all subtasks | Host PASS; native NOT VERIFIED |
| Reorder and restart | Host PASS (DB reopen); native process restart NOT VERIFIED |
| Complete task with reminder | Host PASS; native delivery/cancellation NOT VERIFIED |
| Delete task | Host PASS; native pending removal NOT VERIFIED |
| Reschedule, no duplicate | Host PASS; native registration NOT VERIFIED |
| Permission denied / restored | Host PASS with fake boundary; native dialog NOT VERIFIED |
| Background/resume | Host PASS; native NOT VERIFIED |
| Process restart | NOT VERIFIED |
| Reboot | NOT VERIFIED |
| Long-horizon reminder | Host PASS (30 days scheduled); native delivery NOT VERIFIED |
| Legacy DB upgrade | Synthetic PASS; authentic historical NOT VERIFIED |
| Locked-note reminder privacy | Host/source PASS; native lock-screen content NOT VERIFIED |

Uncommitted implementation evidence (`05-native-fixture-first-run.md`) records: first run failed with `TasksViewModel used after disposal`; second run failed a date-shift assertion (microsecond vs integer-second persistence). Both are retained as failed runs, not acceptance.

---

## J. Findings ranked by severity

| ID | Severity | Area | Summary |
|---|---|---|---|
| P4-01 | MEDIUM | F06/F07 | Stale editor save overwrites a completion made elsewhere and reactivates the reminder (last-write-wins). Reproduced. |
| P4-02 | MEDIUM | F08/architecture | Reconciliation holds the global workspace lease across native notification I/O; a slow/hung plugin blocks all DB access. Reproduced. |
| P4-03 | MEDIUM | F10 gate | Historical v1/v2 migration compatibility cannot be certified; mandatory gate unmet (synthetic fixtures only). |
| P4-04 | MEDIUM | F10/performance | Seven declared indexes are never created; fresh DB has zero `idx_*`. |
| P4-05 | MEDIUM | F10/integrity | Drift FK enforcement is off; cascade declarations are inert. |
| P4-06 | MEDIUM | F08/UX | Android 13+ notification permission is only requested in Notification Center; reminders created elsewhere are silent until then. |
| P4-07 | LOW | F08/UI | Notification Center hides reminders beyond 30 days and all past/missed ones. |
| P4-08 | LOW | F07/history | Later saves rewrite `fired` rows to `canceled`; canceled ledger rows accumulate without compaction. |
| P4-09 | LOW | API | `reschedulePending(untilUtc)` ignores its parameter. |
| P4-10 | LOW | Reviewability | Mass reformatting obscures the functional diff (5342 vs 2450 insertions). |
| P4-11 | LOW | Repo hygiene | Dirty worktree with uncommitted native test/driver/evidence and a modified test file; not attributable to the commit. |
| P4-12 | LOW/MEDIUM | Process/docs | Phase 4 report is IN PROGRESS; Phase 4 asserts Phase 3 native recovery passed while Phase 3 report says the native P0 gate is NOT VERIFIED. |
| P4-13 | BLOCKER for acceptance | Native gate | Independent native matrix not executed; no committed native PASS exists for T01-T20, reboot, delivery, lock screen or permissions. |

Finding details:

### P4-01 - Stale completion overwrite (MEDIUM)
* Affected: `TasksViewModel.saveTask` (`tasks_vm.dart:190-244`), `TaskEditorScreen._save` (`task_editor_screen.dart:659-709`), `TaskRepository.saveTask` (`task_repository.dart:136-157`).
* Root cause: no optimistic concurrency. The editor submits its hydration snapshot (`_isCompleted`, child completion) and the repository writes it unconditionally; a completed task becomes active and its future reminder returns to `scheduled`.
* Reproduction: `test/review_phase4_findings_test.dart` - save a future reminder, reconcile, complete the task externally, reconcile (registration removed), then call `TasksViewModel.saveTask` with the stale `isCompleted: false`. Result: task incomplete, one scheduled row, reminder re-registered on next reconcile.
* Expected: completion and reminder cancellation are monotonic unless the editor explicitly changed completion (or the save is rejected on a version conflict).
* Minimal fix: pass the loaded task revision/updatedAt with the save; inside the transaction, compare and either reject with a conflict or merge completion/reminder intent. Add this regression to the ordinary suite.
* Verification: focused test red before, green after; repeat with two editor routes and with the in-app banner action.

### P4-02 - Workspace lease held across plugin I/O (MEDIUM)
* Affected: `NotificationSyncService.reconcile` (`notification_sync_service.dart:101-113`) -> `_reconcile` (`:137-287`) executes platform calls inside `WorkspaceAccess.run` (`:105`); lock implementation `workspace_access.dart:24-66`.
* Root cause: serialization scope includes external I/O; lock hold time is unbounded by the platform channel.
* Reproduction: `test/review_phase4_lease_test.dart` - gate `pendingNotificationRequests`; `TaskRepository.getTask` times out until the gate is released.
* Expected: database reads/writes remain available while notification convergence runs.
* Minimal fix: read intent under the lease, release, perform plugin calls outside, re-acquire for durable mapping/status writes; make reconciliation idempotent across the split. Keep one reconcile in flight.

### P4-03 - Historical migration gate (MEDIUM, mandatory)
* Affected: `docs/reports/PHASE_04_MIGRATION_REPORT.md:1-7`, `test/phase4_migration_test.dart:51-100`.
* Root cause: no authentic v1/v2 artifact exists; synthetic DDL derives from today current schema, so it cannot prove what old releases stored or that all tables existed.
* Expected: populated upgrades from each released schema with row/count/reference comparison; or a formal descope recorded as an open release blocker.
* Minimal fix: obtain an old APK/database/export, or explicitly descope F10 from Phase 4 and keep it as a release blocker. Do not present synthetic contracts as historical compatibility.

### P4-04 / P4-05 - Index and FK gaps (MEDIUM)
* Affected: `app_drift_database.dart:48-54, 74-84, 99-108, 127-132` (index getters); migration report lines 73-87.
* Evidence: independent query confirms zero `idx_*`; `PRAGMA foreign_keys` = 0. Application code compensates for task deletion; other paths do not.
* Minimal fix: a separate, provenance-reviewed index/FK migration with populated-data tests, or delete the declarations and document scans. Do not fold into Phase 4 without migration acceptance.

### P4-06 / P4-07 / P4-08 / P4-09 - Bounded issues
* P4-06: request `POST_NOTIFICATIONS` contextually when the first reminder is saved; keep startup clean. Verify on API 33+ with a fresh install.
* P4-07: align Notification Center with the unbounded scheduling policy; add missed-reminder visibility if the product wants it.
* P4-08: preserve `fired` history on later syncs; compact or archive canceled rows.
* P4-09: remove the ignored parameter or make the horizon real; update call sites.

---

## K. Required corrections

1. Commit or discard the uncommitted native artifacts and modified `test/responsive_routes_test.dart`; a review cannot accept files outside the commit.
2. Produce a committed native acceptance run (T01-T20) with actual delivery, reboot, permission-denied/regranted, exact/inexact and locked-note lock-screen observations; or explicitly narrow Phase 4 acceptance and keep native gates open.
3. Fix P4-01 with an optimistic concurrency or merge rule and add the regression to the ordinary suite.
4. Fix P4-02 by moving platform I/O outside the workspace lease; add the lease test to the ordinary suite.
5. Resolve F10 acceptance: authentic historical fixtures or formal descope; schedule index/FK work separately with its own migration evidence.
6. Add a contextual notification-permission path; align Notification Center horizon; document the cross-resource stale-alert limitation.
7. Reconcile Phase 3 native status statements between the Phase 3 and Phase 4 reports.
8. Separate mass formatting from functional commits in future phases.

---

## L. Unverified claims

| Claim | Status |
|---|---|
| Phase 4 task/reminder/migration gates PASS | **NOT ACCEPTED** - the implementation report itself says IN PROGRESS and claims no native PASS. |
| Phase 3 native recovery passed on API 35 (Phase 4 report line 3) | **CONTRADICTED/NOT EVIDENCED** - committed Phase 3 report states checkpoint 3.5 and the P0 Android gate remain NOT VERIFIED; no Phase 3 native evidence is committed in Phase 4. |
| Native T01-T20 pass | **NOT VERIFIED** - no committed PASS; uncommitted evidence records two failed runs. |
| Reboot, Doze, OEM, clock-change delivery | **NOT VERIFIED** - correctly not guaranteed, but also not tested. |
| Historical Drift v1/v2 compatibility | **NOT VERIFIED** - synthetic only; the implementation report agrees. |
| Physical device behaviour | **NOT VERIFIED**. |

---

## M. Final independent verdict

**CHANGES REQUIRED.**

The committed Phase 4 checkpoints (4.0-4.4) contain genuine, well-tested improvements: F06 identity-preserving transactional saves, F07 durable reminder transitions and deletion, F08 retryable initialization/serialized reconciliation/generic payloads, and honest F10 provenance reporting. The full host suite passes (182/182) and the source analyzer is clean.

Acceptance is nevertheless blocked by:

* a reproducible completion/reminder integrity defect (P4-01);
* a reproducible workspace-wide blocking design defect (P4-02);
* the unmet historical-migration gate and confirmed index/FK gaps (P4-03/P4-04/P4-05);
* an unexecuted independent native matrix, with no committed native PASS (P4-13);
* an IN PROGRESS phase and a dirty worktree that is not part of the reviewed commit (P4-11/P4-12).

**Readiness for Phase 5:** NOT READY. Phase 4 is incomplete by its own report; the native gate, P4-01 and P4-02 must close first. The privacy regression area is clean.

---

### Review evidence index

* `docs/reviews/evidence/phase4/review_phase4_findings_test.dart` (6 tests: F06 scenario/empty, F07 rapid reschedule/completion, P4-01 reproduction, F10 facts)
* `docs/reviews/evidence/phase4/review_phase4_f07_f08_test.dart` (5 tests: long horizon, permission denial/regrant, deletion, cancel failure, bulk)
* `docs/reviews/evidence/phase4/review_phase4_lease_test.dart` (1 test: P4-02 lease reproduction)
* Worktree: `A:\dm-review-phase4` (detached at `ca52883`)
* Commands and results recorded in section B and in the individual test descriptions above.
