# 01-host-baseline

**Outcome:** Stopped after compiler contention; incomplete, not a passing suite.

```text
00:00 +0: loading A:/Android Flutter/digital_memory/test/lock_service_test.dart
00:00 +0: A:/Android Flutter/digital_memory/test/lock_service_test.dart: PIN setup rejects short, nonnumeric and whitespace input
00:00 +1: A:/Android Flutter/digital_memory/test/lock_service_test.dart: new PIN is never written to ordinary preferences
00:17 +2: A:/Android Flutter/digital_memory/test/lock_service_test.dart: legacy PIN migrates without losing the existing credential
00:40 +3: A:/Android Flutter/digital_memory/test/lock_service_test.dart: failed PIN attempts remain throttled after service restart
01:06 +4: A:/Android Flutter/digital_memory/test/lock_service_test.dart: a verifier from the earlier storage policy migrates without changing it
01:06 +5: A:/Android Flutter/digital_memory/test/lock_service_test.dart: interrupted migration retries cleanup and preserves current throttling
01:06 +6: loading A:/Android Flutter/digital_memory/test/note_authorization_test.dart
01:07 +6: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: canceled and failed authentication never grant capabilities
01:07 +7: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: a valid capability is limited to its note and requested operation
01:07 +8: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: attachment-only authorization cannot expose its owning note content
01:07 +9: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: timeout revokes access and requires fresh authentication
01:07 +10: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: backgrounding rejects an in-flight authentication result
01:07 +11: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: timer Off still revokes protected access on background and relock
01:07 +12: A:/Android Flutter/digital_memory/test/note_authorization_test.dart: revoked pending authentication cannot block or overwrite a new attempt
01:07 +13: loading A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart
01:08 +13: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: (setUpAll)
01:08 +13: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: direct reads of locked content fail closed
01:08 +14: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: lists do not expose locked titles, bodies, category or timestamps
01:08 +15: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: File Manager and attachment queries hide protected paths and names
01:08 +16: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: search excludes locked content
01:08 +17: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: attachment capability cannot be used to request the owner body
01:08 +18: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: unauthorized writes and deletion preserve the existing private records
01:08 +19: A:/Android Flutter/digital_memory/test/note_repository_privacy_test.dart: (tearDownAll)
01:08 +19: loading A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart
01:09 +19: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: (setUpAll)
01:09 +19: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: fixture builders create deterministic isolated records and archives
01:09 +20: A:/Android Flutter/digital_memory/test/phase1_fixture_test.dart: (tearDownAll)
01:09 +20: loading A:/Android Flutter/digital_memory/test/privacy_host_test.dart
01:09 +20: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: expiration hides already pushed private content and semantics
01:10 +21: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: background and resume keep private content covered
01:10 +22: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: canceling PIN confirmation creates no credential or access
01:10 +23: A:/Android Flutter/digital_memory/test/privacy_host_test.dart: the privacy shield prevents keyboard access to cached content
01:11 +24: loading A:/Android Flutter/digital_memory/test/privacy_routes_test.dart
01:11 +24: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: (setUpAll)
01:14 +24: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: preview direct route: cancel denies private data
01:16 +25: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: editor direct route: cancel denies private data
┌───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
│ #0   new FlutterSoundRecorder (package:flutter_sound/public/flutter_sound_recorder.dart:231:13)
│ #1   new _NoteEditorScreenState (package:digital_memory/presentation/views/note_editor/note_editor_screen.dart:59:48)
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
01:16 +26: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: File Manager never reveals unauthorized locked attachment metadata
01:16 +27: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: an unlocked note preview renders without authentication
01:17 +28: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: verified PIN unlocks only the requested note and expiry covers it
01:22 +29: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: revoking an open PIN prompt permits fresh root authentication
01:28 +30: A:/Android Flutter/digital_memory/test/privacy_routes_test.dart: (tearDownAll)
01:28 +30: loading A:/Android Flutter/digital_memory/test/schedule_privacy_test.dart
```
