# Initial repository red run

Captured local execution on 2026-10-20. Synthetic fixtures only.

```text
00:00 +0: loading A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart
00:00 +0: (setUpAll)
00:00 +0: F05: all supported media types survive loss of temporary sources
00:00 +0 -1: F05: all supported media types survive loss of temporary sources [E]
  Expected: true
    Actual: <false>
  
  package:matcher                                     expect
  package:flutter_test/src/widget_tester.dart 473:18  expect
  test\owned_media_undo_test.dart 44:7                main.<fn>
  
00:00 +0 -1: missing attachment source fails without replacing existing metadata
00:00 +0 -2: missing attachment source fails without replacing existing metadata [E]
  Expected: throws <Instance of 'FileSystemException'>
    Actual: <Instance of 'Future<void>'>
     Which: emitted <null>
  
  package:matcher                                    expectLater
  package:flutter_test/src/widget_tester.dart 507:8  expectLater
  test\owned_media_undo_test.dart 55:11              main.<fn>
  ===== asynchronous gap ===========================
  dart:async                                         _CustomZone.registerUnaryCallback
  test\owned_media_undo_test.dart 52:18              main.<fn>
  
00:00 +0 -2: F04: deletion retains identity, media and cross-database links for idempotent Undo
00:00 +0 -3: F04: deletion retains identity, media and cross-database links for idempotent Undo [E]
  UnimplementedError
  package:digital_memory/data/repositories/note_repository.dart 172:46  NoteRepository.restoreDeletedNote
  test\owned_media_undo_test.dart 71:39                                 main.<fn>
  
00:00 +0 -3: locked Undo requires current delete authorization after relock
00:00 +0 -4: locked Undo requires current delete authorization after relock [E]
  UnimplementedError
  package:digital_memory/data/repositories/note_repository.dart 172:46  NoteRepository.restoreDeletedNote
  test\owned_media_undo_test.dart 88:44                                 main.<fn>
  
00:00 +0 -4: normal updates never insert absent IDs and copyWith can explicitly clear identity
00:00 +0 -5: normal updates never insert absent IDs and copyWith can explicitly clear identity [E]
  Expected: null
    Actual: <5>
  
  package:matcher                                     expect
  package:flutter_test/src/widget_tester.dart 473:18  expect
  test\owned_media_undo_test.dart 95:5                main.<fn>
  
00:00 +0 -5: (tearDownAll)
00:00 +0 -5: Some tests failed.

Failing tests:
  A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: F04: deletion retains identity, media and cross-database links for idempotent Undo
  A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: F05: all supported media types survive loss of temporary sources
  A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: locked Undo requires current delete authorization after relock
  A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: missing attachment source fails without replacing existing metadata
  A:/Android Flutter/digital_memory/test/owned_media_undo_test.dart: normal updates never insert absent IDs and copyWith can explicitly clear identity

```
