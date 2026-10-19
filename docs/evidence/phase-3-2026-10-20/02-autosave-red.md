# 02-autosave-red

**Outcome:** Expected regression failure.

```text
00:00 +0: loading A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart
00:00 +0: (setUpAll)
00:00 +0: loaded rich-text body edits autosave and survive reopen
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:59:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════
The following TestFailure was thrown running a test:
Timed out waiting for the application state

When the exception was thrown, this was the stack:
#0      fail (package:matcher/src/expect/expect.dart:187:31)
#1      pumpUntil (file:///A:/Android%20Flutter/digital_memory/test/support/privacy_fixture.dart:173:3)
<asynchronous suspension>
#2      main.<anonymous closure> (file:///A:/Android%20Flutter/digital_memory/test/note_editor_autosave_test.dart:32:5)
<asynchronous suspension>
#3      testWidgets.<anonymous closure>.<anonymous closure> (package:flutter_test/src/widget_tester.dart:192:15)
<asynchronous suspension>
#4      TestWidgetsFlutterBinding._runTestBody (package:flutter_test/src/binding.dart:1953:5)
<asynchronous suspension>
<asynchronous suspension>
(elided one frame from package:stack_trace)

The test description was:
  loaded rich-text body edits autosave and survive reopen
════════════════════════════════════════════════════════════════════════════════════════════════════
00:26 +0 -1: loaded rich-text body edits autosave and survive reopen [E]
  Test failed. See exception logs above.
  The test description was: loaded rich-text body edits autosave and survive reopen
  
00:26 +0 -1: (tearDownAll)
00:26 +0 -1: Some tests failed.

Failing tests:
  A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart: loaded rich-text body edits autosave and survive reopen
```
