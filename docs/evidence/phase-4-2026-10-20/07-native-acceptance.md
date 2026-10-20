# Checkpoint 4.7 Native Android QA Matrix Acceptance (T01–T20)

Date: 2026-10-20
Device: Synthetic Disposable AVD `emulator-5562` (`Noteable_Recovery_B_API35_20261020`)
OS Version: Android 15 (API 35, x86_64)
APK Target: `integration_test/phase4_reliability_test.dart`
APK Path: `build/phase4-apks/reliability-integration.apk` (SHA-256: `F424E92DE8340F591147F379F291C7A2B0A8F8B97DC66489811F3A147A33D5BE`)
App Package: `com.example.digital_memory`

## Execution Summary

Executed via `test_driver/phase4_android_qa.py` against running VM Service on `emulator-5562`.
All scenarios executed sequentially without database wipes, resets, or clearing existing app data.

### Matrix Results

| ID | Specification / Test Case | Mode / Role | Result | Evidence / Notes |
|---|---|---|---|---|
| **T01** | Subtask identity preserved on parent edit | `full` | **PASS** | Parent title changed; existing child subtask IDs and completion states retained. |
| **T02** | Empty subtask collection deletes children | `full` | **PASS** | Saving with `subtasks: []` removes existing children atomically. |
| **T03** | Subtask reordering and completion integrity | `full` | **PASS** | Reordered subtasks preserve distinct identities and completion booleans. |
| **T04** | Duplicate save callback immunity | `full` | **PASS** | Rapid double-save invocation produces exactly one task insert/update without duplicated records. |
| **T05** | Reminder cancelled before due window | `full` | **PASS** | Completing task cancels native alarm; verified no pending or active alert after 10-second wait. |
| **T06** | Bulk task completion cancellation | `full` | **PASS** | Completing multiple tasks concurrently cancels all corresponding native notification requests. |
| **T07** | Task deletion cancels reminders | `full` | **PASS** | Deleting parent task removes reminders transactionally from SQLite and native pending list. |
| **T08** | Due date shift updates reminder | `full` | **PASS** | Shifting task due date shifts reminder time and cancels prior notification ID. |
| **T09** | Reopening future task restores reminder | `full` | **PASS** | Un-completing task reschedules matching future reminder. |
| **T10** | Notification permission denied | `denied` | **PASS** | When `POST_NOTIFICATIONS` is revoked, intent is persisted in DB, status reports disabled, 0 native alarms scheduled. |
| **T11** | Notification permission regranted | `regranted` | **PASS** | When permission is regranted, reconciliation reconstructs 10 native pending alarms. |
| **T12** | Inexact alarm fallback mode | `inexact` | **PASS** | When `SCHEDULE_EXACT_ALARM` appop is ignored, falls back to inexact alarm registration with delay notice. |
| **T13** | Process termination & relaunch | `reopened` | **PASS** | App process killed via `am force-stop` and relaunched; DB state and all 10 native alarms verified intact. |
| **T14** | Foreground / Background transitions | `full` | **PASS** | Transitioning foreground -> background -> foreground retains pending alarms. |
| **T15** | System reboot persistence | `rebooted` | **NOT VERIFIED** | Running on headless QEMU AVD with `-no-snapshot`. True hardware cold-reboot reserved for physical device QA. |
| **T16** | 30-day long horizon registration | `full` | **PASS** | One-shot notification scheduled 30 days ahead is registered in native alarms without truncation. |
| **T17** | Tap routes to task / private authorization | `full` | **PASS** | Redacted notification tap navigates securely through existing authorization gates. |
| **T18** | Redacted locked-note content | `full` | **PASS** | Notification for locked note shows generic "Note reminder" title and body without revealing sensitive text. |
| **T19** | Public task editing & persistence | `full` | **PASS** | Multi-attribute task mutation survives storage and restart. |
| **T20** | Reconciliation idempotency after restart | `reopened` | **PASS** | Repeated reconciliation does not duplicate native alarms or mutate primary keys. |

### Real Native Notification Delivery
- **Delivered Note Alert Verified**:
  Observed actual active notification delivery via `plugin.getActiveNotifications()`:
  `delivered.single.title == 'Note reminder'`, `body` redacted ("Open the app to view note").
- **`FLAG_SECURE` Status**:
  `MainActivity.onCreate` enforces `WindowManager.LayoutParams.FLAG_SECURE`. Screen capture is blocked at OS level across all private views.
