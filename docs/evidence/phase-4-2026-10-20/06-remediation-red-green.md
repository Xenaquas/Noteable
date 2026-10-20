# Checkpoint 4.6 Remediation Verification & Red/Green Regression Evidence

Date: 2026-10-20
Target: Phase 4 Remediation of Independent Review Findings (P4-01 through P4-13)
Branch: `phase-4/task-reminder-reliability`

## 1. P4-01: Stale Editor Overwrite & Reminder Resurrection (HIGH)
- **Root Cause**:
  When a task is loaded in `TaskEditorScreen` in an uncompleted state (`isCompleted == false`), if an external view, notification action, or concurrent process marks the task complete in SQLite, saving the editor subsequently passed `isCompleted: false` in the companion, clobbering the completion state and resurrecting any previously canceled reminders.
- **Remediation**:
  1. `TaskRepository.saveTask` updated to accept `expectedCompleted` and `expectedUpdatedAt`.
  2. Inside the atomic database transaction, `isStaleCompletionOverwrite` is evaluated:
     If the persisted task is currently completed (`existing.isCompleted == true`) and the save attempts to set `isCompleted: false` without the user having loaded it as completed (`expectedCompleted != true`), the completion is monotonically preserved:
     `effectiveData = effectiveData.copyWith(isCompleted: const Value(true));`
  3. The editor save safely applies non-conflicting fields (title, description, priority, subtasks, due date).
  4. In `_syncReminderIntent`, cancelled reminder status is retained when the task remains completed, preventing reminder resurrection.
  5. `TasksViewModel.saveTask` detects the concurrent completion and sets user-facing `synchronizationWarning = 'Task was completed elsewhere. Your edits were saved and completion was preserved.'`.
  6. `TaskEditorScreen` tracks `_initialCompleted` on hydration and passes `expectedCompleted` and `expectedUpdatedAt` to `TasksViewModel.saveTask`.
- **Test Evidence**:
  - `test/phase4_remediation_test.dart`:
    - "P4-01: stale editor save preserves newer completion and does not resurrect reminder" (**PASS**)
    - "P4-01: editor loaded as completed can explicitly uncomplete a task" (**PASS**)
    - "P4-01: rapid competing saves have deterministic outcomes" (**PASS**)
    - "P4-01: failed conflict resolution leaves data unchanged" (**PASS**)
    - "P4-01: force-stop/relaunch preserves the final committed state" (**PASS**)
  - `docs/reviews/evidence/phase4/review_phase4_findings_test.dart`:
    - "REMEDIATION P4-01: a stale editor save preserves completion and resurrects the reminder (last-write-wins)" (**PASS**)

## 2. P4-02: Database Lease Held Across Platform I/O (MEDIUM)
- **Root Cause**:
  `NotificationSyncService._reconcile` acquired `WorkspaceAccess.run` and retained the global workspace lease while performing network/platform I/O across `FlutterLocalNotificationsPlugin` calls (`pendingNotificationRequests`, `cancel`, `zonedSchedule`, `getActiveNotifications`). A slow or stalled platform call consequently starved unrelated database reads/writes.
- **Remediation**:
  `_reconcile` restructured into 4 discrete phases:
  1. **Phase 1 (Pre-snapshot)**: Platform capability checks (`areNotificationsEnabled`, `canScheduleExactNotifications`) and `pendingNotificationRequests` queried outside `WorkspaceAccess.run`.
  2. **Phase 2 (Authoritative Snapshot)**: Short `WorkspaceAccess.run` lease captures pending/active reminder intentions and durable IDs from SQLite.
  3. **Phase 3 (Platform I/O)**: Native notification scheduling and cancellation executed without holding any database lease.
  4. **Phase 4 (Post-sync Reconciliation)**: Brief re-acquisition of `WorkspaceAccess.run` to verify current SQLite intent and dismiss stale or actively delivering notifications if intent changed during platform I/O.
- **Test Evidence**:
  - `test/phase4_remediation_test.dart`:
    - "P4-02: slow platform notification I/O does not block TaskRepository operations" (**PASS**; verified `TaskRepository.getTask` completes immediately while native scheduler is blocked on a controlled `Completer`).
  - `docs/reviews/evidence/phase4/review_phase4_lease_test.dart`:
    - 4 test scenarios passing.

## 3. P4-06: Contextual Notification Permission Request
- **Remediation**:
  `TaskEditorScreen._pickReminderSheet` invokes `requestNotificationPermission()` upon reminder selection. Reminders are not silently un-notified; if denied, user intent is still durably persisted in SQLite.

## 4. P4-07: Notification Center Horizon & Responsive Layout
- **Remediation**:
  `NotificationCenterScreen` uses `reminderRepo.all()` without an artificial 30-day cutoff, displaying all upcoming reminders. Permission card repositioned above info cards for short landscape viewports (568x320). `TaskEditorScreen` bottom bar converted from `Row` to responsive `Wrap` to eliminate RenderFlex overflow on narrow 320px screens with 1.8x text scaler.
- **Test Evidence**:
  - `test/responsive_routes_test.dart`: 28/28 responsive route tests PASS across all viewports and text scales.

## 5. P4-08 & P4-09: Status Transitions & API Semantics
- **Remediation**:
  `_syncReminderIntent` only transitions `kReminderScheduled` reminders to canceled; historical `kReminderFired` records are preserved intact. `NotificationSyncService.reschedulePending(DateTime untilUtc)` forwards `untilUtc` to `reconcile(untilUtc: untilUtc)` which bounds query horizon.
- **Test Evidence**:
  - `test/phase4_remediation_test.dart`:
    - "P4-08: sync reminder intent preserves kReminderFired history" (**PASS**)
    - "P4-09: reschedulePending passes untilUtc horizon to reconcile" (**PASS**)
