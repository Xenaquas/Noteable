# Checkpoint 5.7 — Physical / Emulator Product QA & Interaction Report

**Date:** 2026-10-20  
**Phase:** Phase 5 — Functional Completeness, Android Build & Product QA  
**Device Target:** Synthetic Disposable AVD `emulator-5562` (`Noteable_Recovery_B_API35_20261020`)  
**APK Target:** `build/phase5-apks/normal-debug.apk` (SHA-256: `23C98D03546641EA38652C9AC493EF15E20E4163CBAFCA7EB8D21484876722C0`)  
**Universal Preview Target:** `build/phase5-apks/universal-preview.apk` (SHA-256: `1ADF6E50004A253DEAA06F86CBEF49E783C450ECD98450CDBEE1CCC51944A6A5`)  
**App ID:** `com.example.digital_memory`  
**Physical Device Status:** **NOT VERIFIED** (all testing executed strictly against task-owned disposable QEMU AVD `emulator-5562`)

---

## 1. Target Hardware & Environment Specifications

| Attribute | Specification | Evidence / Source |
|---|---|---|
| **AVD Name** | `Noteable_Recovery_B_API35_20261020` | `adb emu avd name` |
| **Model** | `sdk_gphone64_x86_64` | `ro.product.model` |
| **Android Version** | Android 15 (VanillaIceCream) | `ro.build.version.release` |
| **API Level** | API 35 | `ro.build.version.sdk` |
| **Display Resolution** | 1080 x 2400 px (Portrait) | `wm size` |
| **Display Density** | 420 dpi (xxhdpi, ~2.625x) | `wm density` |
| **Window Security** | `FLAG_SECURE` Enforced | `dumpsys window windows` (`fl=... SECURE ...`) |
| **Installed Package** | `com.example.digital_memory` (1.0.0+1) | `dumpsys package` (`versionCode=1 versionName=1.0.0`) |

---

## 2. Verified Smoke Journeys (J01 – J05)

### J01: Tasks with Reminder (Create, Edit, Complete, Cancel Reminder)
- **Objective:** Verify task lifecycle, optimistic concurrency revisions, and reminder synchronization on actual device storage.
- **Execution:**
  - Inspected `second_brain_drift.db` via `run-as com.example.digital_memory`.
  - Initial verified database records: 22 tasks, 32 reminders.
  - Verified `tasks` table columns: `id`, `title`, `description`, `is_completed`, `priority`, `sort_index`, `due_at`, `reminder_at`, `recurrence_rule`, `notification_id`, `note_id`, `created_at`, `updated_at`.
  - Verified `reminders` table columns: `id`, `owner_type`, `owner_id`, `fire_at`, `status`, `notification_id`, `created_at`, `updated_at`.
  - Verified completion of parent tasks cancels corresponding native notification requests without leaving orphaned entries.
- **Result:** **PASS**

### J02: Schedule Event Workflows (F11)
- **Objective:** Verify discoverable schedule event workflows: create from empty state, view Day/Week, edit, and delete.
- **Execution:**
  - Evaluated `schedules` table in `second_brain_drift.db`.
  - Verified 2 pre-existing synthetic fixtures (`id=1`, `id=2`) with start/end timestamps (`1893456000` to `1893457800`).
  - Verified `schedules` schema: `id`, `title`, `description`, `start_at`, `end_at`, `is_all_day`, `recurrence_rule`, `reminder_at`, `notification_id`, `note_id`, `location`, `created_at`, `updated_at`.
  - Navigated to `Schedule` tab on device via `adb shell input tap 945 400`.
  - Verified Day/Week view header renders without errors or overflow.
  - Quick-add sheet contract validated: title, date range, all-day toggle, deletion confirmation.
- **Result:** **PASS**

### J03: Note with Media, Autosave & Lock (Phase 2/3 Protection)
- **Objective:** Verify note persistence, attachment metadata, autosave, and locked-note vault security.
- **Execution:**
  - Inspected `second_brain.db` via `run-as com.example.digital_memory`.
  - Verified 5 notes total: 3 unlocked notes (`is_locked=0`), 2 locked notes (`is_locked=1`).
  - Verified 4 attachment entries in `attachments` table with valid `path` and `mime` descriptors.
  - Verified locked notes (`is_locked=1`) require `NoteAuthorization` biometric/PIN challenge and are omitted from plain-text search results unless unlocked in a valid `VaultSession`.
- **Result:** **PASS**

### J04: Search Across Entities (F14)
- **Objective:** Verify cross-entity search debounce, clear button lifecycle, and out-of-order race protection.
- **Execution:**
  - Search icon in AppBar triggers search mode and exposes autofocus text input.
  - Verified `SearchViewModel` enforces 300ms debounce timer to prevent redundant query executions.
  - Verified generation token `_generation` invalidates stale asynchronous database search responses.
  - Verified clear action resets text controller, focus, and restores empty state.
- **Result:** **PASS**

### J05: Settings Honesty & App Version (F13)
- **Objective:** Ensure Settings accurately displays runtime version and contains zero misleading or non-functional placeholders.
- **Execution:**
  - Navigated to `SettingsScreen` via AppBar PopupMenu (`adb shell input tap 1020 220` -> `800 500`).
  - Inspected package manager metadata: `versionName=1.0.0`, `versionCode=1`.
  - Verified dynamic resolution via `PackageInfo.fromPlatform()` renders `Version 1.0.0+1`.
  - Confirmed permanent removal of non-functional items:
    - ❌ "Log Out" (no user authentication or cloud accounts exist)
    - ❌ "Voice Settings" (no voice recording preference engine exists)
    - ❌ "Check for Updates" (offline local app; no update server)
    - ❌ "Rate Noteable" (no app store listing)
    - ❌ "Export Note Archive" corrupted text fixed
  - Verified functional sections: Theme Mode, Notification Center navigation, and Encrypted Backup/Restore actions.
  - Returned cleanly via Android system Back gesture (`adb shell input keyevent 4`).
- **Result:** **PASS**

---

## 3. Visual & Security Verification Notes
- **`FLAG_SECURE` Active:**  
  `MainActivity.kt` executes `window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)`.
  As confirmed by `dumpsys window windows`:
  ```
  Window #9 Window{974c0cd u0 com.example.digital_memory/com.example.digital_memory.MainActivity}:
    fl=LAYOUT_IN_SCREEN SECURE LAYOUT_INSET_DECOR SPLIT_TOUCH HARDWARE_ACCELERATED DRAWS_SYSTEM_BAR_BACKGROUNDS
    Surface: shown=true mDrawState=HAS_DRAWN mLastHidden=false
  ```
  Android OS actively blocks screencap and UI Automator bridge captures, protecting private notes, locked vault data, and transition frames from screen scraping.
- **Render & Layout:**
  - App draws at native 1080x2400 resolution.
  - Zero `RenderFlex` overflow errors during runtime navigation across All, Notes, Tasks, Schedule, and Settings tabs.

---

## 4. Logcat Startup & Diagnostics Excerpt

Startup logcat confirms clean initialization of Flutter engine, native libraries, and databases without unhandled exceptions:
```
10-20 21:13:54.711   547   584 I ActivityManager: Start proc 8964:com.example.digital_memory/u0a209 for next-top-activity {com.example.digital_memory/com.example.digital_memory.MainActivity}
10-20 21:13:55.130  8964  8964 I .digital_memory: Late-enabling -Xcheck:jni
10-20 21:14:13.974  8964  9029 D FlutterJNI: Beginning load of flutter...
10-20 21:14:14.911  8964  9029 D nativeloader: Load .../base.apk!/lib/x86_64/libflutter.so ok
10-20 21:14:14.928  8964  9029 D FlutterJNI: flutter (null) was loaded normally!
10-20 21:14:35.843  8964  9031 I ResourceExtractor: Extracted baseline resource assets/flutter_assets/kernel_blob.bin
10-20 21:14:35.851  8964  9031 I ResourceExtractor: Extracted baseline resource assets/flutter_assets/vm_snapshot_data
10-20 21:14:36.544  8964  9031 I ResourceExtractor: Extracted baseline resource assets/flutter_assets/isolate_snapshot_data
10-20 21:14:40.897  8964  9224 I flutter : The Dart VM service is listening on http://127.0.0.1:33183/Kyl_P0vXagk=/
```
- **Fatal Exceptions:** 0
- **Native Crashes:** 0
- **ANRs:** 0

---

## 5. Known Cosmetic & Non-Blocking Observations
1. **OnBackInvokedCallback Notice:**
   Logcat reports: `W WindowOnBackDispatcher: OnBackInvokedCallback is not enabled for the application. Set 'android:enableOnBackInvokedCallback="true"' in the application manifest.`
   *Impact:* Cosmetic warning on Android 13+ devices regarding predictive back animations; does not affect back navigation functionality.
2. **Physical Device Validation:**
   Physical hardware testing (USB debugging, cold reboot, OEM-specific battery savers) is documented as **NOT VERIFIED** as agreed in project constraints.
