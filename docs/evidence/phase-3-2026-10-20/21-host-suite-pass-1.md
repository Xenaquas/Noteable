# Host Suite Pass 1

20 October 2026. PASS: 127/127, exit 0. The later additional route-layout file was not part of this discovery/run.

Command: `flutter test --no-pub --concurrency=1 --reporter expanded`

Sanitized command progress; repetitive plugin diagnostic banners omitted. Original private fixture payloads/credentials are not evidence artifacts.

```text
00:00 +0: loading <workspace>/test/backup_archive_test.dart
00:00 +0: <workspace>/test/backup_archive_test.dart: (setUpAll)
00:00 +0: <workspace>/test/backup_archive_test.dart: AEAD round trip contains no plaintext and uses fresh salt/nonce
00:01 +1: <workspace>/test/backup_archive_test.dart: wrong passphrase and changed ciphertext fail authentication
00:02 +2: <workspace>/test/backup_archive_test.dart: truncation, unknown version and PIN-length passphrases fail safely
00:02 +3: <workspace>/test/backup_archive_test.dart: (tearDownAll)
00:02 +3: loading <workspace>/test/backup_destination_test.dart
00:03 +3: <workspace>/test/backup_destination_test.dart: export destination must contain exact bytes; cancellation never confirms success
00:04 +4: loading <workspace>/test/database_responsiveness_test.dart
00:06 +4: <workspace>/test/database_responsiveness_test.dart: productivity SQLite queries leave the UI isolate able to process input
00:08 +5: loading <workspace>/test/lock_service_test.dart
00:09 +5: <workspace>/test/lock_service_test.dart: PIN setup rejects short, nonnumeric and whitespace input
00:09 +6: <workspace>/test/lock_service_test.dart: new PIN is never written to ordinary preferences
00:54 +7: <workspace>/test/lock_service_test.dart: legacy PIN migrates without losing the existing credential
01:53 +8: <workspace>/test/lock_service_test.dart: failed PIN attempts remain throttled after service restart
03:10 +9: <workspace>/test/lock_service_test.dart: a verifier from the earlier storage policy migrates without changing it
03:10 +10: <workspace>/test/lock_service_test.dart: interrupted migration retries cleanup and preserves current throttling
03:10 +11: loading <workspace>/test/media_migration_test.dart
03:12 +11: <workspace>/test/media_migration_test.dart: schema v1 upgrade retains content and external media references
03:13 +12: <workspace>/test/media_migration_test.dart: orphan cleanup only removes generated unreferenced media
03:13 +13: loading <workspace>/test/note_authorization_test.dart
03:14 +13: <workspace>/test/note_authorization_test.dart: canceled and failed authentication never grant capabilities
03:14 +14: <workspace>/test/note_authorization_test.dart: a valid capability is limited to its note and requested operation
03:14 +15: <workspace>/test/note_authorization_test.dart: attachment-only authorization cannot expose its owning note content
03:14 +16: <workspace>/test/note_authorization_test.dart: timeout revokes access and requires fresh authentication
03:15 +17: <workspace>/test/note_authorization_test.dart: backgrounding rejects an in-flight authentication result
03:15 +18: <workspace>/test/note_authorization_test.dart: timer Off still revokes protected access on background and relock
03:15 +19: <workspace>/test/note_authorization_test.dart: revoked pending authentication cannot block or overwrite a new attempt
03:15 +20: loading <workspace>/test/note_editor_autosave_test.dart
03:16 +20: <workspace>/test/note_editor_autosave_test.dart: (setUpAll)
03:17 +20: <workspace>/test/note_editor_autosave_test.dart: loaded rich-text body edits autosave and survive reopen
03:33 +21: <workspace>/test/note_editor_autosave_test.dart: (tearDownAll)
03:33 +21: loading <workspace>/test/note_editor_save_order_test.dart
03:36 +21: <workspace>/test/note_editor_save_order_test.dart: (setUpAll)
03:36 +21: <workspace>/test/note_editor_save_order_test.dart: rapid body edits debounce once and cursor movement does not save
03:49 +22: <workspace>/test/note_editor_save_order_test.dart: edits during a pending save commit as a second revision
04:03 +23: <workspace>/test/note_editor_save_order_test.dart: storage failure retains dirty content and never claims Saved
04:04 +24: <workspace>/test/note_editor_save_order_test.dart: new note title and body autosave together
04:06 +25: <workspace>/test/note_editor_save_order_test.dart: Back waits for an already pending save before leaving
04:11 +26: <workspace>/test/note_editor_save_order_test.dart: (tearDownAll)
04:11 +26: loading <workspace>/test/note_repository_privacy_test.dart
04:13 +26: <workspace>/test/note_repository_privacy_test.dart: (setUpAll)
04:14 +26: <workspace>/test/note_repository_privacy_test.dart: direct reads of locked content fail closed
04:14 +27: <workspace>/test/note_repository_privacy_test.dart: lists do not expose locked titles, bodies, category or timestamps
04:14 +28: <workspace>/test/note_repository_privacy_test.dart: File Manager and attachment queries hide protected paths and names
04:14 +29: <workspace>/test/note_repository_privacy_test.dart: search excludes locked content
04:14 +30: <workspace>/test/note_repository_privacy_test.dart: attachment capability cannot be used to request the owner body
04:14 +31: <workspace>/test/note_repository_privacy_test.dart: unauthorized writes and deletion preserve the existing private records
04:14 +32: <workspace>/test/note_repository_privacy_test.dart: (tearDownAll)
04:14 +32: loading <workspace>/test/note_share_archive_test.dart
04:15 +32: <workspace>/test/note_share_archive_test.dart: shared media use safe unique ZIP names and retain duplicate-named bytes
04:16 +33: loading <workspace>/test/owned_media_undo_test.dart
04:17 +33: <workspace>/test/owned_media_undo_test.dart: (setUpAll)
04:18 +33: <workspace>/test/owned_media_undo_test.dart: F05: all supported media types survive loss of temporary sources
04:18 +34: <workspace>/test/owned_media_undo_test.dart: missing attachment source fails without replacing existing metadata
04:18 +35: <workspace>/test/owned_media_undo_test.dart: F04: deletion retains identity, media and cross-database links for idempotent Undo
04:18 +36: <workspace>/test/owned_media_undo_test.dart: locked Undo requires current delete authorization after relock
04:18 +37: <workspace>/test/owned_media_undo_test.dart: normal updates never insert absent IDs and copyWith can explicitly clear identity
04:19 +38: <workspace>/test/owned_media_undo_test.dart: failed attachment SQL rolls back note edits and owned copies
04:19 +39: <workspace>/test/owned_media_undo_test.dart: Undo survives database close/reopen
04:19 +40: <workspace>/test/owned_media_undo_test.dart: normalized aliases never cause deletion of referenced owned media
04:19 +41: <workspace>/test/owned_media_undo_test.dart: unavailable persisted legacy reference does not discard body edits
04:19 +42: <workspace>/test/owned_media_undo_test.dart: (tearDownAll)
04:19 +42: loading <workspace>/test/phase1_fixture_test.dart
04:21 +42: <workspace>/test/phase1_fixture_test.dart: (setUpAll)
04:21 +42: <workspace>/test/phase1_fixture_test.dart: fixture builders create deterministic isolated records and archives
04:21 +43: <workspace>/test/phase1_fixture_test.dart: (tearDownAll)
04:21 +43: loading <workspace>/test/privacy_host_test.dart
04:23 +43: <workspace>/test/privacy_host_test.dart: expiration hides already pushed private content and semantics
04:26 +44: <workspace>/test/privacy_host_test.dart: background and resume keep private content covered
04:26 +45: <workspace>/test/privacy_host_test.dart: canceling PIN confirmation creates no credential or access
04:28 +46: <workspace>/test/privacy_host_test.dart: the privacy shield prevents keyboard access to cached content
04:28 +47: loading <workspace>/test/privacy_routes_test.dart
04:30 +47: <workspace>/test/privacy_routes_test.dart: (setUpAll)
04:40 +47: <workspace>/test/privacy_routes_test.dart: preview direct route: cancel denies private data
04:44 +48: <workspace>/test/privacy_routes_test.dart: editor direct route: cancel denies private data
04:45 +49: <workspace>/test/privacy_routes_test.dart: File Manager never reveals unauthorized locked attachment metadata
04:46 +50: <workspace>/test/privacy_routes_test.dart: an unlocked note preview renders without authentication
04:47 +51: <workspace>/test/privacy_routes_test.dart: verified PIN unlocks only the requested note and expiry covers it
04:57 +52: <workspace>/test/privacy_routes_test.dart: revoking an open PIN prompt permits fresh root authentication
05:09 +53: <workspace>/test/privacy_routes_test.dart: (tearDownAll)
05:09 +53: loading <workspace>/test/responsive_workspace_test.dart
05:11 +53: <workspace>/test/responsive_workspace_test.dart: (setUpAll)
05:12 +53: <workspace>/test/responsive_workspace_test.dart: File Manager filters once per build, not for every visible row
05:15 +54: <workspace>/test/responsive_workspace_test.dart: home fits 320.0x568.0 with enlarged text
05:17 +55: <workspace>/test/responsive_workspace_test.dart: files fits 320.0x568.0 with enlarged text
05:18 +56: <workspace>/test/responsive_workspace_test.dart: settings fits 320.0x568.0 with enlarged text
05:18 +57: <workspace>/test/responsive_workspace_test.dart: recovery fits 320.0x568.0 with enlarged text
05:19 +58: <workspace>/test/responsive_workspace_test.dart: home fits 568.0x320.0 with enlarged text
05:20 +59: <workspace>/test/responsive_workspace_test.dart: files fits 568.0x320.0 with enlarged text
05:21 +60: <workspace>/test/responsive_workspace_test.dart: settings fits 568.0x320.0 with enlarged text
05:21 +61: <workspace>/test/responsive_workspace_test.dart: recovery fits 568.0x320.0 with enlarged text
05:22 +62: <workspace>/test/responsive_workspace_test.dart: home fits 800.0x1280.0 with enlarged text
05:23 +63: <workspace>/test/responsive_workspace_test.dart: files fits 800.0x1280.0 with enlarged text
05:24 +64: <workspace>/test/responsive_workspace_test.dart: settings fits 800.0x1280.0 with enlarged text
05:25 +65: <workspace>/test/responsive_workspace_test.dart: recovery fits 800.0x1280.0 with enlarged text
05:25 +66: <workspace>/test/responsive_workspace_test.dart: home fits 1280.0x800.0 with enlarged text
05:26 +67: <workspace>/test/responsive_workspace_test.dart: files fits 1280.0x800.0 with enlarged text
05:27 +68: <workspace>/test/responsive_workspace_test.dart: settings fits 1280.0x800.0 with enlarged text
05:27 +69: <workspace>/test/responsive_workspace_test.dart: recovery fits 1280.0x800.0 with enlarged text
05:28 +70: <workspace>/test/responsive_workspace_test.dart: (tearDownAll)
05:28 +70: loading <workspace>/test/restore_authorization_test.dart
05:29 +70: <workspace>/test/restore_authorization_test.dart: restore authentication cannot grant note read or attachment access
05:29 +71: <workspace>/test/restore_authorization_test.dart: restore session expires and cannot be resurrected by route resume
05:30 +72: <workspace>/test/restore_authorization_test.dart: backgrounding rejects a pending restore authentication
05:30 +73: loading <workspace>/test/restore_settings_test.dart
05:31 +73: <workspace>/test/restore_settings_test.dart: (setUpAll)
05:31 +73: <workspace>/test/restore_settings_test.dart: pending recovery hides cached content, semantics and keyboard focus
05:34 +74: <workspace>/test/restore_settings_test.dart: canceling the Settings restore picker never shows verified success
05:35 +75: <workspace>/test/restore_settings_test.dart: (tearDownAll)
05:35 +75: loading <workspace>/test/schedule_privacy_test.dart
05:37 +75: <workspace>/test/schedule_privacy_test.dart: (setUpAll)
05:38 +75: <workspace>/test/schedule_privacy_test.dart: locked-note reminder loads the Schedule without private disclosure
05:43 +76: <workspace>/test/schedule_privacy_test.dart: (tearDownAll)
05:44 +76: loading <workspace>/test/security_hardening_test.dart
05:46 +76: <workspace>/test/security_hardening_test.dart: (setUpAll)
05:47 +76: <workspace>/test/security_hardening_test.dart: locked summary is redacted and never throws; public summary is full
05:47 +77: <workspace>/test/security_hardening_test.dart: locking a public note requires changeLock authorization and fails closed
05:47 +78: <workspace>/test/security_hardening_test.dart: attachment capability is scoped and does not grant the note body
05:47 +79: <workspace>/test/security_hardening_test.dart: relock suspends access and resume only restores after authentication
05:47 +80: <workspace>/test/security_hardening_test.dart: empty and invalid note id sets never authorize
05:47 +81: <workspace>/test/security_hardening_test.dart: malformed PIN input is rejected without throwing
06:36 +82: <workspace>/test/security_hardening_test.dart: notification center redacts a locked-note reminder title
06:38 +83: <workspace>/test/security_hardening_test.dart: (tearDownAll)
06:38 +83: loading <workspace>/test/widget_test.dart
06:40 +83: <workspace>/test/widget_test.dart: (setUpAll)
06:41 +83: <workspace>/test/widget_test.dart: Home renders public notes and redacts private content
06:46 +84: <workspace>/test/widget_test.dart: (tearDownAll)
06:46 +84: loading <workspace>/test/workspace_backup_test.dart
06:48 +84: <workspace>/test/workspace_backup_test.dart: (setUpAll)
06:48 +84: <workspace>/test/workspace_backup_test.dart: service boundary denies private export and summary enumeration without export grant
06:49 +85: <workspace>/test/workspace_backup_test.dart: F03: full authenticated snapshot contains all actual entities, relationships and bytes
06:50 +86: <workspace>/test/workspace_backup_test.dart: single-note export is encrypted and explicitly limited in scope
06:51 +87: <workspace>/test/workspace_backup_test.dart: missing legacy media prevents a misleading complete export
06:51 +88: <workspace>/test/workspace_backup_test.dart: workspace writers wait for the snapshot boundary across both databases
06:52 +89: <workspace>/test/workspace_backup_test.dart: cancellation and authorization revocation never publish an artifact
06:53 +90: <workspace>/test/workspace_backup_test.dart: (tearDownAll)
06:53 +90: loading <workspace>/test/workspace_restore_test.dart
06:55 +90: <workspace>/test/workspace_restore_test.dart: (setUpAll)
06:58 +90: <workspace>/test/workspace_restore_test.dart: startup retries an interrupted rollback before normal readers can resume
06:59 +91: <workspace>/test/workspace_restore_test.dart: canceling after the first database commit rolls back and never reports success
07:00 +92: <workspace>/test/workspace_restore_test.dart: F02: complete snapshot inserts into empty target and maps every relationship
07:02 +93: <workspace>/test/workspace_restore_test.dart: merge never overwrites colliding IDs and clean mode never clears an existing workspace
07:03 +94: <workspace>/test/workspace_restore_test.dart: wrong password and cancellation leave both databases unchanged
07:04 +95: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before staging
07:06 +96: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: during media staging
07:07 +97: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: after validation
07:09 +98: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: during note writes
07:10 +99: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: between databases
07:11 +100: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before media publication
07:12 +101: <workspace>/test/workspace_restore_test.dart: rollback preserves the pre-import workspace after fault: before verification
07:13 +102: <workspace>/test/workspace_restore_test.dart: legacy list and single-object ZIPs import safely as notes-only snapshots
07:14 +103: <workspace>/test/workspace_restore_test.dart: fresh-device private restore requires target PIN and an authenticated session
07:54 +104: <workspace>/test/workspace_restore_test.dart: private restore rolls back when its session is revoked between databases
08:20 +105: <workspace>/test/workspace_restore_test.dart: clean restore rolls portable preferences back after their writes fail verification
08:21 +106: <workspace>/test/workspace_restore_test.dart: durable completion remains completed when its acknowledgement path fails
08:22 +107: <workspace>/test/workspace_restore_test.dart: merge allocation avoids IDs referenced by pre-existing dangling links
08:23 +108: <workspace>/test/workspace_restore_test.dart: (tearDownAll)
08:24 +108: loading <workspace>/test/workspace_validation_test.dart
08:25 +108: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects unsupported schema even with a valid data checksum
08:25 +109: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects wrong count even with a valid data checksum
08:25 +110: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects fractional count even with a valid data checksum
08:25 +111: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects negative ID even with a valid data checksum
08:25 +112: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects duplicate ID even with a valid data checksum
08:25 +113: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects invalid lock flag even with a valid data checksum
08:25 +114: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects malformed rich text even with a valid data checksum
08:25 +115: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects invalid timestamp even with a valid data checksum
08:25 +116: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects credential preference even with a valid data checksum
08:25 +117: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects wrong preference type even with a valid data checksum
08:25 +118: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects out of range font scale even with a valid data checksum
08:25 +119: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects unsafe media path even with a valid data checksum
08:26 +120: <workspace>/test/workspace_validation_test.dart: strict snapshot rejects dangling relationship even with a valid data checksum
08:26 +121: <workspace>/test/workspace_validation_test.dart: media SHA-256 mismatch is rejected
08:26 +122: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name ../notes.json
08:26 +123: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name /notes.json
08:26 +124: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name folder/notes.json
08:26 +125: <workspace>/test/workspace_validation_test.dart: legacy archive rejects unsafe name folder\notes.json
08:26 +126: <workspace>/test/workspace_validation_test.dart: legacy archive rejects multiple members and damaged CRC
08:26 +127: All tests passed!
```
