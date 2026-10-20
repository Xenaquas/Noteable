# Focused Regressions

20 October 2026. PASS: 27/27.

Command: `flutter test test/note_editor_save_order_test.dart test/restore_settings_test.dart test/restore_authorization_test.dart test/note_share_archive_test.dart test/responsive_workspace_test.dart --no-pub --concurrency=1 --reporter expanded`

Sanitized command progress; repetitive plugin diagnostic banners omitted. Original private fixture payloads/credentials are not evidence artifacts.

```text
00:00 +0: loading <workspace>/test/note_editor_save_order_test.dart
00:00 +0: <workspace>/test/note_editor_save_order_test.dart: (setUpAll)
00:00 +0: <workspace>/test/note_editor_save_order_test.dart: rapid body edits debounce once and cursor movement does not save
00:05 +1: <workspace>/test/note_editor_save_order_test.dart: edits during a pending save commit as a second revision
00:13 +2: <workspace>/test/note_editor_save_order_test.dart: storage failure retains dirty content and never claims Saved
00:14 +3: <workspace>/test/note_editor_save_order_test.dart: new note title and body autosave together
00:16 +4: <workspace>/test/note_editor_save_order_test.dart: Back waits for an already pending save before leaving
00:19 +5: <workspace>/test/note_editor_save_order_test.dart: (tearDownAll)
00:19 +5: loading <workspace>/test/restore_settings_test.dart
00:33 +5: <workspace>/test/restore_settings_test.dart: (setUpAll)
00:33 +5: <workspace>/test/restore_settings_test.dart: canceling the Settings restore picker never shows verified success
00:36 +6: <workspace>/test/restore_settings_test.dart: (tearDownAll)
00:36 +6: loading <workspace>/test/restore_authorization_test.dart
00:37 +6: <workspace>/test/restore_authorization_test.dart: restore authentication cannot grant note read or attachment access
00:37 +7: <workspace>/test/restore_authorization_test.dart: restore session expires and cannot be resurrected by route resume
00:38 +8: <workspace>/test/restore_authorization_test.dart: backgrounding rejects a pending restore authentication
00:38 +9: loading <workspace>/test/note_share_archive_test.dart
00:39 +9: <workspace>/test/note_share_archive_test.dart: shared media use safe unique ZIP names and retain duplicate-named bytes
00:39 +10: loading <workspace>/test/responsive_workspace_test.dart
00:41 +10: <workspace>/test/responsive_workspace_test.dart: (setUpAll)
00:42 +10: <workspace>/test/responsive_workspace_test.dart: File Manager filters once per build, not for every visible row
00:44 +11: <workspace>/test/responsive_workspace_test.dart: home fits 320.0x568.0 with enlarged text
00:46 +12: <workspace>/test/responsive_workspace_test.dart: files fits 320.0x568.0 with enlarged text
00:47 +13: <workspace>/test/responsive_workspace_test.dart: settings fits 320.0x568.0 with enlarged text
00:47 +14: <workspace>/test/responsive_workspace_test.dart: recovery fits 320.0x568.0 with enlarged text
00:48 +15: <workspace>/test/responsive_workspace_test.dart: home fits 568.0x320.0 with enlarged text
00:48 +16: <workspace>/test/responsive_workspace_test.dart: files fits 568.0x320.0 with enlarged text
00:49 +17: <workspace>/test/responsive_workspace_test.dart: settings fits 568.0x320.0 with enlarged text
00:49 +18: <workspace>/test/responsive_workspace_test.dart: recovery fits 568.0x320.0 with enlarged text
00:50 +19: <workspace>/test/responsive_workspace_test.dart: home fits 800.0x1280.0 with enlarged text
00:51 +20: <workspace>/test/responsive_workspace_test.dart: files fits 800.0x1280.0 with enlarged text
00:52 +21: <workspace>/test/responsive_workspace_test.dart: settings fits 800.0x1280.0 with enlarged text
00:53 +22: <workspace>/test/responsive_workspace_test.dart: recovery fits 800.0x1280.0 with enlarged text
00:53 +23: <workspace>/test/responsive_workspace_test.dart: home fits 1280.0x800.0 with enlarged text
00:54 +24: <workspace>/test/responsive_workspace_test.dart: files fits 1280.0x800.0 with enlarged text
00:55 +25: <workspace>/test/responsive_workspace_test.dart: settings fits 1280.0x800.0 with enlarged text
00:55 +26: <workspace>/test/responsive_workspace_test.dart: recovery fits 1280.0x800.0 with enlarged text
00:56 +27: <workspace>/test/responsive_workspace_test.dart: (tearDownAll)
00:56 +27: All tests passed!
```
