import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/phase1_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();

  setUpAll(() async {
    await fixture.open();
  });
  tearDownAll(() async {
    await fixture.close();
  });

  test('fixture builders create deterministic isolated records and archives', () async {
    final noteId = await fixture.addNote(id: 10, title: 'PLAIN NOTE');
    final richId = await fixture.addNote(id: 11, title: 'RICH NOTE', body: 'RICH BODY', pinned: true);
    final lockedId = await fixture.addNote(id: 12, title: 'LOCKED NOTE', locked: true);
    await fixture.addAttachment(noteId: noteId, name: 'fixture.txt');

    final rows = await fixture.noteRows();
    expect(rows.map((r) => r['id']), containsAll(<Object?>[10, 11, 12]));
    expect(rows.firstWhere((r) => r['id'] == 12)['is_locked'], 1);
    expect(rows.firstWhere((r) => r['id'] == 11)['is_pinned'], 1);
    expect(richId, 11);
    expect(lockedId, 12);

    final db = await AppDatabase.instance.db;
    final attachments = await db.query('attachments');
    expect(attachments.length, 1);
    final attachmentPath = attachments.single['path'] as String;
    expect(p.isWithin(fixture.directory, attachmentPath), isTrue);
    expect(File(attachmentPath).existsSync(), isTrue);

    final taskId = await fixture.addTask(
      id: 20,
      title: 'TASK WITH SUBTASKS',
      dueAt: DateTime(2026, 10, 20, 17),
      reminderAt: DateTime(2026, 10, 20, 16),
      noteId: noteId,
      subtasks: const ['SUBTASK A', 'SUBTASK B'],
      completedSubtasks: const {1},
    );
    final subtasks = await fixture.tasks.subtasksFor(taskId);
    expect(subtasks.map((s) => s.title), ['SUBTASK A', 'SUBTASK B']);
    expect(subtasks[0].isCompleted, isFalse);
    expect(subtasks[1].isCompleted, isTrue);
    final taskReminders = await fixture.reminders.forOwner(ownerType: 'task', ownerId: taskId);
    expect(taskReminders.length, 1);

    final scheduleId = await fixture.addSchedule(id: 30, title: 'SHORT EVENT', duration: const Duration(minutes: 15));
    final between = await fixture.schedules.betweenUtc(
      DateTime(2026, 10, 20).toUtc(),
      DateTime(2026, 10, 21).toUtc(),
    );
    expect(between.map((s) => s.id), contains(scheduleId));

    final archiveFile = await fixture.writeNotesArchive(notes: [fixture.noteJson(id: 999999)]);
    expect(archiveFile.existsSync(), isTrue);
    final archive = ZipDecoder().decodeBytes(archiveFile.readAsBytesSync());
    final entry = archive.files.singleWhere((f) => f.name == 'notes.json');
    final decoded = jsonDecode(utf8.decode(entry.content as List<int>)) as List<dynamic>;
    expect(decoded.single['id'], 999999);

    final singleFile = await fixture.writeSingleObjectArchive();
    final singleArchive = ZipDecoder().decodeBytes(singleFile.readAsBytesSync());
    final singleEntry = singleArchive.files.singleWhere((f) => f.name == 'single.json');
    expect(jsonDecode(utf8.decode(singleEntry.content as List<int>)), isA<Map<String, dynamic>>());

    final malformed = await fixture.writeMalformedArchive();
    // package:archive decodes junk to an empty archive instead of throwing;
    // the current restore loop therefore silently no-ops on malformed input.
    expect(ZipDecoder().decodeBytes(malformed.readAsBytesSync()).files, isEmpty);
  });
}
