# Phase 3 Android device preview

20 October 2026. Packaging and verification ledger for the user's universal APK. This is a development preview, not an approved MVP or store release.

## Artifact

The Phase 3 checkpoint **debug universal APK** is `build/phase3-apks/Noteable-phase3-debug-universal.apk` (generated locally, not committed). Normal entrypoint `lib/main.dart`; integration-test APKs are separate.

| Identity | Verified value |
| --- | --- |
| Build | `flutter build apk --debug --no-pub`, PASS |
| Size | 222,031,183 bytes |
| SHA-256 | `E847B023AB70B66CA6A39F84D7D2EB114B92875D80937C8582B1A5506FB55694` |
| Included native ABIs | `arm64-v8a`, `armeabi-v7a`, `x86_64` |
| Restore availability | Enabled after the native API 35 recovery gate |

This debug artifact is for checkpoint verification and includes debug overhead. The user has authorized Phase 4 next; the final optimized universal device APK will be built from the completed Phase 4 source. Do not use this debug build to claim physical-device release performance.

The package is `com.example.digital_memory`, version `1.0.0` (1), minimum Android 7/API 24. Universal packaging includes ARM64, ARMv7 and x86-64. Recovery support on an Android version is a separate verification claim from the APK's minimum install version.

The existing Android configuration uses a debug signing identity even for release-mode previews. A differently signed installed copy may reject an update. Keep the existing app and its data; do not uninstall or clear storage to work around a signature conflict. This build does not provide a migration between unrelated signing identities.

## Install and check safely

1. Retain your current installation and original files. Copy the APK to your device and open it to request an update. Record any installer error before taking further action.
2. Record phone model, Android version, available storage and APK SHA-256. Launch and reopen the app. Check existing records are present.
3. Create a disposable public note. Enter rich text, wait for Saved, leave and reopen. Edit again, wait for Saved, force-stop the app through Android settings and reopen. Verify the committed text survives.
4. Attach a disposable image and a file. Reopen the note after restarting. Verify both open. Delete the note and select Undo; check the same note and task links return.
5. Create a disposable private note. Test canceled and wrong PIN, relock, app background/resume and timeout. Try preview, editor, File Manager, search, notifications, sharing and export. Content and attachments must remain protected.
6. Check Dashboard, Notes, Tasks, Schedule, Files, Settings, editor and preview in portrait and landscape, with large Android text and the keyboard open. Record clipping, unreachable controls and slow interactions.
7. Export an encrypted backup using a new backup passphrase. Cancel the Android save picker once: cancellation must not report saved. Save to a local directory; keep the passphrase separately. A device PIN is not the backup passphrase.
8. Test restoration only when its release gate is enabled and with disposable data first. Preserve unrelated records and verify notes, rich text, files, completed subtasks, schedules, reminders, labels, links and preferences. Do not reset your main installation as an acceptance-test shortcut.
9. Check ordinary task, subtask, scheduling and reminder workflows and report defects. Phase 3 does not claim the separate Phase 4 task/reminder work is finished.

## Evidence and interpretation

Use the [canonical Phase 3 report](PHASE_03_BACKUP_RECOVERY_REPORT.md) and [verification record](../VERIFICATION.md) for executed checks. Screenshots from the original audit are historical. `FLAG_SECURE` remains enabled, so protected screens are intentionally not captured for this preview.

Host layout tests cover four explicit viewport sizes and enlarged text. They do not establish every device, keyboard, accessibility service, OEM file provider or physical-device performance. Local SQLite and media files are not encrypted at rest.
