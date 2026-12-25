# Phase 04B — Reliable Reminders, Tasks & Schedule Native Verification Manifest

**Base RC Candidate:** `integration/nh-rc-combined-2026-12-25` @ `97f90acb76b211cea720b36b380edd807cc729e4 (ported from original frozen commit on 4e8bfa0)`  
**Feature Branch:** `integration/nh-phase06r-consolidated-2026-12-25` (orig: `fix/nh-native-reminder-reliability` @ `80e31ab`)  
**Release Gate Status:** **NO-GO** (host regression tests pass; native Android sequential role passes below must be executed by Antigravity on an Android device/AVD before native reminder reliability can be marked PASS).

---

## 1. Honest Evidence Distinction & Android/OEM Limitations

1. **Host Tests vs. Native Android Delivery:**
   - Host tests (`test/phase04b_reminder_reliability_acceptance_test.dart`, `test/phase4_notification_test.dart`, `test/in_app_reminder_privacy_test.dart`, `test/schedule_lifecycle_and_reminder_sync_test.dart`, `test/phase5_schedule_test.dart`) prove Drift persistence, `NotificationSyncService` reconciliation logic, payload redaction, inexact/exact mode switching, and `InAppReminderHost` snooze deduplication against a test plugin double.
   - Host tests **do not** prove Android `AlarmManager` wakeup, `ScheduledNotificationBootReceiver` `BOOT_COMPLETED` execution, or OS notification shade delivery.
2. **Scheduled Alarm Evidence vs. Delivered Notification:**
   - Pending OS entries (`pendingNotificationRequests()` / `adb shell dumpsys alarm`) prove **scheduled alarm registration**, not **delivered notification**.
   - Delivered notification evidence requires observing an active notification (`getActiveNotifications()` / `adb shell dumpsys notification --noredact` with sanitized logs proving redacted OS text `'Note reminder'` / `'Event reminder'` / `'Reminder'` + `'A reminder is due. Open the app to view it.'`).
3. **Android & OEM Scheduling Constraints (No Over-Promising):**
   - Android 12+ gates `SCHEDULE_EXACT_ALARM`; when unavailable, NoteHaven falls back to `AndroidScheduleMode.inexactAllowWhileIdle` and displays an honest delay notice (`Exact alarms are unavailable. Android may delay reminders using supported inexact scheduling.`).
   - Android Doze mode, App Standby Buckets, battery optimization, and OEM background killers (e.g., Xiaomi/MIUI, Samsung, OnePlus, Vivo/Oppo) may defer inexact or background reminders or suppress post-reboot receivers until the user exempts the app or opens it. NoteHaven does not abuse permissions or claim hard real-time precision under OEM restrictions.
   - When `POST_NOTIFICATIONS` is denied, NoteHaven cancels pending `v2:` OS notifications, shows an honest disabled notice, and limits in-app fallback alerts (`InAppReminderHost`) to when the app is open in the foreground.

---

## 2. Defect Fixed in Phase 04B

- **`lib/presentation/widgets/in_app_reminder_host.dart` (`_snooze`):**
  - **Root cause:** Snoozing a `schedule` alert called `ScheduleRepository.upsertSchedule(..., reminderAtUtc: snoozeAt.toUtc())` (which atomically inserts a `reminders` row and calls `NotificationSyncService.reconcile()`) AND then called `_scheduleSnooze(...)` (which inserted a **second** `reminders` row and scheduled a **second** native OS notification). Rapid double-taps on **Snooze** were also unguarded.
  - **Fix:** Added a `_snoozing` re-entrancy guard and removed the redundant `_scheduleSnooze(...)` call for `alert.ownerType == 'schedule'` so snoozing persists and schedules exactly one redacted reminder.

---

## 3. Sequential Native Android Verification Commands (Antigravity / Disposable AVD)

Execute sequentially on a single disposable Android AVD (e.g., `emulator-5554`, `NoteHaven_E2E_20261205_Clean`, API 35) — **never concurrently**. Replace `<SERIAL>` with the live `adb devices` serial.

```powershell
$SERIAL = "emulator-5554"
$PKG = "com.xenaquas.notehaven"

# Role 1: full (POST_NOTIFICATIONS granted + SCHEDULE_EXACT_ALARM allowed)
adb -s $SERIAL shell "run-as $PKG sh -c 'mkdir -p app_flutter && printf recovered > app_flutter/phase3-qa.role && printf full > app_flutter/phase3-phasefour.role'"
adb -s $SERIAL shell pm grant $PKG android.permission.POST_NOTIFICATIONS
adb -s $SERIAL shell appops set $PKG SCHEDULE_EXACT_ALARM allow
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL

# Capture scheduled alarm + notification shade state (sanitized)
adb -s $SERIAL shell dumpsys alarm | Select-String $PKG
adb -s $SERIAL shell dumpsys notification | Select-String $PKG

# Role 2: denied (revoke POST_NOTIFICATIONS -> verify v2 pending cleared & honest UI notice)
adb -s $SERIAL shell pm revoke $PKG android.permission.POST_NOTIFICATIONS
adb -s $SERIAL shell "run-as $PKG sh -c 'printf denied > app_flutter/phase3-phasefour.role'"
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL

# Role 3: regranted (re-grant POST_NOTIFICATIONS -> verify pending restored without duplicates)
adb -s $SERIAL shell pm grant $PKG android.permission.POST_NOTIFICATIONS
adb -s $SERIAL shell "run-as $PKG sh -c 'printf regranted > app_flutter/phase3-phasefour.role'"
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL

# Role 4: inexact (deny SCHEDULE_EXACT_ALARM -> verify inexactAllowWhileIdle fallback & honest notice)
adb -s $SERIAL shell appops set $PKG SCHEDULE_EXACT_ALARM deny
adb -s $SERIAL shell "run-as $PKG sh -c 'printf inexact > app_flutter/phase3-phasefour.role'"
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL

# Restore exact alarm permission before reopened/rebooted passes
adb -s $SERIAL shell appops set $PKG SCHEDULE_EXACT_ALARM allow

# Role 5: reopened (force-stop + relaunch -> verify persisted identity & pending reconstruction)
adb -s $SERIAL shell am force-stop $PKG
adb -s $SERIAL shell "run-as $PKG sh -c 'printf reopened > app_flutter/phase3-phasefour.role'"
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL

# Role 6: rebooted (full emulator reboot -> wait for sys.boot_completed=1 -> verify recovery)
adb -s $SERIAL reboot
adb -s $SERIAL wait-for-device
# Wait until `adb -s $SERIAL shell getprop sys.boot_completed` returns 1, then:
adb -s $SERIAL shell "run-as $PKG sh -c 'printf rebooted > app_flutter/phase3-phasefour.role'"
flutter test --no-pub integration_test/phase4_reliability_test.dart -d $SERIAL
```

---

## 4. Native Evidence Matrix (To Be Populated by Antigravity)

| Role | Permission / OS State | Expected Verification | Alarm Evidence (`dumpsys alarm`) | Delivered Notification Evidence | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `full` | `POST_NOTIFICATIONS=grant`, `SCHEDULE_EXACT_ALARM=allow` | Create/edit/cancel/locked-note redaction + exact schedule | Pending Antigravity run | Pending Antigravity run | PENDING |
| `denied` | `POST_NOTIFICATIONS=revoke` | Pending `v2:` canceled; honest disabled notice | Pending Antigravity run | N/A (negative control) | PENDING |
| `regranted` | `POST_NOTIFICATIONS=grant` | Pending reminders restored once; zero duplicates | Pending Antigravity run | Pending Antigravity run | PENDING |
| `inexact` | `SCHEDULE_EXACT_ALARM=deny` | `inexactAllowWhileIdle` registered; honest delay notice | Pending Antigravity run | Pending Antigravity run | PENDING |
| `reopened` | `am force-stop` + relaunch | DB identity + pending state reconstructed | Pending Antigravity run | Pending Antigravity run | PENDING |
| `rebooted` | `adb reboot` + `BOOT_COMPLETED` | Post-reboot alarm recovery; zero catch-up spam | Pending Antigravity run | Pending Antigravity run | PENDING |
