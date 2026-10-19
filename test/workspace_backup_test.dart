import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/workspace_snapshot.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/phase1_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();
  final password = base64Encode(
    List.generate(24, (_) => Random.secure().nextInt(256)),
  );
  late BackupService service;
  late int privateId;
  setUpAll(() async {
    await fixture.open();
    final note = await fixture.addNote(id: 101, pinned: true);
    privateId = await fixture.addNote(id: 102, locked: true);
    await fixture.addAttachment(noteId: note, sortIndex: 0);
    await fixture.addAttachment(noteId: privateId, sortIndex: 1);
    final task = await fixture.addTask(
      id: 201,
      noteId: note,
      subtasks: ['one', 'two'],
      completedSubtasks: {1},
      reminderAt: DateTime.utc(2026, 11),
    );
    await fixture.addSchedule(id: 301, noteId: privateId);
    await fixture.drift.customStatement(
      "INSERT INTO task_labels (id,name,color,created_at,updated_at) VALUES (401,'fixture','#abcdef',1,1)",
    );
    await fixture.drift.customStatement(
      'INSERT INTO task_label_links (task_id,label_id) VALUES (?,401)',
      [task],
    );
    await fixture.privacy.prefs.setInt('theme_mode', 2);
    await fixture.privacy.prefs.setString('app_pin', 'excluded-fixture-value');
    service = BackupService(
      fixture.privacy.repo,
      database: AppDatabase.instance,
      productivity: fixture.drift,
      preferences: fixture.privacy.prefs,
      authorization: fixture.privacy.authorization,
    );
  });
  tearDownAll(fixture.close);

  Future<void> authorize() async {
    await fixture.privacy.authorization.authorize(
      noteIds: [privateId],
      operation: NoteOperation.export,
      authenticate: () async => true,
    );
  }

  test(
    'service boundary denies private export and summary enumeration without export grant',
    () async {
      await expectLater(
        service.createWorkspaceBackup(passphrase: password),
        throwsA(isA<NoteAccessDenied>()),
      );
      await expectLater(service.listNotes(), throwsA(isA<NoteAccessDenied>()));
    },
  );
  test(
    'F03: full authenticated snapshot contains all actual entities, relationships and bytes',
    () async {
      await authorize();
      await fixture.privacy.repo.deleteNote(101);
      final artifact = await service.createWorkspaceBackup(
        passphrase: password,
      );
      try {
        final encrypted = await artifact.file.readAsBytes();
        expect(
          utf8.decode(encrypted, allowMalformed: true).contains('NOTE BODY'),
          isFalse,
        );
        final snapshot = await WorkspaceSnapshot.decode(
          await BackupArchive.open(encrypted, password),
        );
        expect(snapshot.counts, {
          'notes': 2,
          'attachments': 2,
          'tasks': 1,
          'task_subtasks': 2,
          'schedules': 1,
          'reminders': 1,
          'task_labels': 1,
          'task_label_links': 1,
        });
        expect(snapshot.preferences, {'theme_mode': 2});
        expect(snapshot.tables['notes']!.first['is_deleted'], 1);
        expect(snapshot.tables['task_subtasks']!.last['is_completed'], 1);
        expect(snapshot.tables['schedules']!.single['note_id'], privateId);
        expect(snapshot.tables['notes']!.last['is_locked'], 1);
        expect(
          snapshot.tables['tasks']!.single.containsKey('notification_id'),
          isFalse,
        );
        for (final row in snapshot.tables['attachments']!) {
          expect(
            utf8.decode(snapshot.media[row['path']]!),
            'SYNTHETIC ATTACHMENT',
          );
        }
        final outputs = Directory('${fixture.directory}/backup-output');
        expect(
          (await outputs.list().toList()).every(
            (file) => file.path.endsWith('.nblbackup'),
          ),
          isTrue,
        );
      } finally {
        await artifact.file.delete();
        await fixture.privacy.repo.restoreDeletedNote(101);
      }
    },
  );
  test(
    'single-note export is encrypted and explicitly limited in scope',
    () async {
      final artifact = await service.createWorkspaceBackup(
        passphrase: password,
        noteId: 101,
      );
      try {
        final snapshot = await WorkspaceSnapshot.decode(
          await BackupArchive.open(await artifact.file.readAsBytes(), password),
        );
        expect(snapshot.scope, 'note');
        expect(snapshot.counts['notes'], 1);
        expect(snapshot.counts['attachments'], 1);
        expect(snapshot.tables['tasks'], isEmpty);
        expect(snapshot.preferences, isEmpty);
      } finally {
        await artifact.file.delete();
      }
    },
  );

  test('missing legacy media prevents a misleading complete export', () async {
    final row = (await fixture.noteRows()).first;
    final attachment = (await fixture.privacy.repo.listAttachments(
      row['id'] as int,
    )).single;
    final file = File(attachment.localPath);
    final held = '${file.path}.held';
    await file.rename(held);
    try {
      await expectLater(
        service.createWorkspaceBackup(passphrase: password),
        throwsFormatException,
      );
    } finally {
      await File(held).rename(file.path);
    }
  });

  test(
    'workspace writers wait for the snapshot boundary across both databases',
    () async {
      final note = (await fixture.privacy.repo.getNote(101))!;
      Future<void>? noteWrite;
      Future<void>? taskWrite;
      final artifact = await service.createWorkspaceBackup(
        passphrase: password,
        onProgress: (stage) {
          if (stage == 'Reading workspace') {
            noteWrite = fixture.privacy.repo.updateNote(
              note.copyWith(contentPlain: 'queued body'),
            );
            taskWrite = fixture.tasks.toggleComplete(201, true);
          }
        },
      );
      try {
        await noteWrite;
        await taskWrite;
        final snapshot = await WorkspaceSnapshot.decode(
          await BackupArchive.open(await artifact.file.readAsBytes(), password),
        );
        expect(snapshot.tables['tasks']!.single['is_completed'], 0);
        expect(
          snapshot.tables['notes']!.first['content_plain'] == note.contentPlain,
          isTrue,
        );
        expect((await fixture.tasks.getTask(201))!.isCompleted, isTrue);
        expect(
          (await fixture.privacy.repo.getNote(101))!.contentPlain,
          'queued body',
        );
      } finally {
        await artifact.file.delete();
      }
    },
  );

  test(
    'cancellation and authorization revocation never publish an artifact',
    () async {
      await authorize();
      final token = BackupCancellation();
      await expectLater(
        service.createWorkspaceBackup(
          passphrase: password,
          cancellation: token,
          onProgress: (stage) {
            if (stage == 'Encrypting backup') {
              token.cancel();
            }
          },
        ),
        throwsA(isA<BackupCanceled>()),
      );
      await expectLater(
        service.createWorkspaceBackup(
          passphrase: password,
          onProgress: (stage) {
            if (stage == 'Verifying encrypted backup') {
              fixture.privacy.authorization.relock();
            }
          },
        ),
        throwsA(isA<NoteAccessDenied>()),
      );
      expect(
        await Directory('${fixture.directory}/backup-output').list().length,
        0,
      );
      expect(await fixture.noteRowCount(), 2);
    },
  );
}
