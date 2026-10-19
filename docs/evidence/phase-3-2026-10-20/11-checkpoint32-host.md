# Host suite: 54 passed before review regressions

Captured local execution on 2026-10-20. Synthetic fixtures only.

```text
00:00 +0: loading A:/Android Flutter/digital_memory/test/lock_service_test.dart
00:00 +0: A:/Android Flutter/digital_memory/test/lock_service_test.dart: PIN setup rejects short, nonnumeric and whitespace input
00:00 +1: A:/Android Flutter/digital_memory/test/lock_service_test.dart: new PIN is never written to ordinary preferences
00:11 +2: A:/Android Flutter/digital_memory/test/lock_service_test.dart: legacy PIN migrates without losing the existing credential
00:31 +3: A:/Android Flutter/digital_memory/test/lock_service_test.dart: failed PIN attempts remain throttled after service restart
01:02 +4: A:/Android Flutter/digital_memory/test/lock_service_test.dart: a verifier from the earlier storage policy migrates without changing it
01:02 +5: A:/Android Flutter/digital_memory/test/lock_service_test.dart: interrupted migration retries cleanup and preserves current throttling
01:02 +6: loading A:/Android Flutter/digital_memory/test/media_migration_test.dart
01:03 +6: A:/Android Flutter/digital_memory/test/media_migration_test.dart: schema v1 upgrade retains content and external media references
01:03 +7: A:/Android Flutter/digital_memory/test/media_migration_test.dart: orphan cleanup only removes generated unreferenced media
01:03 +8: loading A:/Android Flutter/digital_memory/test/note_authorization_test.dart
01:04 +8: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: canceled and failed authentication never grant capabilities
01:04 +9: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: a valid capability is limited to its note and requested operation
01:04 +10: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: attachment-only authorization cannot expose its owning note content
01:04 +11: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: timeout revokes access and requires fresh authentication
01:04 +12: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: backgrounding rejects an in-flight authentication result
01:04 +13: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: timer Off still revokes protected access on background and relock
01:04 +14: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: revoked pending authentication cannot block or overwrite a new attempt
01:04 +15: loading A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart
01:05 +15: A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart: (setUpAll)
01:05 +15: A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart: loaded rich-text body edits autosave and survive reopen
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:13 +16: A:/Android Flutter/digital_memory/test/note_editor_autosave_test.dart: (tearDownAll)
01:13 +16: loading A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart
01:13 +16: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: (setUpAll)
01:14 +16: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: rapid body edits debounce once and cursor movement does not save
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:20 +17: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: edits during a pending save commit as a second revision
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:32 +18: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: storage failure retains dirty content and never claims Saved
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:37 +19: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: new note title and body autosave together
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:38 +20: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: Back waits for an already pending save before leaving
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:44 +21: A:/Android Flutter/digital_memory/test/note_editor_save_order_test.dart: (tearDownAll)
01:44 +21: loading A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart
01:44 +21: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: (setUpAll)
01:45 +21: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: direct reads of locked content fail closed
01:45 +22: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: lists do not expose locked titles, bodies, category or timestamps
01:45 +23: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: File Manager and attachment queries hide protected paths and names
01:45 +24: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: search excludes locked content
01:45 +25: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: attachment capability cannot be used to request the owner body
01:45 +26: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: unauthorized writes and deletion preserve the existing private records
01:45 +27: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: (tearDownAll)
01:45 +27: loading A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart
01:45 +27: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: (setUpAll)
01:46 +27: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: F05: all supported media types survive loss of temporary sources
01:46 +28: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: missing attachment source fails without replacing existing metadata
01:46 +29: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: F04: deletion retains identity, media and cross-database links for idempotent Undo
01:46 +30: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: locked Undo requires current delete authorization after relock
01:46 +31: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: normal updates never insert absent IDs and copyWith can explicitly clear identity
01:46 +32: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: failed attachment SQL rolls back note edits and owned copies
01:46 +33: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: Undo survives database close/reopen
01:46 +34: A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: (tearDownAll)
01:46 +34: loading A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart
01:46 +34: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: (setUpAll)
01:47 +34: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: fixture builders create deterministic isolated records and archives
01:47 +35: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: (tearDownAll)
01:47 +35: loading A:/Android Flutter/digital_memory/test/privacy_host_test.dart
01:47 +35: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: expiration hides already pushed private content and semantics
01:48 +36: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: background and resume keep private content covered
01:48 +37: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: canceling PIN confirmation creates no credential or access
01:48 +38: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: the privacy shield prevents keyboard access to cached content
01:48 +39: loading A:/Android Flutter/digital_memory/test/privacy_routes_test.dart
01:53 +39: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: (setUpAll)
01:56 +39: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: preview direct route: cancel denies private data
01:57 +40: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: editor direct route: cancel denies private data
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:64:48)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 ctor: FlutterSoundRecorder()
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:549:13)
│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 🐛 FS:---> _closeAudioSession 
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
[38;5;12m┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
[38;5;12m│ #0   FlutterSoundRecorder._closeAudioSession (package:flutter_sound/public/flutter_sound_recorder.dart:553:15)[0m
[38;5;12m│ #1   FlutterSoundRecorder.closeRecorder.<anonymous closure> (package:flutter_sound/public/flutter_sound_recorder.dart:544:14)[0m
[38;5;12m├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄[0m
[38;5;12m│ 💡 Recorder already close[0m
[38;5;12m└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────[0m
01:58 +41: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: File Manager never reveals unauthorized locked attachment metadata
01:59 +42: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: an unlocked note preview renders without authentication
01:59 +43: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: verified PIN unlocks only the requested note and expiry covers it
02:03 +44: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: revoking an open PIN prompt permits fresh root authentication
02:05 +45: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: (tearDownAll)
02:05 +45: loading A:/Android Flutter/digital_memory/test/schedule_privacy_test.dart
02:06 +45: A:/Android Flutter/digital_memory/test/schedule_privacy_test.dart: (setUpAll)
02:06 +45: A:/Android Flutter/digital_memory/test/schedule_privacy_test.dart: locked-note reminder loads the Schedule without private disclosure
02:09 +46: A:/Android Flutter/digital_memory/test/schedule_privacy_test.dart: (tearDownAll)
02:09 +46: loading A:/Android Flutter/digital_memory/test/security_hardening_test.dart
02:11 +46: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: (setUpAll)
02:11 +46: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: locked summary is redacted and never throws; public summary is full
02:11 +47: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: locking a public note requires changeLock authorization and fails closed
02:11 +48: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: attachment capability is scoped and does not grant the note body
02:11 +49: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: relock suspends access and resume only restores after authentication
02:11 +50: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: empty and invalid note id sets never authorize
02:11 +51: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: malformed PIN input is rejected without throwing
02:24 +52: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: notification center redacts a locked-note reminder title
02:24 +53: A:/Android Flutter/digital_memory/test/security_hardening_test.dart: (tearDownAll)
02:24 +53: loading A:/Android Flutter/digital_memory/test/widget_test.dart
02:25 +53: A:/Android Flutter/digital_memory/test/widget_test.dart: (setUpAll)
02:25 +53: A:/Android Flutter/digital_memory/test/widget_test.dart: Home renders public notes and redacts private content
02:27 +54: A:/Android Flutter/digital_memory/test/widget_test.dart: (tearDownAll)
02:27 +54: All tests passed!

```
