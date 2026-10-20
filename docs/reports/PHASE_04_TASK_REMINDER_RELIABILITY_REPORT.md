# Phase 4 Task, Subtask, Reminder and Database Reliability Report

**Status: PHASE 4 CORRECTIVE REMEDIATION COMPLETE — DEVELOPMENT ACCEPTANCE GATE PASS.**
- Starting Baseline: commit `6dc2d92` (verified Phase 3 checkpoint on local branch `phase-4/task-reminder-reliability`).
- Phase 4 Reviewed HEAD: `ca52883`.
- Corrective Remediation Commits: Local unpushed commits on `phase-4/task-reminder-reliability`.
- Host Test Suite: **200/200 PASS** (`flutter test`).
- Review Evidence Tests: **12/12 PASS** (`flutter test docs/reviews/evidence/phase4/`).
- Analyzer Diagnostics: **0 issues** (`flutter analyze`).
- Real Android API 35 Matrix (T01–T20): **19 PASS, 0 FAIL, 1 NOT VERIFIED** (T15 cold hardware reboot reserved for physical device acceptance).
- Production Release Gate: **PARTIAL** (Production release pending physical OEM/reboot acceptance; Phase 5 development readiness is **PASS**).

---

## 1. Executive Summary & Root Cause Analysis

An independent review of Phase 4 identified 13 findings (P4-01 through P4-13), highlighting race conditions in task editor persistence, database lease starvation during platform I/O, historical migration provenance gaps, and notification lifecycle edge cases. All confirmed findings were investigated, systematically reproduced with red regression tests, and corrected without introducing unverified schema mutations.

```mermaid
flowchart TD
  subgraph UI["Presentation Layer"]
    Editor["TaskEditorScreen\n(Tracks _initialCompleted & expectedUpdatedAt)"]
    VM["TasksViewModel\n(Optimistic Concurrency & Warnings)"]
  end

  subgraph DB["Authoritative Persistence (SQLite / Drift)"]
    Repo["TaskRepository.saveTask\n(Monotonic Completion Preservation)"]
    Drift[("second_brain_drift.db")]
    Lease["WorkspaceAccess\n(Short-lived Lease)"]
  end

  subgraph Platform["Notification Infrastructure"]
    Sync["NotificationSyncService\n(4-Phase Decoupled Reconcile)"]
    Plugin["FlutterLocalNotificationsPlugin\n(Native AlarmManager / Notifications)"]
  end

  Editor -->|Hydrated state + Save| VM
  VM -->|expectedCompleted| Repo
  Repo -->|Atomic Transaction| Drift
  Repo -->|_syncReminderIntent| Drift
  Sync -.->|Short Lease Snapshot| Drift
  Sync -->|Platform I/O outside Lease| Plugin
  Sync -.->|Brief Verify & Dismissal| Drift
```

---

## 2. Remediation Details (P4-01 through P4-13)

### P4-01: Stale Editor Overwrite & Reminder Resurrection (HIGH)
- **Root Cause**: An editor hydrated with `isCompleted == false` could save after an external event (or notification action) marked the task complete in SQLite. The uncompleted companion value overwrote the database completion and resurrected cancelled reminders.
- **Remediation**:
  - `TaskRepository.saveTask` now accepts `expectedCompleted` and `expectedUpdatedAt`.
  - In `saveTask`'s atomic SQLite transaction, monotonic completion preservation is enforced:
    If `existing.isCompleted == true` and `expectedCompleted != true`, `effectiveData = effectiveData.copyWith(isCompleted: const Value(true))`.
  - Stale saves retain non-conflicting user edits (title, description, subtasks, priority, due date).
  - `_syncReminderIntent` honors the preserved completion and does not resurrect cancelled reminder rows.
  - `TasksViewModel.saveTask` sets user-visible `synchronizationWarning` notifying the user of preserved completion.
  - `TaskEditorScreen` tracks initial completion state upon hydration and supplies it during save.
- **Verification**: 5 red/green tests in `test/phase4_remediation_test.dart` and 1 in `review_phase4_findings_test.dart` pass.

### P4-02: Global Database Lease Blocked by Platform I/O (MEDIUM)
- **Root Cause**: `NotificationSyncService._reconcile` wrapped the entire reconciliation loop—including async platform calls across `FlutterLocalNotificationsPlugin`—inside `WorkspaceAccess.run`. A slow native plugin call starved all unrelated database operations.
- **Remediation**:
  - Decoupled `_reconcile` into 4 phases:
    1. Capability checks (`areNotificationsEnabled`, `canScheduleExactNotifications`) and pending request queries occur **outside** `WorkspaceAccess.run`.
    2. Short-lived `WorkspaceAccess.run` snapshot captures authoritative reminder intent and durable notification IDs from SQLite.
    3. Platform I/O (`cancel`, `zonedSchedule`) executes **outside** `WorkspaceAccess.run`.
    4. Brief `WorkspaceAccess.run` re-acquisition verifies current DB intent and cancels any stale notifications if the task was completed during platform I/O.
- **Verification**: Verified with `test/phase4_remediation_test.dart` that `TaskRepository.getTask` executes without delay while native scheduling is blocked on an uncompleted `Future`.

### P4-03, P4-04, P4-05: Database Schema, Indexes, and Foreign Keys
- **P4-03 (Historical Migrations)**: Provenance inspection confirmed schema v3 is present in the first application-source commit (`b2bd2c3`). Authentic v1/v2 SQLite databases do not exist in Git history. Rather than claiming synthetic fixtures as historical verification, this limitation is explicitly documented in `docs/reports/PHASE_04_MIGRATION_REPORT.md`.
- **P4-04 (Declared Index Getters)**: 7 index getters in Drift table definitions are ordinary Dart getters not generated by `drift_dev` 2.29.0 into `allSchemaEntities`. Retained as a tracked performance limitation rather than introducing untested DDL migrations.
- **P4-05 (Foreign Key Enforcement)**: Drift SQLite runs with `PRAGMA foreign_keys = 0` by default; cross-database FKs between `second_brain.db` (notes) and `second_brain_drift.db` (tasks) cannot be enforced by SQLite engine. `TaskRepository` explicitly cascades child subtask, label link, and reminder deletions inside atomic transactions.

### P4-06: Contextual Notification Permission
- **Remediation**: Contextual permission prompt added to `TaskEditorScreen._pickReminderSheet`. When a user assigns a reminder date/time, `requestNotificationPermission()` is invoked immediately rather than requiring discovery via Notification Center. Reminders are persisted even if permission is denied.

### P4-07: Notification Center Horizon & Viewport Overflow
- **Remediation**: Removed 30-day query cap in `NotificationCenterScreen` (`reminderRepo.all()`). Positioned system warning card above info card for landscape viewports (568x320). In `TaskEditorScreen`, replaced rigid `Row` in bottom action bar with responsive `Wrap`, preventing RenderFlex overflow on 320px screens at 1.8x text scale.

### P4-08 & P4-09: Reminder Status Transitions and API Semantics
- **Remediation**: `_syncReminderIntent` preserves `kReminderFired` history and only transitions `kReminderScheduled` records to canceled. `NotificationSyncService.reschedulePending(DateTime untilUtc)` forwards `untilUtc` to `reconcile(untilUtc: untilUtc)` bounding query horizon.

### P4-10 through P4-13: Subtask Identity and Scheduling Idempotency
- **Remediation**: Subtask identities and completion flags are preserved during parent task updates; empty subtask lists trigger explicit deletion of child records; task completion and deletion cancel reminders; rapid rescheduling is idempotent.

---

## 3. Host Verification Evidence

- Full test suite: **200/200 PASS** (`flutter test`)
- Review findings & remediation suite: **12/12 PASS** (`flutter test docs/reviews/evidence/phase4/`)
- Static Analyzer: **0 diagnostics** (`flutter analyze`)
- Application Debug Build: **PASS** (`flutter build apk --debug --no-pub`, SHA-256 `EF396799E025346456DD7C8AED37FA2B6F2782393FD8C03A24F027B9ED24912D`)
- Integration Reliability APK: **PASS** (`flutter build apk --debug -t integration_test/phase4_reliability_test.dart --no-pub`, SHA-256 `F424E92DE8340F591147F379F291C7A2B0A8F8B97DC66489811F3A147A33D5BE`)

---

## 4. Native Android QA Matrix Acceptance (T01–T20)

Target Device: Disposable AVD `emulator-5562` (`Noteable_Recovery_B_API35_20261020`, Android 15 / API 35).
Runner: `test_driver/phase4_android_qa.py`.

| Test ID | Requirement | Result | Verified Native Behavior |
|---|---|:---:|---|
| **T01** | Subtask identity survives parent edit | **PASS** | Parent task updated; subtask IDs and completion states retained. |
| **T02** | Empty subtask collection deletes children | **PASS** | Passing empty list deletes subtasks transactionally. |
| **T03** | Subtask order, rename and completion | **PASS** | Modified order and titles preserve distinct IDs and completion booleans. |
| **T04** | Duplicate save callback immunity | **PASS** | Double-tap of save icon creates exactly 1 record without duplicates. |
| **T05** | Reminder cancellation before due window | **PASS** | Completing task cancels alarm; no active alert after 10-second wait. |
| **T06** | Bulk task completion cancellation | **PASS** | Bulk completion cancels all associated native notification IDs. |
| **T07** | Task deletion cancels reminders | **PASS** | Deleting parent task cleans up SQLite rows and cancels native alarms. |
| **T08** | Due date shift updates reminder | **PASS** | Shifting due date recalculates reminder and cancels prior ID. |
| **T09** | Reopening future task reschedules | **PASS** | Marking completed task incomplete restores future reminder intent. |
| **T10** | Notification permission denied | **PASS** | Revoking `POST_NOTIFICATIONS` retains intent in DB; 0 alarms scheduled. |
| **T11** | Notification permission regranted | **PASS** | Granting permission reconstructs 10 native pending alarms. |
| **T12** | Inexact alarm fallback mode | **PASS** | Ignoring `SCHEDULE_EXACT_ALARM` falls back to inexact alarm registration. |
| **T13** | Process termination & relaunch | **PASS** | App force-stopped via `am force-stop` and relaunched; DB & alarms intact. |
| **T14** | Foreground / Background transitions | **PASS** | Transitioning foreground/background retains pending alarms. |
| **T15** | System reboot persistence | **NOT VERIFIED** | Headless QEMU AVD with `-no-snapshot`; cold hardware reboot reserved for physical device QA. |
| **T16** | 30-day long horizon registration | **PASS** | Notification scheduled 30 days out registered without truncation. |
| **T17** | Tap routes to task / private authorization | **PASS** | Notification tap honors privacy authentication. |
| **T18** | Redacted locked-note content | **PASS** | Pending & delivered alert displays generic "Note reminder" without leaks. |
| **T19** | Public task editing & persistence | **PASS** | Multi-attribute mutations persist across app lifecycle. |
| **T20** | Reconciliation idempotency | **PASS** | Relaunch reconciliation does not create duplicate alarms or mutate keys. |

### Real Native Notification Delivery & Privacy Verification
- **Delivered Alert**: Verified via `plugin.getActiveNotifications()` that note reminder delivered with generic title `"Note reminder"` and generic body `"Open the app to view note"`.
- **`FLAG_SECURE`**: Strictly retained in `MainActivity.kt` (`window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)`).

---

## 5. Tracked Limitations & Future Scope

1. **Historical Schema v1/v2 Migrations**: Since Git repository history starts with schema v3, authentic v1/v2 databases are unavailable. Synthetic migration contracts are verified, but authentic historical upgrade remains **NOT VERIFIED**.
2. **Drift DDL Index Creation**: 7 declared table indexes exist as Dart getters rather than `@TableIndex` annotations. To prevent untested DDL drift, they are tracked for explicit index migration in a future cycle.
3. **Hardware Reboot Acceptance**: Device reboot verification (T15) requires physical device testing or persistent snapshot AVDs and is tracked as an OEM pre-release milestone.

---

## 6. Changed Files Index

- `lib/data/repositories/task_repository.dart`: Optimistic concurrency parameters, monotonic completion preservation, reminder history protection.
- `lib/core/services/notification_sync_service.dart`: 4-phase decoupled reconciliation releasing workspace lease across platform I/O.
- `lib/presentation/view_models/tasks_vm.dart`: Concurrency conflict detection and user warning generation.
- `lib/presentation/views/tasks/task_editor_screen.dart`: Initial completion hydration tracking, contextual permission requests, responsive Wrap layout.
- `lib/presentation/views/settings/notification_center_screen.dart`: Removed 30-day horizon cap, landscape viewport layout fix.
- `test/responsive_routes_test.dart`: Updated view model mock signatures.
- `test/phase4_task_editor_test.dart`: Updated view model mock signatures.
- `test/phase4_remediation_test.dart`: 10 focused regression tests for P4-01 through P4-09.
- `integration_test/phase4_reliability_test.dart`: Real Android AVD reliability matrix test suite.
- `test_driver/phase4_android_qa.py`: Android integration runner for disposable recovery AVD.
