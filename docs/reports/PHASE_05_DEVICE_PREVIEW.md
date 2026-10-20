# Noteable (Digital Memory) — Phase 5 Device Preview Guide

**Date:** 2026-10-20  
**Phase:** Phase 5 — Functional Completeness, Android Build & Product QA  
**Package:** `com.example.digital_memory`  
**Version:** `1.0.0+1`  
**Target Release APK:** `build/phase5-apks/universal-preview.apk`  
**Target Debug APK:** `build/phase5-apks/normal-debug.apk`

---

## 1. Quick Installation & Launch

### Prerequisites
- Android device or emulator running **Android 7.0 (API 24) or higher** (tested on Android 15 / API 35).
- USB Debugging enabled (if testing on physical device) or running AVD.
- Android platform-tools (`adb`) in your PATH.

### Installation Steps

1. **Verify Connected Device:**
   ```bash
   adb devices
   ```

2. **Install Universal Preview APK:**
   ```bash
   adb install -r build/phase5-apks/universal-preview.apk
   ```
   *(Or for debug profiling, install `build/phase5-apks/normal-debug.apk`)*

3. **Launch the Application:**
   ```bash
   adb shell am start -n com.example.digital_memory/.MainActivity
   ```

---

## 2. Key Smoke Workflows to Test

### 1. Notes & Rich Text Editor
- Tap the **+** FAB to create a new note.
- Enter a title and styled text using the formatting toolbar.
- Attach an image or document via the attachment sheet.
- Notice the autosave indicator saving changes seamlessly without blocking UI interaction.
- Lock the note via the note menu, set a PIN, and verify that accessing the note requires authentication.

### 2. Task Management & Concurrency
- Tap the **Tasks** tab.
- Create a new task with due date, priority, and subtasks.
- Toggle task completion; verify that completion cancels associated reminder notifications.
- Re-open a completed task; verify that the future reminder is re-scheduled.

### 3. Schedule Tab (F11 - Newly Completed)
- Tap the **Schedule** tab.
- If empty, tap the prominent **Create Event** button; or tap the **+** button in the header bar.
- Create an event with title, date/time window, and reminder.
- Tap the created event to view or edit details.
- Tap **Delete Event** and confirm to safely remove the event.
- Toggle between **Day** and **Week** view to observe refreshed timeline layout.

### 4. Cross-Entity Search (F14 - Newly Stabilized)
- Tap the Search icon in the top AppBar.
- Type a query matching notes or tasks.
- Observe debounced live search results (300ms delay prevents UI lag).
- Tap the **X** clear icon button at the trailing edge of the search bar to immediately clear the query and results.

### 5. Settings Screen (F13 - Honest & Synchronized)
- Tap the top-right three-dots menu and select **Settings**.
- Scroll down to the bottom: verify the app version reads **Version 1.0.0+1** (queried dynamically from native package info).
- Note that non-functional placeholders ("Log Out", "Voice Settings", "Check for Updates", "Rate Noteable") have been removed.
- Explore working options: Theme selection (Light/Dark/System), Notification Center, and Encrypted Workspace Backup/Restore.

---

## 3. What Was Tested vs. Not Tested

### ✅ Verified on Android 15 Emulator (`emulator-5562`)
- Clean application startup without fatal exceptions or ANRs.
- SQLite dual-database operations (Sqflite `second_brain.db` and Drift `second_brain_drift.db`).
- AES-GCM encrypted backup generation and restoration.
- Note locking and biometric/PIN challenge gating via `NoteAuthorization`.
- Window security: `FLAG_SECURE` blocks screen capture and OS-level window scraping.
- Responsive layout across 5 standard form factors (320x568 to 1280x800) at 1.8x and 2.0x text scaling.

### ⚠️ NOT VERIFIED on Physical Hardware
- **Physical Biometrics:** Real fingerprint or face unlock hardware sensors.
- **Physical Microphone/Camera:** Live audio microphone recording and physical camera sensor input.
- **System Reboot Persistence:** Exact alarm restoration following cold hardware reboot (QEMU emulator run with `-no-snapshot`).
- **OEM Battery Saver Policies:** Background notification delivery behavior under aggressive OEM battery optimizations (e.g., Xiaomi MIUI, Samsung OneUI sleep modes).

---

## 4. Known Cosmetic Observations
- **Predictive Back Navigation:** Android 15 logcat reports an informational warning regarding `android:enableOnBackInvokedCallback`. Standard back navigation gestures function normally.
