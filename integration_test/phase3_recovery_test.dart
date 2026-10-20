import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:digital_memory/core/services/encrypted_backup_destination.dart';

import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/owned_media_store.dart';
import 'package:digital_memory/core/services/pin_store.dart';
import 'package:digital_memory/core/services/restore_journal.dart';
import 'package:digital_memory/core/services/workspace_restore.dart';
import 'package:digital_memory/core/services/workspace_snapshot.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Run ONLY on the two explicitly provisioned disposable Phase 3 AVDs.
// No preference, secure-storage, database, filesystem or platform-channel mocks.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native separate-install backup, restore and process recovery', (
    tester,
  ) async {
    final root = await getApplicationDocumentsDirectory();
    final roleFile = File('${root.path}/phase3-qa.role');
    final role = (await roleFile.readAsString()).trim();
    if (!{
      'source',
      'source_reopened',
      'save',
      'save_cancel',
      'target',
      'target_retry',
      'crash',
      'recovered',
      'repair_fixture_media',
    }.contains(role)) {
      fail('An explicit disposable-device role is required.');
    }
    final prefs = await SharedPreferences.getInstance();
    final notes = AppDatabase.instance;
    final drift = AppDriftDatabase();
    final auth = NoteAuthorization();
    final repo = NoteRepository(notes, authorization: auth);
    final pins = PinStore(prefs);
    final random = Random.secure();
    Future<Map<String, int>> counts() async {
      final result = <String, int>{};
      for (final table in WorkspaceSnapshot.schemas.keys) {
        result[table] = table == 'notes' || table == 'attachments'
            ? (await (await notes.db).rawQuery(
                    'SELECT COUNT(*) AS c FROM $table',
                  )).single['c']
                  as int
            : (await drift
                          .customSelect('SELECT COUNT(*) AS c FROM $table')
                          .getSingle())
                      .data['c']
                  as int;
      }
      return result;
    }

    Future<List<String>> hashes() async {
      final rows = await (await notes.db).query('attachments', orderBy: 'id');
      final values = <String>[];
      for (final row in rows) {
        values.add(
          (await OwnedMediaStore.digest(
            File(row['path'] as String),
          )).map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        );
      }
      return values;
    }

    Future<Map<String, String>> recordHashes([RestoreResult? restored]) async {
      final inverse = <String, Map<int, int>>{
        if (restored != null)
          for (final entry in restored.idMaps.entries)
            entry.key: {for (final id in entry.value.entries) id.value: id.key},
      };
      int original(String table, int id) =>
          restored == null ? id : inverse[table]![id]!;
      final result = <String, String>{};
      for (final table in WorkspaceSnapshot.schemas.keys) {
        final raw = table == 'notes' || table == 'attachments'
            ? await (await notes.db).query(table)
            : (await drift.customSelect('SELECT * FROM $table').get())
                  .map((r) => r.data)
                  .toList();
        final canonical = <String>[];
        for (final value in raw) {
          final row = Map<String, Object?>.from(value)
            ..remove('notification_id');
          if (table == 'task_label_links') {
            row['task_id'] = original('tasks', row['task_id'] as int);
            row['label_id'] = original('task_labels', row['label_id'] as int);
          } else {
            row['id'] = original(table, row['id'] as int);
            if ({'tasks', 'schedules', 'attachments'}.contains(table) &&
                row['note_id'] != null) {
              row['note_id'] = original('notes', row['note_id'] as int);
            }
            if (table == 'task_subtasks') {
              row['task_id'] = original('tasks', row['task_id'] as int);
            }
            if (table == 'reminders') {
              row['owner_id'] = original(
                {
                  'note': 'notes',
                  'task': 'tasks',
                  'schedule': 'schedules',
                }[row['owner_type']]!,
                row['owner_id'] as int,
              );
            }
            if (table == 'attachments') {
              row['path'] = await WorkspaceSnapshot.sha(
                await File(row['path'] as String).readAsBytes(),
              );
            }
          }
          final keys = row.keys.toList()..sort();
          canonical.add(jsonEncode({for (final key in keys) key: row[key]}));
        }
        canonical.sort();
        result[table] = await WorkspaceSnapshot.sha(
          utf8.encode(jsonEncode(canonical)),
        );
      }
      return result;
    }

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Disposable recovery verification')),
        ),
      ),
    );
    try {
      if (role == 'source') {
        expect(
          (await counts()).values.every((n) => n == 0),
          isTrue,
          reason: 'Source AVD must be new and empty.',
        );
        expect(await pins.hasPin(), isFalse);
        final pin = List.generate(6, (_) => random.nextInt(10)).join();
        await pins.setPin(pin);
        final password = base64Encode(
          List.generate(24, (_) => random.nextInt(256)),
        );
        final db = await notes.db;
        final now = DateTime.utc(2030).millisecondsSinceEpoch;
        for (var i = 1; i <= 2; i++) {
          await db.insert('notes', {
            'id': i * 101,
            'title': 'Synthetic note $i',
            'category': 'Personal',
            'content_json': jsonEncode([
              {
                'insert': 'Synthetic $i',
                'attributes': {'bold': true},
              },
              {'insert': '\n'},
            ]),
            'content_plain': 'Synthetic $i',
            'is_locked': i == 2 ? 1 : 0,
            'is_pinned': 1,
            'created_at': now,
            'updated_at': now,
          });
          final temporary = File('${root.path}/picked-$i.txt');
          await temporary.writeAsBytes(
            List.generate(1024 + i, (n) => (n + i) % 256),
            flush: true,
          );
          final owned = await OwnedMediaStore(
            documents: () async => root,
          ).importFile(temporary.path, extension: 'txt');
          await temporary.delete();
          await db.insert('attachments', {
            'note_id': i * 101,
            'type': 'file',
            'path': owned,
            'name': 'Evidence $i.txt',
            'mime': 'text/plain',
            'sort_index': 0,
            'created_at': now,
          });
        }
        await drift.customStatement(
          "INSERT INTO tasks(id,title,description,is_completed,priority,sort_index,note_id,due_at,reminder_at,created_at,updated_at) VALUES(301,'Synthetic task','fixture',1,1,0,101,1893456000,1893455900,1893455000,1893455001)",
        );
        await drift.customStatement(
          "INSERT INTO task_subtasks(id,task_id,title,is_completed,sort_index,created_at,updated_at) VALUES(401,301,'first',1,0,1893455000,1893455001),(402,301,'second',0,1,1893455000,1893455001)",
        );
        await drift.customStatement(
          "INSERT INTO schedules(id,title,start_at,end_at,is_all_day,note_id,location,created_at,updated_at) VALUES(501,'Synthetic event',1893456000,1893457800,0,202,'fixture',1893455000,1893455001)",
        );
        await drift.customStatement(
          "INSERT INTO reminders(id,owner_type,owner_id,fire_at,status,created_at,updated_at) VALUES(601,'task',301,1893455900,0,1893455000,1893455001),(602,'schedule',501,1893455900,0,1893455000,1893455001),(603,'note',202,1893455900,0,1893455000,1893455001)",
        );
        await drift.customStatement(
          "INSERT INTO task_labels(id,name,color,created_at,updated_at) VALUES(701,'Synthetic label','#abcdef',1893455000,1893455001)",
        );
        await drift.customStatement(
          'INSERT INTO task_label_links(task_id,label_id) VALUES(301,701)',
        );
        await prefs.setString('locale', 'fr');
        await prefs.setDouble('font_size_scale', 1.2);
        await prefs.setString('attachments_sort', 'nameAz');
        await prefs.setString('focus_sort', 'priority');
        Future<void> pumpUntil(bool Function() ready) async {
          for (var attempt = 0; attempt < 200; attempt++) {
            await tester.pump(const Duration(milliseconds: 100));
            if (ready()) {
              return;
            }
          }
          fail('Native editor did not reach its committed state.');
        }

        Widget editor() => ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            dbProvider.overrideWithValue(notes),
            driftDbProvider.overrideWithValue(drift),
            noteRepoProvider.overrideWithValue(repo),
            noteAuthorizationProvider.overrideWithValue(auth),
          ],
          child: const MaterialApp(
            localizationsDelegates: [quill.FlutterQuillLocalizations.delegate],
            home: NoteEditorScreen(noteId: 101),
          ),
        );
        await tester.pumpWidget(editor());
        await pumpUntil(
          () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
        );
        final controller = tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .controller;
        controller.replaceText(
          controller.document.length - 1,
          0,
          ' native autosave',
          TextSelection.collapsed(offset: controller.document.length - 1),
        );
        await tester.pump(const Duration(seconds: 3));
        await pumpUntil(() => find.text('Saved').evaluate().isNotEmpty);
        expect(
          (await repo.getNote(101))!.contentPlain.endsWith('native autosave'),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(editor());
        await pumpUntil(
          () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
        );
        expect(
          tester
              .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
              .controller
              .document
              .toPlainText()
              .contains('native autosave'),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox());
        await repo.deleteNote(101);
        expect((await repo.listNotes()).any((n) => n.id == 101), isFalse);
        await repo.restoreDeletedNote(101);
        expect((await repo.getNote(101))!.id, 101);
        expect(
          (await drift
                  .customSelect('SELECT note_id FROM tasks WHERE id=301')
                  .getSingle())
              .data['note_id'],
          101,
        );
        await auth.authorize(
          noteIds: [202],
          operation: NoteOperation.export,
          authenticate: () => pins.verifyPin(pin),
        );
        final artifact = await BackupService(
          repo,
          database: notes,
          productivity: drift,
          preferences: prefs,
          authorization: auth,
        ).createWorkspaceBackup(passphrase: password);
        await artifact.file.copy('${root.path}/phase3-transfer.nblbackup');
        await File(
          '${root.path}/phase3-transfer-secret.json',
        ).writeAsString(jsonEncode({'password': password}), flush: true);
        final proof = {
          'counts': await counts(),
          'sha256': await hashes(),
          'recordSha256': await recordHashes(),
          'preferenceCount': 4,
        };
        await File(
          '${root.path}/phase3-source-proof.json',
        ).writeAsString(jsonEncode(proof), flush: true);
        binding.reportData = {'role': role, ...proof};
      } else if (role == 'source_reopened') {
        final proof =
            jsonDecode(
                  await File(
                    '${root.path}/phase3-source-proof.json',
                  ).readAsString(),
                )
                as Map;
        expect(await counts(), proof['counts']);
        expect(await hashes(), proof['sha256']);
        expect(await recordHashes(), proof['recordSha256']);
        expect(
          (await repo.getNote(101))!.contentPlain.endsWith('native autosave'),
          isTrue,
        );
        binding.reportData = {
          'role': role,
          'committedSaveAfterForceStop': 'PASS',
          'counts': await counts(),
        };
      } else if (role == 'save' || role == 'save_cancel') {
        final exported = await Directory('${root.path}/backup-output')
            .list()
            .where((e) => e is File && e.path.endsWith('.part.nblbackup'))
            .first;
        final saved = await EncryptedBackupDestination.save(
          File(exported.path),
        );
        expect(saved != null, role == 'save');
        binding.reportData = {
          'role': role,
          'nativeDestinationReadback': role == 'save' ? 'PASS' : 'CANCELED',
        };
      } else {
        final password =
            (jsonDecode(
                      await File(
                        '${root.path}/phase3-transfer-secret.json',
                      ).readAsString(),
                    )
                    as Map)['password']
                as String;
        final archive = File('${root.path}/phase3-transfer.nblbackup');
        final service = WorkspaceRestore(
          database: notes,
          productivity: drift,
          preferences: prefs,
          authorization: auth,
        );
        if (role == 'target' || role == 'target_retry') {
          expect(
            (await counts()).values.every((n) => n == 0),
            isTrue,
            reason: 'Target must be an independent empty installation.',
          );
          expect(
            await pins.hasPin(),
            role == 'target_retry',
            reason:
                'Fresh target has no source PIN; retry retains only its locally enrolled QA PIN.',
          );
          final denied = await service.restore(
            archive,
            passphrase: password,
            mode: RestoreMode.clean,
          );
          expect(denied.status, RestoreStatus.failed);
          final pin = role == 'target_retry'
              ? (jsonDecode(
                          await File(
                            '${root.path}/phase3-target-secret.json',
                          ).readAsString(),
                        )
                        as Map)['pin']
                    as String
              : List.generate(6, (_) => random.nextInt(10)).join();
          if (role == 'target_retry') {
            expect(await pins.verifyPin(pin), isTrue);
          } else {
            await pins.setPin(pin);
          }
          // Keep only this disposable target's synthetic credential locally so
          // failed QA can be diagnosed without resetting its persisted data.
          await File(
            '${root.path}/phase3-target-secret.json',
          ).writeAsString(jsonEncode({'pin': pin}), flush: true);
          await auth.authorizeRestore(() => pins.verifyPin(pin));
          final result = await service.restore(
            archive,
            passphrase: password,
            mode: RestoreMode.clean,
          );
          expect(result.status, RestoreStatus.completed, reason: result.error);
          final proof =
              jsonDecode(
                    await File(
                      '${root.path}/phase3-source-proof.json',
                    ).readAsString(),
                  )
                  as Map;
          expect(await counts(), proof['counts']);
          expect(await hashes(), proof['sha256']);
          expect(await recordHashes(result), proof['recordSha256']);
          expect(prefs.getString('locale'), 'fr');
          expect(prefs.getDouble('font_size_scale'), 1.2);
          expect(prefs.getString('attachments_sort'), 'nameAz');
          expect(prefs.getString('focus_sort'), 'priority');
          final locked = result.idMaps['notes']![202]!;
          await expectLater(
            repo.getNote(locked),
            throwsA(isA<NoteAccessDenied>()),
          );
          await auth.authorize(
            noteIds: [locked],
            operation: NoteOperation.read,
            authenticate: () => pins.verifyPin(pin),
          );
          expect((await repo.getNote(locked))!.isLocked, isTrue);
          auth.relock();
          await expectLater(
            repo.listAttachments(locked),
            throwsA(isA<NoteAccessDenied>()),
          );
          final before = await counts();
          await auth.resume(() => pins.verifyPin(pin));
          await auth.authorizeRestore(() => pins.verifyPin(pin));
          final bad = await service.restore(
            archive,
            passphrase: 'a deliberately wrong backup passphrase',
          );
          expect(bad.status, RestoreStatus.failed);
          expect(await counts(), before);
          final merged = await service.restore(archive, passphrase: password);
          expect(merged.status, RestoreStatus.completed, reason: merged.error);
          expect(
            merged.idMaps['notes']![101],
            isNot(result.idMaps['notes']![101]),
          );
          final preserved = await counts();
          final damaged = await archive.readAsBytes();
          damaged[damaged.length - 20] ^= 1;
          final damagedFile = await File(
            '${root.path}/phase3-damaged.nblbackup',
          ).writeAsBytes(damaged, flush: true);
          expect(
            (await service.restore(damagedFile, passphrase: password)).status,
            RestoreStatus.failed,
          );
          expect(await counts(), preserved);
          final invalidManifest = await BackupArchive.open(
            await archive.readAsBytes(),
            password,
          );
          invalidManifest['manifest']['dataSha256'] = '0' * 64;
          final invalidFile =
              await File(
                '${root.path}/phase3-invalid-manifest.nblbackup',
              ).writeAsBytes(
                await BackupArchive.seal(invalidManifest, password),
                flush: true,
              );
          expect(
            (await service.restore(invalidFile, passphrase: password)).status,
            RestoreStatus.failed,
          );
          expect(await counts(), preserved);
          final canceled = BackupCancellation();
          expect(
            (await service.restore(
              archive,
              passphrase: password,
              cancellation: canceled,
              onProgress: (stage) {
                if (stage == 'between databases') {
                  canceled.cancel();
                }
              },
            )).status,
            RestoreStatus.canceled,
          );
          expect(await counts(), preserved);
          final freeBefore = await RestoreDurability.availableBytes(root);
          expect(
            freeBefore != null &&
                freeBefore > 32 * 1024 * 1024 &&
                freeBefore < 6 * 1024 * 1024 * 1024,
            isTrue,
            reason:
                'Only a verified disposable AVD with less than 6 GiB free is eligible for this storage test.',
          );
          final filler = File('${root.path}/phase3-qa-storage-filler');
          expect(await filler.exists(), isFalse);
          int? lowFree;
          try {
            final output = await filler.open(mode: FileMode.writeOnly);
            try {
              final block = Uint8List(4 * 1024 * 1024)
                ..fillRange(0, 4 * 1024 * 1024, 0x5a);
              var written = 0;
              while ((await RestoreDurability.availableBytes(root))! >
                  12 * 1024 * 1024) {
                if (written > 6 * 1024 * 1024 * 1024) {
                  fail('Storage fixture exceeded its safety bound.');
                }
                await output.writeFrom(block);
                written += block.length;
              }
              await output.flush();
            } finally {
              await output.close();
            }
            lowFree = await RestoreDurability.availableBytes(root);
            final insufficient = await service.restore(
              archive,
              passphrase: password,
            );
            expect(insufficient.status, RestoreStatus.failed);
            expect(
              insufficient.error?.startsWith('Insufficient free storage'),
              isTrue,
            );
            expect(await counts(), preserved);
          } finally {
            if (await filler.exists()) {
              await filler.delete();
            }
          }
          final legacy = Archive()
            ..addFile(
              ArchiveFile.string(
                'notes.json',
                jsonEncode([
                  {
                    'id': 999999,
                    'title': 'Legacy fixture',
                    'contentPlain': 'legacy body',
                    'createdAt': '2030-01-01T00:00:00Z',
                    'updatedAt': '2030-01-01T00:00:00Z',
                  },
                ]),
              ),
            );
          final legacyFile = await File(
            '${root.path}/phase3-legacy.zip',
          ).writeAsBytes(ZipEncoder().encode(legacy), flush: true);
          final legacyResult = await service.restore(legacyFile);
          expect(legacyResult.status, RestoreStatus.completed);
          expect(legacyResult.imported['notes'], 1);
          expect(legacyResult.imported['attachments'], 0);
          expect(
            legacyResult.warnings.any((w) => w.startsWith('Legacy notes-only')),
            isTrue,
          );
          final checkpoint = {
            'counts': await counts(),
            'sha256': await hashes(),
            'locale': prefs.getString('locale'),
            'preferences': {
              for (final key in [
                'locale',
                'font_size_scale',
                'attachments_sort',
                'focus_sort',
              ])
                key: prefs.get(key),
            },
          };
          // Target-only credential, retained solely to authenticate the next synthetic crash run.
          await File(
            '${root.path}/phase3-target-secret.json',
          ).writeAsString(jsonEncode({'pin': pin}), flush: true);
          await File(
            '${root.path}/phase3-target-before.json',
          ).writeAsString(jsonEncode(checkpoint), flush: true);
          binding.reportData = {
            'role': role,
            ...checkpoint,
            'emptyRestore': 'PASS',
            'collisionMerge': 'PASS',
            'privateAccess': 'PASS',
            'wrongPassphrase': 'PASS',
            'corruptArchive': 'PASS',
            'manifestMismatch': 'PASS',
            'cancelAfterNotesCommit': 'PASS',
            'insufficientStorage': 'PASS',
            'lowStorageAvailableBytes': lowFree,
            'legacyLimitedImport': 'PASS',
          };
        } else if (role == 'repair_fixture_media') {
          // This explicit QA-only repair retains every SQL row and restores
          // missing synthetic bytes from the original encrypted source archive.
          final before =
              jsonDecode(
                    await File(
                      '${root.path}/phase3-target-before.json',
                    ).readAsString(),
                  )
                  as Map;
          expect(await counts(), before['counts']);
          final pin =
              (jsonDecode(
                        await File(
                          '${root.path}/phase3-target-secret.json',
                        ).readAsString(),
                      )
                      as Map)['pin']
                  as String;
          expect(
            await auth.authorizeRestore(() => pins.verifyPin(pin)),
            isTrue,
          );
          final snapshot = await WorkspaceSnapshot.decode(
            await BackupArchive.open(await archive.readAsBytes(), password),
          );
          final sourceBytes = <String, List<int>>{};
          for (final bytes in snapshot.media.values) {
            sourceBytes[await WorkspaceSnapshot.sha(bytes)] = bytes;
          }
          final rows = await (await notes.db).query(
            'attachments',
            orderBy: 'id',
          );
          final expected = before['sha256'] as List;
          expect(rows.length, expected.length);
          final store = OwnedMediaStore(documents: () async => root);
          var repaired = 0;
          for (var i = 0; i < rows.length; i++) {
            final target = File(rows[i]['path'] as String);
            expect(await store.isOwned(target.path), isTrue);
            if (!await target.exists()) {
              final bytes = sourceBytes[expected[i]];
              expect(bytes, isNotNull);
              final partial = File('${root.path}/phase3-fixture-repair.part');
              expect(await partial.exists(), isFalse);
              await partial.writeAsBytes(bytes!, flush: true);
              expect(
                await WorkspaceSnapshot.sha(await partial.readAsBytes()),
                expected[i],
              );
              await partial.rename(target.path);
              repaired++;
            }
          }
          expect(await hashes(), expected);
          // Canonical path aliases must not turn referenced bytes into garbage.
          await repo.recoverUnusedMedia();
          expect(await hashes(), expected);
          expect(await counts(), before['counts']);
          binding.reportData = {
            'role': role,
            'fixtureMediaRepaired': repaired,
            'canonicalGcRetention': 'PASS',
            'counts': await counts(),
            'sha256': await hashes(),
          };
        } else if (role == 'crash') {
          final beforeFile = File('${root.path}/phase3-target-before.json');
          final before = jsonDecode(await beforeFile.readAsString()) as Map;
          expect(await counts(), before['counts']);
          expect(await hashes(), before['sha256']);
          before['recordSha256'] = await recordHashes();
          await beforeFile.writeAsString(jsonEncode(before), flush: true);
          final pin =
              (jsonDecode(
                        await File(
                          '${root.path}/phase3-target-secret.json',
                        ).readAsString(),
                      )
                      as Map)['pin']
                  as String;
          await auth.authorizeRestore(() => pins.verifyPin(pin));
          await service.restore(
            archive,
            passphrase: password,
            onProgress: (stage) async {
              if (stage == 'between databases') {
                await File(
                  '${root.path}/phase3-crash-ready',
                ).writeAsString('prepared', flush: true);
                await Completer<void>()
                    .future; // Host force-stops this disposable process.
              }
            },
          );
          fail('Crash fixture must be terminated by the host.');
        } else {
          // The host must launch normal main.dart between crash and this verification.
          final journal = await RestoreJournal.open(root);
          expect(
            await journal.read(),
            isNull,
            reason:
                'Production startup must finish recovery before normal providers open.',
          );
          await journal.close();
          final before =
              jsonDecode(
                    await File(
                      '${root.path}/phase3-target-before.json',
                    ).readAsString(),
                  )
                  as Map;
          expect(await counts(), before['counts']);
          expect(await hashes(), before['sha256']);
          expect(await recordHashes(), before['recordSha256']);
          expect(prefs.getString('locale'), before['locale']);
          expect({
            for (final key in (before['preferences'] as Map).keys)
              key: prefs.get(key as String),
          }, before['preferences']);
          binding.reportData = {
            'role': role,
            'counts': await counts(),
            'sha256': await hashes(),
            'processDeathRecovery': 'PASS',
          };
        }
      }
      await File('${root.path}/phase3-$role.result.json').writeAsString(
        jsonEncode({'status': 'PASS', ...?binding.reportData}),
        flush: true,
      );
    } finally {
      auth.dispose();
      await notes.close();
      await drift.close();
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
