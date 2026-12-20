import 'package:digital_memory/core/services/pin_store.dart';
import 'package:digital_memory/core/services/restore_journal.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/workspace_restore.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/phase1_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = Phase1Fixture();
  final password = base64Encode(
    List.generate(24, (_) => Random.secure().nextInt(256)),
  );
  late BackupArtifact archive;
  late BackupArtifact privateArchive;
  late Directory artifacts;
  late File legacyList, legacySingle;
  late Directory target;
  late AppDatabase notes;
  late AppDriftDatabase productivity;
  late SharedPreferences preferences;
  late NoteAuthorization authorization;
  late WorkspaceRestore restore;
  setUpAll(() async {
    artifacts = await Directory.systemTemp.createTemp(
      'noteable-restore-artifacts-',
    );
    await source.open();
    final note = await source.addNote(id: 101);
    await source.addAttachment(noteId: note);
    final task = await source.addTask(
      id: 201,
      noteId: note,
      subtasks: ['a', 'b'],
      completedSubtasks: {1},
      reminderAt: DateTime.utc(2030),
    );
    await source.addSchedule(id: 301, noteId: note);
    await source.drift.customStatement(
      "INSERT INTO task_labels(id,name,color,created_at,updated_at) VALUES(401,'label','#abcdef',1,1)",
    );
    await source.drift.customStatement(
      'INSERT INTO task_label_links(task_id,label_id) VALUES(?,401)',
      [task],
    );
    await source.privacy.prefs.setString('locale', 'fr');
    archive = await BackupService(
      source.privacy.repo,
      database: AppDatabase.instance,
      productivity: source.drift,
      preferences: source.privacy.prefs,
      authorization: source.privacy.authorization,
    ).createWorkspaceBackup(passphrase: password);
    archive = BackupArtifact(
      await archive.file.copy('${artifacts.path}/source.nblbackup'),
      archive.counts,
      archive.mediaBytes,
    );
    final privateId = await source.addNote(
      id: 777,
      locked: true,
      body: 'synthetic protected fixture',
    );
    await source.addAttachment(noteId: privateId, sortIndex: 1);
    await source.privacy.authorization.authorize(
      noteIds: [privateId],
      operation: NoteOperation.export,
      authenticate: () async => true,
    );
    final encrypted = await BackupService(
      source.privacy.repo,
      database: AppDatabase.instance,
      productivity: source.drift,
      preferences: source.privacy.prefs,
      authorization: source.privacy.authorization,
    ).createWorkspaceBackup(passphrase: password);
    privateArchive = BackupArtifact(
      await encrypted.file.copy('${artifacts.path}/protected.nblbackup'),
      encrypted.counts,
      encrypted.mediaBytes,
    );
    legacyList = await (await source.writeNotesArchive(
      notes: [source.noteJson(id: 999999)],
    )).copy('${artifacts.path}/legacy-list.zip');
    legacySingle = await (await source.writeSingleObjectArchive(
      note: source.noteJson(id: 888888),
    )).copy('${artifacts.path}/legacy-single.zip');
    await source
        .close(); // Only portable artifacts survive; source DB/media are gone.
  });
  setUp(() async {
    WorkspaceAccess.recoveryRequired.value = false;
    FlutterSecureStorage.setMockInitialValues({});
    target = await Directory.systemTemp.createTemp('noteable-restore-target-');
    notes = AppDatabase.inDirectory(target.path);
    productivity = AppDriftDatabase.inDirectory(target.path);
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    authorization = NoteAuthorization();
    restore = WorkspaceRestore(
      database: notes,
      productivity: productivity,
      preferences: preferences,
      authorization: authorization,
    );
  });
  tearDown(() async {
    authorization.dispose();
    await notes.close();
    await productivity.close();
    await target.delete(recursive: true);
  });
  tearDownAll(() => artifacts.delete(recursive: true));

  test(
    'startup retries an interrupted rollback before normal readers can resume',
    () async {
      await preferences.setString('locale', 'en');
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        onProgress: (stage) async {
          if (stage == 'between databases') {
            await (await notes.db).execute(
              "CREATE TRIGGER fixture_no_delete BEFORE DELETE ON notes BEGIN SELECT RAISE(ABORT,'fixture storage fault'); END",
            );
            throw const FileSystemException('Injected storage failure');
          }
        },
      );
      expect(result.status, RestoreStatus.recoveryRequired);
      expect(WorkspaceAccess.recoveryRequired.value, isTrue);
      await expectLater(
        NoteRepository(notes).listNotes(),
        throwsA(isA<WorkspaceRecoveryRequired>()),
      );
      await (await notes.db).execute('DROP TRIGGER fixture_no_delete');
      await notes.close();
      await productivity.close();
      expect(await RestoreRecovery.recover(target, preferences), isTrue);
      expect(WorkspaceAccess.recoveryRequired.value, isFalse);
      notes = AppDatabase.inDirectory(target.path);
      productivity = AppDriftDatabase.inDirectory(target.path);
      expect(await NoteRepository(notes).listNotes(), isEmpty);
      expect(
        await productivity.customSelect('SELECT * FROM tasks').get(),
        isEmpty,
      );
      expect(preferences.getString('locale'), 'en');
    },
  );

  test(
    'canceling after the first database commit rolls back and never reports success',
    () async {
      final token = BackupCancellation();
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        cancellation: token,
        onProgress: (stage) {
          if (stage == 'between databases') token.cancel();
        },
      );
      expect(result.status, RestoreStatus.canceled);
      expect(result.importedTotal, 0);
      expect(result.failed, isEmpty);
      expect(await NoteRepository(notes).listNotes(), isEmpty);
      expect(
        await productivity.customSelect('SELECT * FROM tasks').get(),
        isEmpty,
      );
    },
  );

  test(
    'F02: complete snapshot inserts into empty target and maps every relationship',
    () async {
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        mode: RestoreMode.clean,
      );
      expect(result.status, RestoreStatus.completed);
      expect(result.imported, {
        'notes': 1,
        'attachments': 1,
        'tasks': 1,
        'task_subtasks': 2,
        'schedules': 1,
        'reminders': 1,
        'task_labels': 1,
        'task_label_links': 1,
      });
      final id = result.idMaps['notes']![101]!;
      final repo = NoteRepository(notes, authorization: authorization);
      expect((await repo.getNote(id))!.contentPlain, 'NOTE BODY');
      final attachment = (await repo.listAttachments(id)).single;
      expect(
        await File(attachment.localPath).readAsString(),
        'SYNTHETIC ATTACHMENT',
      );
      expect(
        (await productivity.customSelect('SELECT * FROM tasks').get())
            .single
            .data['note_id'],
        id,
      );
      expect(
        (await productivity.customSelect('SELECT * FROM schedules').get())
            .single
            .data['note_id'],
        id,
      );
      expect(
        (await productivity
                .customSelect(
                  'SELECT * FROM task_subtasks WHERE is_completed=1',
                )
                .get())
            .length,
        1,
      );
      expect(preferences.getString('locale'), 'fr');
      await notes.close();
      expect((await repo.getNote(id))!.contentPlain, 'NOTE BODY');
    },
  );
  test(
    'merge never overwrites colliding IDs and clean mode never clears an existing workspace',
    () async {
      await (await notes.db).insert('notes', {
        'id': 101,
        'title': 'existing',
        'content_json': '[]',
        'created_at': 1,
        'updated_at': 1,
      });
      final denied = await restore.restore(
        archive.file,
        passphrase: password,
        mode: RestoreMode.clean,
      );
      expect(denied.status, RestoreStatus.failed);
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        mode: RestoreMode.merge,
      );
      expect(result.status, RestoreStatus.completed);
      expect(result.idMaps['notes']![101] != 101, isTrue);
      expect((await NoteRepository(notes).getNote(101))!.title, 'existing');
      expect((await (await notes.db).query('notes')).length, 2);
    },
  );
  test(
    'wrong password and cancellation leave both databases unchanged',
    () async {
      final wrong = await restore.restore(
        archive.file,
        passphrase: '${password}wrong',
      );
      expect(wrong.status, RestoreStatus.failed);
      final canceled = BackupCancellation()..cancel();
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        cancellation: canceled,
      );
      expect(result.status, RestoreStatus.canceled);
      expect(await (await notes.db).query('notes'), isEmpty);
      expect(
        await productivity.customSelect('SELECT * FROM tasks').get(),
        isEmpty,
      );
    },
  );
  for (final stage in [
    'before staging',
    'during media staging',
    'after validation',
    'during note writes',
    'between databases',
    'before media publication',
    'before verification',
  ]) {
    test(
      'rollback preserves the pre-import workspace after fault: $stage',
      () async {
        await (await notes.db).insert('notes', {
          'id': 901,
          'title': 'retain',
          'content_json': '[]',
          'created_at': 1,
          'updated_at': 1,
        });
        await preferences.setString('locale', 'en');
        final result = await restore.restore(
          archive.file,
          passphrase: password,
          onProgress: (value) {
            if (value == stage) {
              throw const FileSystemException('Injected I/O failure');
            }
          },
        );
        expect(result.status, RestoreStatus.failed);
        final rows = await (await notes.db).query('notes');
        expect(rows.length, 1);
        expect(rows.single['title'], 'retain');
        expect(
          await productivity.customSelect('SELECT * FROM tasks').get(),
          isEmpty,
        );
        expect(preferences.getString('locale'), 'en');
        expect(
          await Directory('${target.path}/media').exists()
              ? await Directory('${target.path}/media').list().length
              : 0,
          0,
        );
      },
    );
  }
  test(
    'legacy list and single-object ZIPs import safely as notes-only snapshots',
    () async {
      for (final file in [legacyList, legacySingle]) {
        final info = await restore.inspect(file);
        expect(info.legacy, isTrue);
        final result = await restore.restore(file);
        expect(result.status, RestoreStatus.completed);
        expect(result.imported['notes'], 1);
        expect(result.mediaCount, 0);
        expect(
          result.warnings.any((warning) => warning.contains('notes-only')),
          isTrue,
        );
      }
      expect((await (await notes.db).query('notes')).length, 2);
    },
  );

  test(
    'fresh-device private restore requires target PIN and an authenticated session',
    () async {
      final pins = PinStore(preferences);
      expect(await pins.hasPin(), isFalse);
      final denied = await restore.restore(
        privateArchive.file,
        passphrase: password,
      );
      expect(denied.status, RestoreStatus.failed);
      expect(denied.imported, isEmpty);
      expect(await (await notes.db).query('notes'), isEmpty);
      await pins.setPin('683924');
      expect(await authorization.authorizeRestore(() async => false), isFalse);
      expect(
        (await restore.restore(
          privateArchive.file,
          passphrase: password,
        )).status,
        RestoreStatus.failed,
      );
      expect(
        await authorization.authorizeRestore(() => pins.verifyPin('683924')),
        isTrue,
      );
      final result = await restore.restore(
        privateArchive.file,
        passphrase: password,
        mode: RestoreMode.clean,
      );
      expect(result.status, RestoreStatus.completed);
      final id = result.idMaps['notes']![777]!;
      final repo = NoteRepository(notes, authorization: authorization);
      await expectLater(repo.getNote(id), throwsA(isA<NoteAccessDenied>()));
      await authorization.authorize(
        noteIds: [id],
        operation: NoteOperation.read,
        authenticate: () => pins.verifyPin('683924'),
      );
      expect((await repo.getNote(id))!.isLocked, isTrue);
      expect((await repo.listAttachments(id)).length, 1);
      authorization.relock();
      await expectLater(repo.getNote(id), throwsA(isA<NoteAccessDenied>()));
    },
  );

  test(
    'private restore rolls back when its session is revoked between databases',
    () async {
      final pins = PinStore(preferences);
      await pins.setPin('683924');
      await authorization.authorizeRestore(() => pins.verifyPin('683924'));
      final result = await restore.restore(
        privateArchive.file,
        passphrase: password,
        onProgress: (stage) {
          if (stage == 'between databases') {
            authorization.relock();
          }
        },
      );
      expect(result.status, RestoreStatus.failed);
      expect(await (await notes.db).query('notes'), isEmpty);
      expect(
        await productivity.customSelect('SELECT * FROM tasks').get(),
        isEmpty,
      );
      expect(await pins.hasPin(), isTrue);
    },
  );

  test(
    'clean restore rolls portable preferences back after their writes fail verification',
    () async {
      await preferences.setString('locale', 'en');
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        mode: RestoreMode.clean,
        onProgress: (stage) {
          if (stage == 'before verification') {
            throw const FileSystemException('Injected');
          }
        },
      );
      expect(result.status, RestoreStatus.failed);
      expect(preferences.getString('locale'), 'en');
      expect(await (await notes.db).query('notes'), isEmpty);
    },
  );

  test(
    'durable completion remains completed when its acknowledgement path fails',
    () async {
      final result = await restore.restore(
        archive.file,
        passphrase: password,
        onProgress: (stage) {
          if (stage == 'after completion journal commit') {
            throw const FileSystemException('Injected acknowledgement loss');
          }
        },
      );
      expect(result.status, RestoreStatus.completed);
      expect(result.warnings, isNotEmpty);
      await notes.close();
      await productivity.close();
      expect(await RestoreRecovery.recover(target, preferences), isTrue);
      notes = AppDatabase.inDirectory(target.path);
      productivity = AppDriftDatabase.inDirectory(target.path);
      expect((await (await notes.db).query('notes')).length, 1);
      expect(
        (await productivity.customSelect('SELECT * FROM tasks').get()).length,
        1,
      );
    },
  );

  test(
    'merge allocation avoids IDs referenced by pre-existing dangling links',
    () async {
      await productivity.customStatement(
        "INSERT INTO tasks(id,title,is_completed,priority,sort_index,note_id,created_at,updated_at) VALUES(201,'existing',0,2,0,5000,1,1)",
      );
      final result = await restore.restore(archive.file, passphrase: password);
      expect(result.status, RestoreStatus.completed);
      expect(result.idMaps['notes']![101]! > 5000, isTrue);
      expect(await NoteRepository(notes).getNote(5000), isNull);
      expect(
        (await productivity
                .customSelect('SELECT note_id FROM tasks WHERE id=201')
                .getSingle())
            .data['note_id'],
        5000,
      );
    },
  );
}
