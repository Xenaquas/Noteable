# Responsiveness Reproduction

20 October 2026. Red reproduction: UI heartbeat blocked; layout overflows. One unrelated provider-fixture setup error was corrected.

Command: `flutter test test/database_responsiveness_test.dart test/responsive_workspace_test.dart --no-pub --concurrency=1 --reporter expanded`

Sanitized command progress; repetitive plugin diagnostic banners omitted. Original private fixture payloads/credentials are not evidence artifacts.

```text
00:00 +0: loading <workspace>/test/database_responsiveness_test.dart
00:00 +0: <workspace>/test/database_responsiveness_test.dart: productivity SQLite queries leave the UI isolate able to process input
00:02 +0 -1: <workspace>/test/database_responsiveness_test.dart: productivity SQLite queries leave the UI isolate able to process input [E]
  Expected: true
    Actual: <false>
  Long SQLite work must not block UI events.
00:02 +0 -1: loading <workspace>/test/responsive_workspace_test.dart
00:35 +0 -1: <workspace>/test/responsive_workspace_test.dart: (setUpAll)
00:37 +0 -1: <workspace>/test/responsive_workspace_test.dart: File Manager filters once per build, not for every visible row
Expected: at least one matching candidate
  Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing A long fixture filename:
00:42 +0 -2: <workspace>/test/responsive_workspace_test.dart: File Manager filters once per build, not for every visible row [E]
00:42 +0 -2: <workspace>/test/responsive_workspace_test.dart: home fits 320.0x568.0 with enlarged text
Expected: null
  Actual: FlutterError:<A RenderFlex overflowed by 152 pixels on the right.>
00:47 +0 -3: <workspace>/test/responsive_workspace_test.dart: home fits 320.0x568.0 with enlarged text [E]
00:47 +0 -3: <workspace>/test/responsive_workspace_test.dart: files fits 320.0x568.0 with enlarged text
00:48 +1 -3: <workspace>/test/responsive_workspace_test.dart: settings fits 320.0x568.0 with enlarged text
A RenderFlex overflowed by 4.1 pixels on the right.
  Row:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/settings/settings_screen.dart:827:16
A RenderFlex overflowed by 55 pixels on the right.
  Row:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/settings/settings_screen.dart:827:16
Expected: null
  Actual: 'Multiple exceptions (2) were detected during the running of the current test, and at
00:49 +1 -4: <workspace>/test/responsive_workspace_test.dart: settings fits 320.0x568.0 with enlarged text [E]
00:49 +1 -4: <workspace>/test/responsive_workspace_test.dart: recovery fits 320.0x568.0 with enlarged text
Expected: null
  Actual: FlutterError:<A RenderFlex overflowed by 436 pixels on the bottom.>
00:49 +1 -5: <workspace>/test/responsive_workspace_test.dart: recovery fits 320.0x568.0 with enlarged text [E]
00:49 +1 -5: <workspace>/test/responsive_workspace_test.dart: home fits 568.0x320.0 with enlarged text
00:50 +2 -5: <workspace>/test/responsive_workspace_test.dart: files fits 568.0x320.0 with enlarged text
00:51 +3 -5: <workspace>/test/responsive_workspace_test.dart: settings fits 568.0x320.0 with enlarged text
00:51 +4 -5: <workspace>/test/responsive_workspace_test.dart: recovery fits 568.0x320.0 with enlarged text
Expected: null
  Actual: FlutterError:<A RenderFlex overflowed by 272 pixels on the bottom.>
00:52 +4 -6: <workspace>/test/responsive_workspace_test.dart: recovery fits 568.0x320.0 with enlarged text [E]
00:52 +4 -6: <workspace>/test/responsive_workspace_test.dart: home fits 800.0x1280.0 with enlarged text
A RenderFlex overflowed by 80 pixels on the bottom.
  Column:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart:1906:22
A RenderFlex overflowed by 152 pixels on the right.
  Row:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/widgets/dashboard_metrics.dart:192:17
Expected: null
  Actual: 'Multiple exceptions (2) were detected during the running of the current test, and at
00:54 +4 -7: <workspace>/test/responsive_workspace_test.dart: home fits 800.0x1280.0 with enlarged text [E]
00:54 +4 -7: <workspace>/test/responsive_workspace_test.dart: files fits 800.0x1280.0 with enlarged text
00:55 +5 -7: <workspace>/test/responsive_workspace_test.dart: settings fits 800.0x1280.0 with enlarged text
00:56 +6 -7: <workspace>/test/responsive_workspace_test.dart: recovery fits 800.0x1280.0 with enlarged text
00:56 +7 -7: <workspace>/test/responsive_workspace_test.dart: home fits 1280.0x800.0 with enlarged text
A RenderFlex overflowed by 208 pixels on the right.
  Row:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart:1449:28
A RenderFlex overflowed by 159 pixels on the bottom.
  Column:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart:1906:22
A RenderFlex overflowed by 152 pixels on the right.
  Row:file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/widgets/dashboard_metrics.dart:192:17
Expected: null
  Actual: 'Multiple exceptions (3) were detected during the running of the current test, and at
00:58 +7 -8: <workspace>/test/responsive_workspace_test.dart: home fits 1280.0x800.0 with enlarged text [E]
00:58 +7 -8: <workspace>/test/responsive_workspace_test.dart: files fits 1280.0x800.0 with enlarged text
00:59 +8 -8: <workspace>/test/responsive_workspace_test.dart: settings fits 1280.0x800.0 with enlarged text
01:00 +9 -8: <workspace>/test/responsive_workspace_test.dart: recovery fits 1280.0x800.0 with enlarged text
01:01 +10 -8: <workspace>/test/responsive_workspace_test.dart: (tearDownAll)
01:01 +10 -8: Some tests failed.
```
