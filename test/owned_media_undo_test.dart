import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/phase1_fixtures.dart';

Future<List<int>> digest(File file) async {
  final sink = Sha256().newHashSink();
  await for (final chunk in file.openRead()) {
    sink.add(chunk);
  }
  sink.close();
  return (await sink.hash()).bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();
  setUpAll(fixture.open);
  tearDownAll(fixture.close);

  test(
    'F05: all supported media types survive loss of temporary sources',
    () async {
      final note = await fixture.addNote();
      final entries = <AttachmentEntity>[];
      final sources = <File>[];
      final digests = <List<int>>[];
      for (final type in ['image', 'pdf', 'audio', 'video', 'file']) {
        final source = File(p.join(fixture.directory, 'picker-$type.bin'));
        await source.writeAsBytes(List.generate(8193, (i) => i % 251));
        sources.add(source);
        digests.add(await digest(source));
        entries.add(
          AttachmentEntity(
            id: null,
            noteId: note,
            name: '../display-$type.bin',
            localPath: source.path,
            extension: 'bin',
            type: type,
            sortIndex: entries.length,
          ),
        );
      }
      await fixture.privacy.repo.replaceAttachments(
        noteId: note,
        attachments: entries,
      );
      for (final source in sources) {
        await source.delete();
      }
      final saved = await fixture.privacy.repo.listAttachments(note);
      expect(saved.length, 5);
      for (var i = 0; i < saved.length; i++) {
        expect(await File(saved[i].localPath).exists(), isTrue);
        expect(
          p.isWithin(p.join(fixture.directory, 'media'), saved[i].localPath),
          isTrue,
        );
        expect(await digest(File(saved[i].localPath)), digests[i]);
        expect(saved[i].name, entries[i].name);
      }
    },
  );

  test(
    'missing attachment source fails without replacing existing metadata',
    () async {
      final note = await fixture.addNote();
      await fixture.addAttachment(noteId: note);
      final before = await fixture.privacy.repo.listAttachments(note);
      await expectLater(
        fixture.privacy.repo.replaceAttachments(
          noteId: note,
          attachments: [
            before.single.copyWith(
              localPath: p.join(fixture.directory, 'absent.bin'),
            ),
          ],
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        (await fixture.privacy.repo.listAttachments(note)).single.localPath,
        before.single.localPath,
      );
    },
  );

  test(
    'F04: deletion retains identity, media and cross-database links for idempotent Undo',
    () async {
      final id = await fixture.addNote();
      await fixture.addAttachment(noteId: id);
      final task = await fixture.addTask(
        noteId: id,
        subtasks: ['step'],
        completedSubtasks: {0},
      );
      final schedule = await fixture.addSchedule(noteId: id);
      await fixture.reminders.insert(
        ownerType: 'note',
        ownerId: id,
        fireAtUtc: Phase1Fixture.epoch(500),
      );
      final before = (await fixture.privacy.repo.listAttachments(id)).single;
      await fixture.privacy.repo.deleteNote(id);
      expect(await fixture.privacy.repo.getNote(id), isNull);
      expect(
        (await fixture.privacy.repo.listNotes()).any((note) => note.id == id),
        isFalse,
      );
      expect(await fixture.privacy.repo.restoreDeletedNote(id), isTrue);
      expect(await fixture.privacy.repo.restoreDeletedNote(id), isFalse);
      expect((await fixture.privacy.repo.getNote(id))!.id, id);
      expect(
        (await fixture.privacy.repo.listAttachments(id)).single.localPath,
        before.localPath,
      );
      expect(await File(before.localPath).exists(), isTrue);
      expect((await fixture.tasks.getTask(task))!.noteId, id);
      expect(
        (await fixture.tasks.subtasksFor(task)).single.isCompleted,
        isTrue,
      );
      expect((await fixture.schedules.getSchedule(schedule))!.noteId, id);
      expect(
        (await fixture.reminders.forOwner(
          ownerType: 'note',
          ownerId: id,
        )).length,
        1,
      );
    },
  );

  test(
    'locked Undo requires current delete authorization after relock',
    () async {
      final id = await fixture.addNote(locked: true);
      await fixture.privacy.authorization.authorize(
        noteIds: [id],
        operation: NoteOperation.delete,
        authenticate: () async => true,
      );
      await fixture.privacy.repo.deleteNote(id);
      fixture.privacy.authorization.relock();
      await expectLater(
        fixture.privacy.repo.restoreDeletedNote(id),
        throwsA(isA<NoteAccessDenied>()),
      );
      expect(await fixture.privacy.repo.getNote(id), isNull);
    },
  );

  test(
    'normal updates never insert absent IDs and copyWith can explicitly clear identity',
    () async {
      final id = await fixture.addNote();
      final note = (await fixture.privacy.repo.getNote(id))!;
      expect(note.copyWith(id: null).id, isNull);
      await expectLater(
        fixture.privacy.repo.updateNote(note.copyWith(id: 999999)),
        throwsStateError,
      );
      final copyId = await fixture.privacy.repo.insertNote(
        note.copyWith(id: null),
      );
      expect(copyId != id, isTrue);
      expect((await fixture.privacy.repo.getNote(id))!.id, id);
      expect(
        (await fixture.privacy.repo.getNote(copyId))!.contentJson ==
            note.contentJson,
        isTrue,
      );
      expect(
        (await (await AppDatabase.instance.db).query(
          'notes',
          where: 'id = ?',
          whereArgs: [999999],
        )),
        isEmpty,
      );
    },
  );
  test('failed attachment SQL rolls back note edits and owned copies', () async {
    final id = await fixture.addNote(title: 'before');
    final db = await AppDatabase.instance.db;
    final source = File(p.join(fixture.directory, 'failing-picker.bin'));
    await source.writeAsBytes([1, 2, 3]);
    final note = (await fixture.privacy.repo.getNote(id))!;
    await db.execute(
      "CREATE TRIGGER reject_media BEFORE INSERT ON attachments BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    try {
      await expectLater(
        fixture.privacy.repo
            .saveNoteWithAttachments(note.copyWith(title: 'after'), [
              AttachmentEntity(
                id: null,
                noteId: id,
                name: 'a.bin',
                localPath: source.path,
                extension: 'bin',
                type: 'file',
                sortIndex: 0,
              ),
            ]),
        throwsA(isA<Exception>()),
      );
    } finally {
      await db.execute('DROP TRIGGER reject_media');
    }
    expect((await fixture.privacy.repo.getNote(id))!.title, 'before');
    expect(await fixture.privacy.repo.listAttachments(id), isEmpty);
    expect(await source.exists(), isTrue);
    final media = Directory(p.join(fixture.directory, 'media'));
    final allReferences = (await db.query(
      'attachments',
    )).map((row) => row['path']).toSet();
    expect(
      (await media.list().toList()).every(
        (f) => allReferences.contains(f.path),
      ),
      isTrue,
    );
  });

  test('Undo survives database close/reopen', () async {
    final id = await fixture.addNote();
    await fixture.privacy.repo.deleteNote(id);
    await AppDatabase.instance.close();
    expect(await fixture.privacy.repo.getNote(id), isNull);
    expect(await fixture.privacy.repo.restoreDeletedNote(id), isTrue);
    await AppDatabase.instance.close();
    expect((await fixture.privacy.repo.getNote(id))!.id, id);
  });
  test(
    'normalized aliases never cause deletion of referenced owned media',
    () async {
      final id = await fixture.addNote();
      await fixture.addAttachment(noteId: id, sortIndex: 76);
      final initial = await fixture.privacy.repo.listAttachments(id);
      await fixture.privacy.repo.replaceAttachments(
        noteId: id,
        attachments: initial,
      );
      final owned = (await fixture.privacy.repo.listAttachments(id)).single;
      final alias =
          '${p.dirname(owned.localPath)}${p.separator}.${p.separator}${p.basename(owned.localPath)}';
      final db = await AppDatabase.instance.db;
      await db.update(
        'attachments',
        {'path': alias},
        where: 'id = ?',
        whereArgs: [owned.id],
      );
      await fixture.privacy.repo.replaceAttachments(
        noteId: id,
        attachments: await fixture.privacy.repo.listAttachments(id),
      );
      expect(
        await File(
          (await fixture.privacy.repo.listAttachments(id)).single.localPath,
        ).exists(),
        isTrue,
      );
    },
  );

  test(
    'unavailable persisted legacy reference does not discard body edits',
    () async {
      final id = await fixture.addNote();
      await fixture.addAttachment(noteId: id, sortIndex: 77);
      final media = await fixture.privacy.repo.listAttachments(id);
      await File(media.single.localPath).delete();
      final note = (await fixture.privacy.repo.getNote(id))!;
      await fixture.privacy.repo.saveNoteWithAttachments(
        note.copyWith(contentPlain: 'new body'),
        media,
      );
      expect(
        (await fixture.privacy.repo.getNote(id))!.contentPlain,
        'new body',
      );
      expect(
        (await fixture.privacy.repo.listAttachments(id)).single.localPath,
        media.single.localPath,
      );
      expect(await File(media.single.localPath).exists(), isFalse);
    },
  );
}
