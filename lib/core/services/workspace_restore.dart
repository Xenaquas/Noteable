import 'dart:typed_data';
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show TableUpdate, Variable;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import '../../data/local/databases/app_database.dart';
import '../../data/local/databases/app_drift_database.dart';
import '../../presentation/view_models/di.dart';
import 'backup_archive.dart';
import 'backup_service.dart';
import 'legacy_backup_reader.dart';
import 'note_authorization.dart';
import 'owned_media_store.dart';
import 'pin_store.dart';
import 'restore_journal.dart';
import 'workspace_access.dart';
import 'workspace_snapshot.dart';

enum RestoreMode { clean, merge }

enum RestoreStatus { completed, canceled, failed, recoveryRequired }

class RestoreResult {
  RestoreResult(
    this.status, {
    this.imported = const {},
    this.updated = const {},
    this.skipped = const {},
    this.failed = const {},
    this.mediaCount = 0,
    this.mediaBytes = 0,
    this.warnings = const [],
    this.error,
    this.idMaps = const {},
    this.linkMaps = const {},
  });
  final RestoreStatus status;
  final Map<String, int> imported, updated, skipped, failed;
  final int mediaCount, mediaBytes;
  final List<String> warnings;
  final String? error;
  final Map<String, Map<int, int>> idMaps;
  final Map<String, String> linkMaps;
  int get importedTotal => imported.values.fold(0, (a, b) => a + b);
}

class BackupInspection {
  BackupInspection._(_ValidatedBackup value)
    : requiresProtection = value.snapshot.lockedIds.isNotEmpty,
      legacy = value.snapshot.legacy,
      scope = value.snapshot.scope,
      warnings = value.warnings;
  final bool requiresProtection, legacy;
  final String scope;
  final List<String> warnings;
}

class _ValidatedBackup {
  _ValidatedBackup(this.snapshot, this.warnings);
  final WorkspaceSnapshot snapshot;
  final List<String> warnings;
}

class WorkspaceRestore {
  WorkspaceRestore({
    required AppDatabase database,
    required AppDriftDatabase productivity,
    required SharedPreferences preferences,
    required NoteAuthorization authorization,
    this.onRestored,
  }) : _database = database,
       _productivity = productivity,
       _preferences = preferences,
       _authorization = authorization;
  final AppDatabase _database;
  final AppDriftDatabase _productivity;
  final SharedPreferences _preferences;
  final NoteAuthorization _authorization;
  final void Function()? onRestored;

  Future<BackupInspection> inspect(File file, {String? passphrase}) async =>
      BackupInspection._(await _readBackup(file, passphrase: passphrase));

  Future<_ValidatedBackup> _readBackup(File file, {String? passphrase}) async {
    if (!p.isAbsolute(file.path) ||
        await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > BackupArchive.maxEnvelopeBytes) {
      throw const FormatException(
        'Backup file is missing, unsafe or too large.',
      );
    }
    final builder = BytesBuilder(copy: false);
    var count = 0;
    await for (final chunk in file.openRead()) {
      count += chunk.length;
      if (count > BackupArchive.maxEnvelopeBytes) {
        throw const FormatException('Backup exceeds its container limit.');
      }
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    if (bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4b) {
      final decoded = await compute(LegacyBackupReader.decode, bytes);
      return _ValidatedBackup(decoded.$1, decoded.$2);
    }
    if (passphrase == null) {
      throw const FormatException(
        'An encrypted backup passphrase is required.',
      );
    }
    final snapshot = await compute(
      _decode,
      await BackupArchive.open(bytes, passphrase),
    );
    return _ValidatedBackup(
      snapshot,
      snapshot.scope == 'note'
          ? [
              'Single-note archive: productivity records and preferences are not included.',
            ]
          : [],
    );
  }

  Future<RestoreResult> restore(
    File file, {
    String? passphrase,
    RestoreMode mode = RestoreMode.merge,
    BackupCancellation? cancellation,
    FutureOr<void> Function(String)? onProgress,
  }) async {
    try {
      return await WorkspaceAccess.run(() async {
        final token = cancellation ?? BackupCancellation();
        final warnings = <String>[];
        WorkspaceSnapshot? snapshot;
        RestoreJournal? journal;
        Map<String, dynamic>? operation;
        String? operationId;
        var journalAttempted = false;
        var prepared = false;
        var activationStarted = false;
        var committed = false;
        var inserted = <String, int>{};
        final skipped = <String, int>{};
        var idMaps = <String, Map<int, int>>{};
        final linkMaps = <String, String>{};
        final root = await _database.directory;
        Future<void> checkpoint(String stage) async {
          token.check();
          await WorkspaceAccess.withoutLease(
            () => Future<void>.sync(() => onProgress?.call(stage)),
          );
          token.check();
        }

        Future<void> protect() async {
          if (snapshot!.lockedIds.isEmpty) {
            return;
          }
          _authorization.requireRestore();
          if (!await PinStore(_preferences).hasPin()) {
            throw NoteAccessDenied();
          }
          _authorization.requireRestore();
        }

        RestoreResult complete() {
          try {
            WorkspaceAccess.withoutLease(() {
              _productivity.notifyUpdates({
                for (final table in _productivity.allTables)
                  TableUpdate.onTable(table),
              });
              onRestored?.call();
            });
          } catch (_) {
            warnings.add(
              'Workspace refresh is pending; reopen the app to refresh.',
            );
          }
          return RestoreResult(
            RestoreStatus.completed,
            imported: inserted,
            updated: {for (final key in WorkspaceSnapshot.schemas.keys) key: 0},
            skipped: skipped,
            failed: {for (final key in WorkspaceSnapshot.schemas.keys) key: 0},
            mediaCount: snapshot!.media.length,
            mediaBytes: snapshot.mediaBytes,
            warnings: warnings,
            idMaps: idMaps,
            linkMaps: linkMaps,
          );
        }

        try {
          await checkpoint('before validation');
          final inspected = await _readBackup(file, passphrase: passphrase);
          snapshot = inspected.snapshot;
          warnings.addAll(inspected.warnings);
          await protect();
          token.check();
          if (!await RestoreRecovery.recover(root, _preferences)) {
            throw const FileSystemException(
              'Previous recovery cleanup is incomplete.',
            );
          }
          journal = await RestoreJournal.open(root);
          if (await journal.read() != null) {
            throw const FileSystemException(
              'Previous recovery cleanup is incomplete.',
            );
          }
          final db = await _database.db;
          await _productivity.customSelect('SELECT 1').get();
          await db.execute('PRAGMA synchronous=FULL');
          await _productivity.customStatement('PRAGMA synchronous=FULL');
          final beforeCounts = await _counts();
          if (mode == RestoreMode.clean &&
              beforeCounts.values.any((count) => count != 0)) {
            throw const FormatException(
              'Clean restore requires an empty workspace. Choose merge to preserve existing records.',
            );
          }
          await checkpoint('before staging');
          final free = await RestoreDurability.availableBytes(root);
          final filesBefore = [
            File(db.path),
            File(
              AppConstants.resolveDatabasePath(
                root.path,
                primary: AppConstants.driftDatabaseName,
                legacy: AppConstants.legacyDriftDatabaseName,
              ),
            ),
          ];
          var currentBytes = 0;
          for (final existing in filesBefore) {
            currentBytes += await existing.length();
            final wal = File('${existing.path}-wal');
            if (await wal.exists()) {
              currentBytes += await wal.length();
            }
          }
          final requiredBytes =
              currentBytes * 2 + (await file.length()) * 4 + 16 * 1024 * 1024;
          if (free != null && free < requiredBytes) {
            throw const FileSystemException(
              'Insufficient free storage for a recoverable restore.',
            );
          }
          operationId = const Uuid().v4();
          final stage = await RestoreRecovery.operationDirectory(
            root,
            operationId,
          );
          await Directory(p.join(stage.path, 'media')).create(recursive: true);
          await File(
            p.join(stage.path, 'staging.marker'),
          ).writeAsString(operationId, flush: true);
          final copied = <String, Map<String, dynamic>>{};
          for (final key in ['notes', 'productivity']) {
            final path = p.join(stage.path, '$key.before.db');
            if (key == 'notes') {
              await db.execute('VACUUM INTO ?', [path]);
            } else {
              await _productivity.customStatement('VACUUM INTO ?', [path]);
            }
            final copy = File(path);
            final handle = await copy.open(mode: FileMode.append);
            try {
              await handle.flush();
            } finally {
              await handle.close();
            }
            final verify = await sql.openDatabase(
              path,
              readOnly: true,
              singleInstance: false,
            );
            try {
              if ((await verify.rawQuery(
                    'PRAGMA integrity_check',
                  )).single.values.single !=
                  'ok') {
                throw const FormatException(
                  'Pre-import recovery copy failed integrity validation.',
                );
              }
            } finally {
              await verify.close();
            }
            copied[key] = {
              'size': await copy.length(),
              'sha256': await _fileHash(copy),
            };
          }
          final rows = <String, List<Map<String, dynamic>>>{
            for (final e in snapshot.tables.entries)
              e.key: e.value
                  .map((row) => Map<String, dynamic>.from(row))
                  .toList(),
          };
          idMaps = await _allocateIds(snapshot);
          final existingLabels =
              (await _productivity
                      .customSelect('SELECT * FROM task_labels')
                      .get())
                  .map((row) => row.data)
                  .toList();
          final newLabels = <Map<String, dynamic>>[];
          for (final row in rows['task_labels']!) {
            final matches = existingLabels.where(
              (value) => value['name'] == row['name'],
            );
            if (matches.isNotEmpty) {
              final existing = matches.single;
              if (existing['color'] == row['color']) {
                idMaps['task_labels']![row['id'] as int] =
                    existing['id'] as int;
                skipped['task_labels'] = (skipped['task_labels'] ?? 0) + 1;
                warnings.add(
                  'A matching label was reused; its existing metadata was preserved.',
                );
                continue;
              }
              row['name'] =
                  '${row['name']} (restored ${operationId.substring(0, 8)}-${row['id']})';
              warnings.add(
                'A conflicting label name received a unique imported name.',
              );
            }
            newLabels.add(row);
          }
          rows['task_labels'] = newLabels;
          final paths = <String, String>{};
          final mediaFiles = <Map<String, dynamic>>[];
          final store = OwnedMediaStore(documents: () async => root);
          final liveMedia = await store.directory;
          for (final entry in snapshot.media.entries) {
            String name;
            do {
              name = '${const Uuid().v4()}${p.extension(entry.key)}';
            } while (await FileSystemEntity.type(
                  p.join(liveMedia.path, name),
                  followLinks: false,
                ) !=
                FileSystemEntityType.notFound);
            paths[entry.key] = p.join(liveMedia.path, name);
            final staged = File(p.join(stage.path, 'media', name));
            final handle = await staged.open(mode: FileMode.writeOnly);
            try {
              final split = entry.value.length ~/ 2;
              await handle.writeFrom(entry.value, 0, split);
              await checkpoint('during media staging');
              await handle.writeFrom(entry.value, split);
              await handle.flush();
            } finally {
              await handle.close();
            }
            final digest = await WorkspaceSnapshot.sha(entry.value);
            if (await staged.length() != entry.value.length ||
                await _fileHash(staged) != digest) {
              throw const FormatException('Staged media verification failed.');
            }
            mediaFiles.add({
              'name': name,
              'size': entry.value.length,
              'sha256': digest,
            });
          }
          final hashes = <String, Map<String, String>>{};
          for (final table in rows.keys) {
            hashes[table] = {};
            for (final row in rows[table]!) {
              if (table == 'task_label_links') {
                final old = '${row['task_id']}:${row['label_id']}';
                row['task_id'] = idMaps['tasks']![row['task_id']]!;
                row['label_id'] = idMaps['task_labels']![row['label_id']]!;
                linkMaps[old] = '${row['task_id']}:${row['label_id']}';
              } else {
                row['id'] = idMaps[table]![row['id']]!;
                if (table == 'attachments') {
                  row['note_id'] = idMaps['notes']![row['note_id']]!;
                  row['path'] = paths[row['path']]!;
                }
                if ((table == 'tasks' || table == 'schedules') &&
                    row['note_id'] != null) {
                  row['note_id'] = idMaps['notes']![row['note_id']]!;
                }
                if (table == 'task_subtasks') {
                  row['task_id'] = idMaps['tasks']![row['task_id']]!;
                }
                if (table == 'reminders') {
                  final owner = {
                    'note': 'notes',
                    'task': 'tasks',
                    'schedule': 'schedules',
                  }[row['owner_type']]!;
                  row['owner_id'] = idMaps[owner]![row['owner_id']]!;
                }
                if (['tasks', 'schedules', 'reminders'].contains(table)) {
                  row['notification_id'] = null;
                }
              }
              final key = table == 'task_label_links'
                  ? '${row['task_id']}:${row['label_id']}'
                  : '${row['id']}';
              hashes[table]![key] = await restoreRowHash(row);
            }
          }
          inserted = rows.map((key, value) => MapEntry(key, value.length));
          final beforePreferences = <String, dynamic>{
            for (final key in WorkspaceSnapshot.portablePreferences)
              key: _preferences.get(key),
          };
          final desired = <String, dynamic>{};
          for (final key in WorkspaceSnapshot.portablePreferences) {
            if (mode == RestoreMode.clean &&
                !snapshot.legacy &&
                snapshot.scope == 'workspace') {
              desired[key] = snapshot.preferences[key];
            } else if (snapshot.preferences.containsKey(key)) {
              if (!_preferences.containsKey(key)) {
                desired[key] = snapshot.preferences[key];
              } else {
                skipped['preferences'] = (skipped['preferences'] ?? 0) + 1;
              }
            }
          }
          if ((skipped['preferences'] ?? 0) > 0) {
            warnings.add(
              'Existing display preferences were retained during merge.',
            );
          }
          operation = {
            'id': operationId,
            'hashes': hashes,
            'files': mediaFiles,
            'beforeCounts': beforeCounts,
            'preferences': beforePreferences,
            'copies': copied,
          };
          await checkpoint('after validation');
          await protect();
          await RestoreDurability.syncDirectory(
            Directory(p.join(stage.path, 'media')),
          );
          await RestoreDurability.syncDirectory(stage);
          await RestoreDurability.syncDirectory(stage.parent);
          journalAttempted = true;
          await journal.prepare(operation);
          prepared = true;
          await RestoreDurability.syncDirectory(root);
          activationStarted = true;
          await db.transaction((txn) async {
            for (final row in rows['notes']!) {
              await txn.insert('notes', row);
              await checkpoint('during note writes');
            }
            for (final row in rows['attachments']!) {
              await txn.insert('attachments', row);
            }
            await protect();
            token.check();
          });
          await journal.mark('notes_written');
          await checkpoint('between databases');
          await protect();
          await _productivity.transaction(() async {
            for (final table in [
              'tasks',
              'task_labels',
              'task_subtasks',
              'schedules',
              'reminders',
              'task_label_links',
            ]) {
              for (final row in rows[table]!) {
                await _productivity.customStatement(
                  'INSERT INTO $table (${row.keys.join(',')}) VALUES (${List.filled(row.length, '?').join(',')})',
                  row.values.toList(),
                );
              }
            }
            await protect();
            token.check();
          });
          await journal.mark('productivity_written');
          await checkpoint('before media publication');
          await protect();
          for (final file in mediaFiles) {
            final destination = File(
              p.join(liveMedia.path, file['name'] as String),
            );
            if (await destination.exists()) {
              throw const FileSystemException('Media destination collision.');
            }
            await File(
              p.join(stage.path, 'media', file['name'] as String),
            ).rename(destination.path);
          }
          await RestoreDurability.syncDirectory(liveMedia);
          await journal.mark('media_published');
          for (final entry in desired.entries) {
            await writePortablePreference(_preferences, entry.key, entry.value);
          }
          await _preferences.reload();
          await checkpoint('before verification');
          await protect();
          final counts = await _counts();
          if (counts.entries.any(
            (e) => e.value != beforeCounts[e.key]! + inserted[e.key]!,
          )) {
            throw const FormatException(
              'Post-import record counts do not match.',
            );
          }
          for (final table in rows.keys) {
            for (final row in rows[table]!) {
              final found = table == 'notes' || table == 'attachments'
                  ? await db.query(table, where: 'id=?', whereArgs: [row['id']])
                  : (await _productivity
                            .customSelect(
                              'SELECT * FROM $table WHERE ${table == 'task_label_links' ? 'task_id=? AND label_id=?' : 'id=?'}',
                              variables:
                                  (table == 'task_label_links'
                                          ? [row['task_id'], row['label_id']]
                                          : [row['id']])
                                      .map(
                                        (value) => Variable<int>(value as int),
                                      )
                                      .toList(),
                            )
                            .get())
                        .map((value) => value.data)
                        .toList();
              if (found.length != 1 ||
                  await restoreRowHash(found.single) !=
                      await restoreRowHash(row)) {
                throw const FormatException(
                  'Post-import record verification failed.',
                );
              }
            }
          }
          for (final file in mediaFiles) {
            final target = File(p.join(liveMedia.path, file['name'] as String));
            if (await target.length() != file['size'] ||
                await _fileHash(target) != file['sha256']) {
              throw const FormatException(
                'Post-import attachment verification failed.',
              );
            }
          }
          if (desired.entries.any((e) => _preferences.get(e.key) != e.value)) {
            throw const FormatException(
              'Post-import preference verification failed.',
            );
          }
          await protect();
          token.check();
          await journal.mark('committed');
          await checkpoint('after completion journal commit');
          committed = true;
          try {
            await WorkspaceAccess.withoutLease(
              () => Future<void>.sync(
                () => onProgress?.call('before completion-journal cleanup'),
              ),
            );
            await RestoreRecovery.cleanup(root, operationId);
            await journal.clear();
          } catch (_) {
            warnings.add(
              'Restore is committed and verified; recovery cleanup will retry at startup.',
            );
          }
          return complete();
        } catch (error) {
          // SQLite commit acknowledgement can fail after the durable commit.
          // Inspect durable intent before deleting copies or compensating data.
          if (journalAttempted && journal != null) {
            try {
              final durable = await journal.read();
              if (durable == null && activationStarted) {
                throw StateError('Recovery intent is missing after activation');
              }
              if (durable != null && durable['id'] != operationId) {
                throw StateError('Recovery operation changed');
              }
              if (durable?['state'] == 'committed') {
                committed = true;
              }
              prepared = durable != null;
            } catch (_) {
              WorkspaceAccess.recoveryRequired.value = true;
              return RestoreResult(
                RestoreStatus.recoveryRequired,
                error:
                    'Recovery journal could not be read. Data and recovery copies were retained.',
              );
            }
          }
          if (WorkspaceAccess.recoveryRequired.value) {
            return RestoreResult(
              RestoreStatus.recoveryRequired,
              error:
                  'Pending recovery could not finish. Existing data and recovery copies were retained.',
            );
          }
          if (committed) {
            warnings.add(
              'Restore committed; completion housekeeping is pending.',
            );
            return complete();
          }
          if (prepared && operation != null && journal != null) {
            try {
              operation['state'] = 'prepared';
              await RestoreRecovery.rollback(root, _preferences, operation);
              await journal.mark('rolled_back');
              try {
                await RestoreRecovery.cleanup(root, operationId!);
                await journal.clear();
              } catch (_) {
                warnings.add(
                  'Rolled-back recovery cleanup will retry at startup.',
                );
              }
            } catch (_) {
              WorkspaceAccess.recoveryRequired.value = true;
              return RestoreResult(
                RestoreStatus.recoveryRequired,
                error:
                    'Recovery could not finish. Existing data and verified recovery copies were retained. Free storage and retry recovery before using the workspace.',
              );
            }
          } else if (operationId != null) {
            try {
              await RestoreRecovery.cleanup(root, operationId);
            } catch (_) {
              warnings.add('Incomplete staging cleanup is pending.');
            }
          }
          return RestoreResult(
            error is BackupCanceled
                ? RestoreStatus.canceled
                : RestoreStatus.failed,
            failed: error is BackupCanceled || error is NoteAccessDenied
                ? {}
                : snapshot?.counts ?? {},
            warnings: warnings,
            error: error is BackupCanceled
                ? null
                : error is NoteAccessDenied
                ? 'Private import requires an authenticated target PIN session.'
                : error is FormatException
                ? error.message
                : error is FileSystemException &&
                      error.message.startsWith('Insufficient free storage')
                ? error.message
                : 'Storage or import operation failed. No completed import was confirmed.',
          );
        } finally {
          try {
            await journal?.close();
          } catch (_) {
            debugPrint('Recovery journal close deferred.');
          }
        }
      });
    } on WorkspaceRecoveryRequired {
      return RestoreResult(
        RestoreStatus.recoveryRequired,
        error: 'Finish pending recovery before importing.',
      );
    } catch (_) {
      return RestoreResult(
        RestoreStatus.failed,
        error: 'Backup could not be opened. No import was confirmed.',
      );
    }
  }

  Future<Map<String, int>> _counts() async {
    final result = <String, int>{};
    final db = await _database.db;
    for (final table in WorkspaceSnapshot.schemas.keys) {
      result[table] = table == 'notes' || table == 'attachments'
          ? (await db.rawQuery('SELECT COUNT(*) AS c FROM $table')).single['c']
                as int
          : (await _productivity
                        .customSelect('SELECT COUNT(*) AS c FROM $table')
                        .getSingle())
                    .data['c']
                as int;
    }
    return result;
  }

  Future<Map<String, Map<int, int>>> _allocateIds(
    WorkspaceSnapshot snapshot,
  ) async {
    final db = await _database.db;
    final maps = <String, Map<int, int>>{};
    for (final table in WorkspaceSnapshot.schemas.keys.where(
      (key) => key != 'task_label_links',
    )) {
      final query = 'SELECT MAX(id) AS max FROM $table';
      final maximum = table == 'notes' || table == 'attachments'
          ? (await db.rawQuery(query)).single['max']
          : (await _productivity.customSelect(query).getSingle()).data['max'];
      final seqQuery = "SELECT seq FROM sqlite_sequence WHERE name='$table'";
      final sequence = table == 'notes' || table == 'attachments'
          ? await db.rawQuery(seqQuery)
          : (await _productivity.customSelect(seqQuery).get())
                .map((row) => row.data)
                .toList();
      var next = (maximum as int?) ?? 0;
      if (sequence.isNotEmpty && (sequence.single['seq'] as int) > next) {
        next = sequence.single['seq'] as int;
      }
      final references = switch (table) {
        'notes' => [
          "SELECT MAX(note_id) AS value FROM tasks",
          "SELECT MAX(note_id) AS value FROM schedules",
          "SELECT MAX(owner_id) AS value FROM reminders WHERE owner_type='note'",
        ],
        'tasks' => [
          "SELECT MAX(task_id) AS value FROM task_subtasks",
          "SELECT MAX(task_id) AS value FROM task_label_links",
          "SELECT MAX(owner_id) AS value FROM reminders WHERE owner_type='task'",
        ],
        'schedules' => [
          "SELECT MAX(owner_id) AS value FROM reminders WHERE owner_type='schedule'",
        ],
        'task_labels' => [
          "SELECT MAX(label_id) AS value FROM task_label_links",
        ],
        _ => <String>[],
      };
      for (final query in references) {
        final value =
            (await _productivity.customSelect(query).getSingle()).data['value']
                as int?;
        if (value != null && value > next) {
          next = value;
        }
      }
      if (table == 'notes') {
        final value =
            (await db.rawQuery(
                  'SELECT MAX(note_id) AS value FROM attachments',
                )).single['value']
                as int?;
        if (value != null && value > next) {
          next = value;
        }
      }
      final ids =
          snapshot.tables[table]!.map((row) => row['id'] as int).toList()
            ..sort();
      maps[table] = {};
      for (final id in ids) {
        next++;
        if (next >= 9007199254740991 ||
            (table == 'reminders' && next > 2147483647)) {
          throw const FormatException(
            'No safe destination identifiers are available.',
          );
        }
        maps[table]![id] = next;
      }
    }
    return maps;
  }
}

Future<WorkspaceSnapshot> _decode(Map<String, dynamic> value) =>
    WorkspaceSnapshot.decode(value);
Future<String> _fileHash(File file) async => (await OwnedMediaStore.digest(
  file,
)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

final workspaceRestoreProvider = Provider<WorkspaceRestore>(
  (ref) => WorkspaceRestore(
    database: ref.read(dbProvider),
    productivity: ref.read(driftDbProvider),
    preferences: ref.read(sharedPreferencesProvider),
    authorization: ref.read(noteAuthorizationProvider),
    onRestored: ref.read(noteRepoProvider).notifyWorkspaceChanged,
  ),
);

// Availability gate only; the restore service always enforces authorization.
// API 35 independent-install and actual process-death recovery passed locally.
final workspaceRestoreReleaseEnabledProvider = Provider<bool>((ref) => true);
