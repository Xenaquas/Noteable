import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/core/services/encrypted_backup_destination.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/owned_media_store.dart';
import 'package:digital_memory/core/services/pin_store.dart';
import 'package:digital_memory/core/services/restore_journal.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/core/services/workspace_restore.dart';
import 'package:digital_memory/core/services/workspace_snapshot.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/presentation/views/about/privacy_security_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/phase1_fixtures.dart';

class _ThrowingFilePicker extends FilePicker {
  _ThrowingFilePicker(this.error);
  final Object error;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    throw error;
  }
}

Future<String> _sha256Hex(File file) async => (await OwnedMediaStore.digest(
  file,
)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Future<Map<String, int>> _tableCounts(
  AppDatabase notes,
  AppDriftDatabase drift,
) async {
  final db = await notes.db;
  final result = <String, int>{};
  for (final table in WorkspaceSnapshot.schemas.keys) {
    result[table] = table == 'notes' || table == 'attachments'
        ? (await db.rawQuery('SELECT COUNT(*) AS c FROM $table')).single['c']
              as int
        : (await drift
                      .customSelect('SELECT COUNT(*) AS c FROM $table')
                      .getSingle())
                  .data['c']
              as int;
  }
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 04A UI copy alignment (.nblbackup)', () {
    testWidgets(
      'PrivacySecurityScreen displays .nblbackup and never stale .nhbackup copy',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: PrivacySecurityScreen()),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('.nblbackup'),
          200,
          scrollable: find.byType(Scrollable),
        );

        expect(find.textContaining('.nblbackup'), findsOneWidget);
        expect(find.textContaining('.nhbackup'), findsNothing);
      },
    );
  });

  group('Phase 04A durable backup, denial, crash recovery, and integrity', () {
    final password = base64Encode(
      List.generate(24, (_) => Random.secure().nextInt(256)),
    );
    late Directory artifacts;
    late File validArchive;
    late Map<String, int> expectedSourceCounts;
    late List<String> expectedAttachmentHashes;
    late Directory targetDir;
    late AppDatabase targetNotes;
    late AppDriftDatabase targetDrift;
    late SharedPreferences targetPrefs;
    late NoteAuthorization targetAuth;
    late WorkspaceRestore restore;

    const notePublicCreatedAt = 1893456000000;
    const notePublicUpdatedAt = 1893456123000;
    const notePrivateCreatedAt = 1893457000000;
    const notePrivateUpdatedAt = 1893457456000;
    const scheduleStartAt = 1893460000;
    const scheduleEndAt = 1893463600;
    const taskDueAt = 1893465000;

    setUpAll(() async {
      artifacts = await Directory.systemTemp.createTemp(
        'notehaven-phase04a-artifacts-',
      );
      final source = Phase1Fixture();
      await source.open();
      try {
        final db = await AppDatabase.instance.db;
        final srcRoot = await AppDatabase.instance.directory;
        final store = OwnedMediaStore(documents: () async => srcRoot);

        // Public note + attachment
        await db.insert('notes', {
          'id': 101,
          'title': 'Synthetic Public Note 04A',
          'category': 'Personal',
          'content_json': jsonEncode([
            {'insert': 'Synthetic public body 04A\n'},
          ]),
          'content_plain': 'Synthetic public body 04A',
          'is_locked': 0,
          'is_pinned': 1,
          'created_at': notePublicCreatedAt,
          'updated_at': notePublicUpdatedAt,
        });
        final publicTmp = File(p.join(srcRoot.path, 'pub-04a.txt'));
        await publicTmp.writeAsBytes(
          List.generate(512, (i) => (i * 7 + 3) % 256),
          flush: true,
        );
        final publicOwned = await store.importFile(
          publicTmp.path,
          extension: 'txt',
        );
        await publicTmp.delete();
        await db.insert('attachments', {
          'id': 11,
          'note_id': 101,
          'type': 'file',
          'path': publicOwned,
          'name': 'public-04a.txt',
          'mime': 'text/plain',
          'sort_index': 0,
          'created_at': notePublicCreatedAt,
        });

        // Locked private note + attachment
        await db.insert('notes', {
          'id': 202,
          'title': 'Synthetic Private Note 04A',
          'category': 'Private',
          'content_json': jsonEncode([
            {'insert': 'Synthetic locked secret body 04A\n'},
          ]),
          'content_plain': 'Synthetic locked secret body 04A',
          'is_locked': 1,
          'is_pinned': 0,
          'created_at': notePrivateCreatedAt,
          'updated_at': notePrivateUpdatedAt,
        });
        final privateTmp = File(p.join(srcRoot.path, 'priv-04a.bin'));
        await privateTmp.writeAsBytes(
          List.generate(768, (i) => (i * 13 + 11) % 256),
          flush: true,
        );
        final privateOwned = await store.importFile(
          privateTmp.path,
          extension: 'bin',
        );
        await privateTmp.delete();
        await db.insert('attachments', {
          'id': 12,
          'note_id': 202,
          'type': 'file',
          'path': privateOwned,
          'name': 'private-04a.bin',
          'mime': 'application/octet-stream',
          'sort_index': 1,
          'created_at': notePrivateCreatedAt,
        });

        // Linked task + subtasks + label + link + linked/unlinked schedules + reminders
        await source.drift.customStatement(
          "INSERT INTO tasks(id,title,description,is_completed,priority,sort_index,note_id,due_at,reminder_at,created_at,updated_at) "
          "VALUES(301,'Synthetic Task 04A','linked to public note',0,2,1,101,$taskDueAt,${taskDueAt - 300},1893455000,1893455100)",
        );
        await source.drift.customStatement(
          "INSERT INTO task_subtasks(id,task_id,title,is_completed,sort_index,created_at,updated_at) "
          "VALUES(401,301,'done step',1,0,1893455000,1893455100),(402,301,'open step',0,1,1893455000,1893455100)",
        );
        await source.drift.customStatement(
          "INSERT INTO task_labels(id,name,color,created_at,updated_at) "
          "VALUES(701,'Phase04A','#3a7d6c',1893455000,1893455100)",
        );
        await source.drift.customStatement(
          'INSERT INTO task_label_links(task_id,label_id) VALUES(301,701)',
        );
        await source.drift.customStatement(
          "INSERT INTO schedules(id,title,start_at,end_at,is_all_day,note_id,location,created_at,updated_at) "
          "VALUES(501,'Locked Linked Event 04A',$scheduleStartAt,$scheduleEndAt,0,202,'vault-room',1893455000,1893455100),"
          "(502,'Public Unlinked Event 04A',$scheduleStartAt,$scheduleEndAt,0,NULL,'open-room',1893455000,1893455100)",
        );
        await source.drift.customStatement(
          "INSERT INTO reminders(id,owner_type,owner_id,fire_at,status,created_at,updated_at) "
          "VALUES(601,'task',301,${taskDueAt - 300},0,1893455000,1893455100),"
          "(602,'schedule',501,${scheduleStartAt - 300},0,1893455000,1893455100),"
          "(603,'note',202,${scheduleStartAt - 600},0,1893455000,1893455100)",
        );

        await source.privacy.prefs.setString('locale', 'fr');
        await source.privacy.prefs.setDouble('font_size_scale', 1.15);
        await source.privacy.prefs.setString('attachments_sort', 'nameAz');
        await source.privacy.prefs.setString('focus_sort', 'priority');

        expectedSourceCounts = await _tableCounts(
          AppDatabase.instance,
          source.drift,
        );
        expectedAttachmentHashes = [
          await _sha256Hex(File(publicOwned)),
          await _sha256Hex(File(privateOwned)),
        ];

        await source.privacy.authorization.authorize(
          noteIds: [202],
          operation: NoteOperation.export,
          authenticate: () async => true,
        );
        final artifact = await BackupService(
          source.privacy.repo,
          database: AppDatabase.instance,
          productivity: source.drift,
          preferences: source.privacy.prefs,
          authorization: source.privacy.authorization,
        ).createWorkspaceBackup(passphrase: password);

        expect(artifact.file.path, endsWith('.nblbackup'));
        final rawCipher = await artifact.file.readAsBytes();
        final decodedLossy = utf8.decode(rawCipher, allowMalformed: true);
        expect(decodedLossy, isNot(contains('Synthetic Public Note 04A')));
        expect(
          decodedLossy,
          isNot(contains('Synthetic locked secret body 04A')),
        );

        validArchive = await artifact.file.copy(
          p.join(artifacts.path, 'phase04a-source.nblbackup'),
        );
      } finally {
        await source.close();
      }
    });

    setUp(() async {
      WorkspaceAccess.recoveryRequired.value = false;
      FlutterSecureStorage.setMockInitialValues({});
      targetDir = await Directory.systemTemp.createTemp(
        'notehaven-phase04a-target-',
      );
      targetNotes = AppDatabase.inDirectory(targetDir.path);
      targetDrift = AppDriftDatabase.inDirectory(targetDir.path);
      SharedPreferences.setMockInitialValues({});
      targetPrefs = await SharedPreferences.getInstance();
      targetAuth = NoteAuthorization();
      restore = WorkspaceRestore(
        database: targetNotes,
        productivity: targetDrift,
        preferences: targetPrefs,
        authorization: targetAuth,
      );
    });

    tearDown(() async {
      targetAuth.dispose();
      await targetNotes.close();
      await targetDrift.close();
      await targetDir.delete(recursive: true);
    });

    tearDownAll(() => artifacts.delete(recursive: true));

    test(
      'corrupt, truncated, tampered-manifest, and wrong-password archives deny without overwriting existing workspace',
      () async {
        // Seed existing destination workspace + PIN credential
        final pins = PinStore(targetPrefs);
        await pins.setPin('482913');
        await targetAuth.authorizeRestore(() => pins.verifyPin('482913'));
        await (await targetNotes.db).insert('notes', {
          'id': 9001,
          'title': 'Existing Destination Note',
          'category': 'Work',
          'content_json': '[{"insert":"Keep untouched\\n"}]',
          'content_plain': 'Keep untouched',
          'is_locked': 0,
          'is_pinned': 0,
          'created_at': 1700000000000,
          'updated_at': 1700000000500,
        });
        await targetPrefs.setString('locale', 'en');
        final beforeCounts = await _tableCounts(targetNotes, targetDrift);

        final bytes = await validArchive.readAsBytes();

        // 1. Wrong password
        final wrongPw = await restore.restore(
          validArchive,
          passphrase: '${password}_wrong',
        );
        expect(wrongPw.status, RestoreStatus.failed);

        // 2. Corrupted ciphertext (bit flip)
        final corruptedBytes = List<int>.of(bytes)..[bytes.length - 17] ^= 0xFF;
        final corruptedFile = await File(
          p.join(artifacts.path, 'corrupted.nblbackup'),
        ).writeAsBytes(corruptedBytes, flush: true);
        final corruptedResult = await restore.restore(
          corruptedFile,
          passphrase: password,
        );
        expect(corruptedResult.status, RestoreStatus.failed);

        // 3. Truncated archives (half-length and 16-byte stub)
        for (final cut in [bytes.length ~/ 2, 16]) {
          final truncatedFile = await File(
            p.join(artifacts.path, 'truncated_$cut.nblbackup'),
          ).writeAsBytes(bytes.sublist(0, cut), flush: true);
          final truncatedResult = await restore.restore(
            truncatedFile,
            passphrase: password,
          );
          expect(truncatedResult.status, RestoreStatus.failed);
        }

        // 4. Tampered manifest digest (re-sealed with valid passphrase)
        final opened = await BackupArchive.open(bytes, password);
        (opened['manifest'] as Map<String, dynamic>)['dataSha256'] = '0' * 64;
        final badManifestFile = await File(
          p.join(artifacts.path, 'bad_manifest.nblbackup'),
        ).writeAsBytes(await BackupArchive.seal(opened, password), flush: true);
        final badManifestResult = await restore.restore(
          badManifestFile,
          passphrase: password,
        );
        expect(badManifestResult.status, RestoreStatus.failed);

        // Verify destination workspace, timestamps, preferences, and PIN remain untouched
        expect(WorkspaceAccess.recoveryRequired.value, isFalse);
        expect(await _tableCounts(targetNotes, targetDrift), beforeCounts);
        final existing = (await (await targetNotes.db).query('notes')).single;
        expect(existing['id'], 9001);
        expect(existing['title'], 'Existing Destination Note');
        expect(existing['created_at'], 1700000000000);
        expect(existing['updated_at'], 1700000000500);
        expect(targetPrefs.getString('locale'), 'en');
        expect(await pins.verifyPin('482913'), isTrue);
      },
    );

    test(
      'backup export cancellation leaves no partial artifacts and SAF/storage permission failure preserves source archive',
      () async {
        // Export cancellation cleans up temporary .part file
        final pins = PinStore(targetPrefs);
        await pins.setPin('482913');
        await (await targetNotes.db).insert('notes', {
          'id': 1,
          'title': 'Cancel Export Note',
          'content_json': '[{"insert":"body\\n"}]',
          'content_plain': 'body',
          'is_locked': 0,
          'is_pinned': 0,
          'created_at': 1700000000000,
          'updated_at': 1700000000000,
        });
        final repo = NoteRepository(targetNotes, authorization: targetAuth);
        final backupService = BackupService(
          repo,
          database: targetNotes,
          productivity: targetDrift,
          preferences: targetPrefs,
          authorization: targetAuth,
        );
        final token = BackupCancellation();
        await expectLater(
          backupService.createWorkspaceBackup(
            passphrase: password,
            cancellation: token,
            onProgress: (stage) {
              if (stage == 'Writing encrypted backup') {
                token.cancel();
              }
            },
          ),
          throwsA(isA<BackupCanceled>()),
        );
        final outDir = Directory(p.join(targetDir.path, 'backup-output'));
        if (await outDir.exists()) {
          expect(await outDir.list().toList(), isEmpty);
        }

        // Storage / SAF permission error never confirms success and retains source archive
        FilePicker.platform = _ThrowingFilePicker(
          PlatformException(
            code: 'save_unavailable',
            message: 'SAF permission denied',
          ),
        );
        await expectLater(
          EncryptedBackupDestination.save(validArchive),
          throwsA(isA<PlatformException>()),
        );
        expect(await validArchive.exists(), isTrue);
      },
    );

    test(
      'crash during restore rolls back via RestoreRecovery, preserves PIN, and clean retry restores exact counts, timestamps, hashes, and links across reopen',
      () async {
        final pins = PinStore(targetPrefs);
        await pins.setPin('739152');
        await targetAuth.authorizeRestore(() => pins.verifyPin('739152'));

        // Simulate crash mid-restore where automatic rollback is blocked until startup recovery
        final crashed = await restore.restore(
          validArchive,
          passphrase: password,
          mode: RestoreMode.clean,
          onProgress: (stage) async {
            if (stage == 'between databases') {
              await (await targetNotes.db).execute(
                "CREATE TRIGGER phase04a_block_delete BEFORE DELETE ON notes "
                "BEGIN SELECT RAISE(ABORT,'simulated crash before rollback'); END",
              );
              throw const FileSystemException('Simulated crash mid-restore');
            }
          },
        );
        expect(crashed.status, RestoreStatus.recoveryRequired);
        expect(WorkspaceAccess.recoveryRequired.value, isTrue);

        // Startup recovery clears blocked rollback and restores clean empty state
        await (await targetNotes.db).execute(
          'DROP TRIGGER phase04a_block_delete',
        );
        await targetNotes.close();
        await targetDrift.close();
        expect(await RestoreRecovery.recover(targetDir, targetPrefs), isTrue);
        expect(WorkspaceAccess.recoveryRequired.value, isFalse);

        // Reopen cleanly, confirm empty workspace and preserved PIN credential
        targetNotes = AppDatabase.inDirectory(targetDir.path);
        targetDrift = AppDriftDatabase.inDirectory(targetDir.path);
        restore = WorkspaceRestore(
          database: targetNotes,
          productivity: targetDrift,
          preferences: targetPrefs,
          authorization: targetAuth,
        );
        expect(
          (await _tableCounts(
            targetNotes,
            targetDrift,
          )).values.every((c) => c == 0),
          isTrue,
        );
        expect(await pins.verifyPin('739152'), isTrue);

        // Retry clean restore with authenticated session
        await targetAuth.authorizeRestore(() => pins.verifyPin('739152'));
        final retried = await restore.restore(
          validArchive,
          passphrase: password,
          mode: RestoreMode.clean,
        );
        expect(retried.status, RestoreStatus.completed, reason: retried.error);
        expect(
          await _tableCounts(targetNotes, targetDrift),
          expectedSourceCounts,
        );

        // Verify timestamps, attachment byte hashes, and relational integrity
        final publicId = retried.idMaps['notes']![101]!;
        final privateId = retried.idMaps['notes']![202]!;
        final taskId = retried.idMaps['tasks']![301]!;
        final lockedEventId = retried.idMaps['schedules']![501]!;
        final publicEventId = retried.idMaps['schedules']![502]!;
        final labelId = retried.idMaps['task_labels']![701]!;

        final db = await targetNotes.db;
        final pubRow = (await db.query(
          'notes',
          where: 'id = ?',
          whereArgs: [publicId],
        )).single;
        expect(pubRow['created_at'], notePublicCreatedAt);
        expect(pubRow['updated_at'], notePublicUpdatedAt);
        expect(pubRow['is_locked'], 0);

        final privRow = (await db.query(
          'notes',
          where: 'id = ?',
          whereArgs: [privateId],
        )).single;
        expect(privRow['created_at'], notePrivateCreatedAt);
        expect(privRow['updated_at'], notePrivateUpdatedAt);
        expect(privRow['is_locked'], 1);

        final attRows = await db.query('attachments', orderBy: 'sort_index');
        expect(attRows.length, 2);
        expect(attRows[0]['note_id'], publicId);
        expect(attRows[1]['note_id'], privateId);
        final restoredHashes = [
          await _sha256Hex(File(attRows[0]['path'] as String)),
          await _sha256Hex(File(attRows[1]['path'] as String)),
        ];
        expect(restoredHashes, expectedAttachmentHashes);

        final taskRow =
            (await targetDrift
                    .customSelect('SELECT * FROM tasks WHERE id = $taskId')
                    .getSingle())
                .data;
        expect(taskRow['note_id'], publicId);
        expect(taskRow['due_at'], taskDueAt);

        final subtasks =
            (await targetDrift
                    .customSelect(
                      'SELECT * FROM task_subtasks WHERE task_id = $taskId ORDER BY sort_index',
                    )
                    .get())
                .map((r) => r.data)
                .toList();
        expect(subtasks.length, 2);
        expect(subtasks[0]['is_completed'], 1);
        expect(subtasks[1]['is_completed'], 0);

        final links =
            (await targetDrift
                    .customSelect('SELECT * FROM task_label_links')
                    .get())
                .map((r) => r.data)
                .toList();
        expect(links, [
          {'task_id': taskId, 'label_id': labelId},
        ]);

        final lockedEvent =
            (await targetDrift
                    .customSelect(
                      'SELECT * FROM schedules WHERE id = $lockedEventId',
                    )
                    .getSingle())
                .data;
        expect(lockedEvent['note_id'], privateId);
        expect(lockedEvent['start_at'], scheduleStartAt);
        expect(lockedEvent['end_at'], scheduleEndAt);

        final publicEvent =
            (await targetDrift
                    .customSelect(
                      'SELECT * FROM schedules WHERE id = $publicEventId',
                    )
                    .getSingle())
                .data;
        expect(publicEvent['note_id'], isNull);

        // Portable preferences restored
        expect(targetPrefs.getString('locale'), 'fr');
        expect(targetPrefs.getDouble('font_size_scale'), 1.15);
        expect(targetPrefs.getString('attachments_sort'), 'nameAz');
        expect(targetPrefs.getString('focus_sort'), 'priority');

        // Locked note remains protected after relock
        final repo = NoteRepository(targetNotes, authorization: targetAuth);
        targetAuth.relock();
        await expectLater(
          repo.getNote(privateId),
          throwsA(isA<NoteAccessDenied>()),
        );
        await expectLater(
          repo.listAttachments(privateId),
          throwsA(isA<NoteAccessDenied>()),
        );

        // Reopen both databases and re-verify counts + attachment hashes survive restart
        await targetNotes.close();
        await targetDrift.close();
        targetNotes = AppDatabase.inDirectory(targetDir.path);
        targetDrift = AppDriftDatabase.inDirectory(targetDir.path);
        expect(
          await _tableCounts(targetNotes, targetDrift),
          expectedSourceCounts,
        );
        final reopenedAtts = await (await targetNotes.db).query(
          'attachments',
          orderBy: 'sort_index',
        );
        expect([
          await _sha256Hex(File(reopenedAtts[0]['path'] as String)),
          await _sha256Hex(File(reopenedAtts[1]['path'] as String)),
        ], expectedAttachmentHashes);
      },
    );
  });
}
