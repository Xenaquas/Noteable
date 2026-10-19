# 08-recovery-baseline-red

**Outcome:** Expected regression failure.

```text
00:00 +0: loading A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart
00:00 +0: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: (setUpAll)
00:00 +0: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F02 known failure: restore must insert a note whose ID is absent
00:00 +0 -1: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F02 known failure: restore must insert a note whose ID is absent [E]
  Expected: empty
    Actual: [
              'upsert threw instead of inserting: Bad state: Note not found',
              'row count after restore is 0 expected 1'
            ]
  F02: missing-ID restore cannot insert the note (baseline reproduction)
  
  package:matcher                                     expect
  package:flutter_test/src/widget_tester.dart 473:18  expect
  test_known_failures\known_p0_test.dart 52:5         main.<fn>
  
00:00 +0 -1: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F04 known failure: delete then Undo(copyWith id null) must recreate the note
00:00 +0 -2: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F04 known failure: delete then Undo(copyWith id null) must recreate the note [E]
  Expected: empty
    Actual: [
              'Undo upsert threw: Bad state: Note not found',
              'deleted note row was not recreated'
            ]
  F04: Undo cannot restore the deleted note (baseline reproduction)
  
  package:matcher                                     expect
  package:flutter_test/src/widget_tester.dart 473:18  expect
  test_known_failures\known_p0_test.dart 80:5         main.<fn>
  
00:00 +0 -2: A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: (tearDownAll)
00:00 +0 -2: loading A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart
00:00 +0 -2: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: (setUpAll)
00:01 +0 -2: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F03 baseline: backup must contain media bytes and productivity entities
00:01 +0 -3: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F03 baseline: backup must contain media bytes and productivity entities [E]
  Expected: true
    Actual: <false>
  Full backup must include attachment bytes and an entity manifest; baseline is notes-only
  
  package:matcher                                              expect
  package:flutter_test/src/widget_tester.dart 473:18           expect
  test_known_failures\phase3_recovery_baseline_test.dart 53:5  main.<fn>
  
00:01 +0 -3: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F05 baseline: saved attachment survives removal of its picker source
00:01 +0 -4: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F05 baseline: saved attachment survives removal of its picker source [E]
  Expected: true
    Actual: <false>
  A committed attachment must own its bytes outside the temporary picker source
  
  package:matcher                                              expect
  package:flutter_test/src/widget_tester.dart 473:18           expect
  test_known_failures\phase3_recovery_baseline_test.dart 66:5  main.<fn>
  
00:01 +0 -4: A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: (tearDownAll)
00:01 +0 -4: Some tests failed.

Failing tests:
  A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F02 known failure: restore must insert a note whose ID is absent
  A:/Android Flutter/digital_memory/test_known_failures/known_p0_test.dart: F04 known failure: delete then Undo(copyWith id null) must recreate the note
  A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F03 baseline: backup must contain media bytes and productivity entities
  A:/Android Flutter/digital_memory/test_known_failures/phase3_recovery_baseline_test.dart: F05 baseline: saved attachment survives removal of its picker source
```
