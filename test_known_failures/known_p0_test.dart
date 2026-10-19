import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/phase1_fixtures.dart';

/// KNOWN-FAILURES SUITE (Phase 1 baseline) - expected to fail.
///
/// Run explicitly, outside the normal quality gate:
///   flutter test test_known_failures --no-pub --concurrency=1
///
/// Each assertion encodes required product behaviour. Failing results are the
/// recorded reproduction; they stay untouched until Phases 2/3 fix the defect.
/// Do not move these into test/ or weaken the assertions.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();

  setUpAll(() async {
    await fixture.open();
  });
  tearDownAll(() async {
    await fixture.close();
  });

  test('F02 known failure: restore must insert a note whose ID is absent', () async {
    final before = await fixture.noteRowCount();
    final incoming = NoteEntity(
      id: 999999,
      title: 'RESTORE PROBE',
      category: 'Personal',
      contentJson: '[]',
      contentPlain: '',
      isLocked: false,
      isPinned: false,
      createdAt: Phase1Fixture.epoch(0),
      updatedAt: Phase1Fixture.epoch(0),
    );
    Object? error;
    try {
      await fixture.privacy.repo.upsert(incoming);
    } catch (e) {
      error = e;
    }
    final after = await fixture.noteRowCount();
    final problems = <String>[];
    if (error != null) {
      problems.add('upsert threw instead of inserting: $error');
    }
    if (after != before + 1) {
      problems.add('row count after restore is $after expected ${before + 1}');
    }
    expect(problems, isEmpty,
        reason: 'F02: missing-ID restore cannot insert the note (baseline reproduction)');
  });

  test('F04 known failure: delete then Undo(copyWith id null) must recreate the note', () async {
    final id = await fixture.addNote(id: 40, title: 'UNDO NOTE');
    final note = await fixture.privacy.repo.getNote(id);
    expect(note, isNotNull, reason: 'fixture note must exist before delete');
    await fixture.privacy.repo.deleteNote(id);
    final restored = note!.copyWith(
      id: null,
      createdAt: Phase1Fixture.epoch(0),
      updatedAt: Phase1Fixture.epoch(0),
    );
    Object? error;
    try {
      await fixture.privacy.repo.upsert(restored);
    } catch (e) {
      error = e;
    }
    final rows = await fixture.noteRows();
    final problems = <String>[];
    if (error != null) {
      problems.add('Undo upsert threw: $error');
    }
    if (!rows.any((r) => r['title'] == 'UNDO NOTE')) {
      problems.add('deleted note row was not recreated');
    }
    expect(problems, isEmpty,
        reason: 'F04: Undo cannot restore the deleted note (baseline reproduction)');
  });
}
