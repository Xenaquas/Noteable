import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import 'owned_media_store.dart';
import 'workspace_access.dart';
import 'workspace_snapshot.dart';

class RestoreDurability {
  static const _channel = MethodChannel('notehaven/backup_io');
  static Future<void> syncDirectory(Directory directory) async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('syncDirectory', {
        'path': directory.path,
      });
    }
  }

  static Future<int?> availableBytes(Directory directory) async =>
      Platform.isAndroid
      ? await _channel.invokeMethod<int>('availableBytes', {
          'path': directory.path,
        })
      : null;
}

/// A separate operational SQLite journal, never part of portable user data.
class RestoreJournal {
  RestoreJournal._(this.database);
  final Database database;
  static const fileName = 'notehaven_restore_journal.db';
  static const legacyFileName = 'noteable_restore_journal.db';
  static Future<RestoreJournal> open(Directory root) async {
    await root.create(recursive: true);
    final file = File(
      AppConstants.resolveDatabasePath(
        root.path,
        primary: fileName,
        legacy: legacyFileName,
      ),
    );
    if (await FileSystemEntity.type(file.path, followLinks: false) ==
        FileSystemEntityType.link) {
      throw const FormatException('Unsafe recovery journal.');
    }
    final db = await openDatabase(
      file.path,
      version: 1,
      singleInstance: false,
      onConfigure: (db) async {
        // This PRAGMA returns a row; Android rejects it through execute().
        final mode = await db.rawQuery('PRAGMA journal_mode=DELETE');
        await db.execute('PRAGMA synchronous=FULL');
        final sync = await db.rawQuery('PRAGMA synchronous');
        if (mode.single.values.single != 'delete' ||
            sync.single.values.single != 2) {
          throw StateError('Recovery journal durability is unavailable.');
        }
      },
      onCreate: (db, _) => db.execute(
        'CREATE TABLE operation(id INTEGER PRIMARY KEY CHECK(id=1), state TEXT NOT NULL, payload TEXT NOT NULL)',
      ),
    );
    try {
      if ((await db.rawQuery('PRAGMA quick_check')).single.values.single !=
          'ok') {
        throw const FormatException('Recovery journal integrity check failed.');
      }
      return RestoreJournal._(db);
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> read() async {
    final rows = await database.query('operation');
    if (rows.isEmpty) {
      return null;
    }
    if (rows.length != 1 || rows.single['id'] != 1) {
      throw const FormatException('Invalid recovery journal.');
    }
    final payload = rows.single['payload'] as String;
    if (payload.length > 16 * 1024 * 1024) {
      throw const FormatException('Recovery journal is too large.');
    }
    final body = jsonDecode(payload) as Map<String, dynamic>;
    body['state'] = rows.single['state'];
    RestoreRecovery.validate(body);
    return body;
  }

  Future<void> prepare(Map<String, dynamic> body) async {
    if (await read() != null) {
      throw StateError('A previous recovery operation remains.');
    }
    await database.insert('operation', {
      'id': 1,
      'state': 'prepared',
      'payload': jsonEncode(body),
    });
  }

  Future<void> mark(String state) => database
      .update('operation', {'state': state}, where: 'id=1')
      .then((count) {
        if (count != 1) {
          throw StateError('Recovery checkpoint was not recorded.');
        }
      });
  Future<void> clear() => database.delete('operation').then((_) {});
  Future<void> close() => database.close();
}

Future<String> restoreRowHash(Map<String, Object?> row) async {
  final keys = row.keys.toList()..sort();
  return WorkspaceSnapshot.sha(
    utf8.encode(jsonEncode({for (final key in keys) key: row[key]})),
  );
}

Future<void> writePortablePreference(
  SharedPreferences prefs,
  String key,
  Object? value,
) async {
  final bool written;
  if (value == null) {
    written = await prefs.remove(key);
  } else if (value is String) {
    written = await prefs.setString(key, value);
  } else if (value is bool) {
    written = await prefs.setBool(key, value);
  } else if (value is int) {
    written = await prefs.setInt(key, value);
  } else if (value is double) {
    written = await prefs.setDouble(key, value);
  } else if (value is List && value.every((v) => v is String)) {
    written = await prefs.setStringList(key, value.cast<String>());
  } else {
    throw const FormatException('Unsupported persisted preference.');
  }
  if (!written) {
    throw const FileSystemException('Preference persistence failed.');
  }
}

class RestoreRecovery {
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );
  static final _digest = RegExp(r'^[0-9a-f]{64}$');
  static final _file = RegExp(r'^[0-9a-f-]{36}\.[a-z0-9]{1,12}$');
  static const _states = {
    'prepared',
    'notes_written',
    'productivity_written',
    'media_published',
    'committed',
    'rolled_back',
  };

  static void validate(Map<String, dynamic> body) {
    try {
      if (!_uuid.hasMatch(body['id'] as String) ||
          !_states.contains(body['state'])) {
        throw const FormatException();
      }
      final hashes = body['hashes'] as Map;
      final counts = body['beforeCounts'] as Map;
      if (hashes.length != WorkspaceSnapshot.schemas.length ||
          counts.length != WorkspaceSnapshot.schemas.length) {
        throw const FormatException();
      }
      var total = 0;
      for (final table in WorkspaceSnapshot.schemas.keys) {
        final entries = hashes[table] as Map;
        if (counts[table] is! int || (counts[table] as int) < 0) {
          throw const FormatException();
        }
        for (final entry in entries.entries) {
          final key = entry.key as String;
          final valid = table == 'task_label_links'
              ? RegExp(r'^[1-9][0-9]*:[1-9][0-9]*$').hasMatch(key)
              : RegExp(r'^[1-9][0-9]*$').hasMatch(key);
          if (!valid ||
              key.split(':').any((part) {
                final id = int.tryParse(part);
                return id == null || id <= 0 || id > 0x7fffffffffffffff;
              }) ||
              !_digest.hasMatch(entry.value as String) ||
              ++total > WorkspaceSnapshot.maxRecords) {
            throw const FormatException();
          }
        }
      }
      final prefs = body['preferences'] as Map;
      if (prefs.keys.any(
        (key) => !WorkspaceSnapshot.portablePreferences.contains(key),
      )) {
        throw const FormatException();
      }
      final files = body['files'] as List;
      if (files.length > WorkspaceSnapshot.maxFiles) {
        throw const FormatException();
      }
      final unique = <String>{};
      for (final dynamic file in files) {
        if (!_file.hasMatch(file['name'] as String) ||
            !unique.add(file['name'] as String) ||
            !_digest.hasMatch(file['sha256'] as String) ||
            file['size'] is! int ||
            file['size'] < 0 ||
            file['size'] > WorkspaceSnapshot.maxSingleMediaBytes) {
          throw const FormatException();
        }
      }
      final copies = body['copies'] as Map;
      if (copies.length != 2) {
        throw const FormatException();
      }
      for (final key in ['notes', 'productivity']) {
        if (!_digest.hasMatch(copies[key]['sha256'] as String) ||
            copies[key]['size'] is! int ||
            copies[key]['size'] <= 0) {
          throw const FormatException();
        }
      }
    } catch (_) {
      throw const FormatException(
        'Recovery journal is malformed; data and recovery copies retained.',
      );
    }
  }

  static Future<Directory> operationDirectory(Directory root, String id) async {
    if (!_uuid.hasMatch(id)) {
      throw const FormatException('Unsafe recovery operation.');
    }
    final dir = Directory(p.join(root.path, 'restore-work', id));
    final parent = dir.parent;
    if (await FileSystemEntity.type(parent.path, followLinks: false) ==
            FileSystemEntityType.link ||
        await FileSystemEntity.type(dir.path, followLinks: false) ==
            FileSystemEntityType.link) {
      throw const FormatException('Unsafe recovery directory.');
    }
    if (await dir.exists()) {
      if (!p.isWithin(
        await root.resolveSymbolicLinks(),
        await dir.resolveSymbolicLinks(),
      )) {
        throw const FormatException('Recovery directory escaped workspace.');
      }
    }
    return dir;
  }

  /// Called before either normal database service opens. False means cleanup deferred.
  static Future<bool> recover(Directory root, SharedPreferences prefs) =>
      WorkspaceAccess.recover(() async {
        if (!await File(p.join(root.path, RestoreJournal.fileName)).exists()) {
          WorkspaceAccess.recoveryRequired.value = false;
          return true;
        }
        RestoreJournal? journal;
        try {
          journal = await RestoreJournal.open(root);
          final operation = await journal.read();
          if (operation == null) {
            WorkspaceAccess.recoveryRequired.value = false;
            return true;
          }
          if (operation['state'] != 'committed' &&
              operation['state'] != 'rolled_back') {
            WorkspaceAccess.recoveryRequired.value = true;
            await rollback(root, prefs, operation);
            await journal.mark('rolled_back');
          }
          WorkspaceAccess.recoveryRequired.value = false;
          try {
            await cleanup(root, operation['id'] as String);
            await journal.clear();
            return true;
          } on FileSystemException {
            return false;
          }
        } catch (_) {
          WorkspaceAccess.recoveryRequired.value = true;
          rethrow;
        } finally {
          await journal?.close();
        }
      });

  static Future<void> cleanup(Directory root, String id) async {
    final directory = await operationDirectory(root, id);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
      await RestoreDurability.syncDirectory(directory.parent);
    }
  }

  static Future<void> cleanupAbandonedStaging(Directory root) async {
    final parent = Directory(p.join(root.path, 'restore-work'));
    if (!await parent.exists() ||
        await FileSystemEntity.type(parent.path, followLinks: false) ==
            FileSystemEntityType.link) {
      return;
    }
    String? active;
    if (await File(p.join(root.path, RestoreJournal.fileName)).exists()) {
      final journal = await RestoreJournal.open(root);
      try {
        active = (await journal.read())?['id'] as String?;
      } finally {
        await journal.close();
      }
    }
    var inspected = 0;
    await for (final entity in parent.list(followLinks: false)) {
      if (++inspected > 4096) {
        break;
      }
      final id = p.basename(entity.path);
      if (entity is! Directory || !_uuid.hasMatch(id) || id == active) {
        continue;
      }
      final marker = File(p.join(entity.path, 'staging.marker'));
      if (await FileSystemEntity.type(marker.path, followLinks: false) ==
              FileSystemEntityType.file &&
          await marker.length() == 36 &&
          await marker.readAsString() == id) {
        await cleanup(root, id);
      }
    }
  }

  static Future<void> rollback(
    Directory root,
    SharedPreferences prefs,
    Map<String, dynamic> operation,
  ) async {
    validate(operation);
    final stage = await operationDirectory(root, operation['id'] as String);
    final copies = operation['copies'] as Map;
    for (final key in ['notes', 'productivity']) {
      final copy = File(p.join(stage.path, '$key.before.db'));
      if (await FileSystemEntity.type(copy.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await copy.length() != copies[key]['size'] ||
          (await OwnedMediaStore.digest(
                copy,
              )).map((b) => b.toRadixString(16).padLeft(2, '0')).join() !=
              copies[key]['sha256']) {
        throw const FormatException(
          'Verified pre-import recovery copy is unavailable.',
        );
      }
    }
    final noteFile = File(
      AppConstants.resolveDatabasePath(
        root.path,
        primary: AppConstants.databaseName,
        legacy: AppConstants.legacyDatabaseName,
      ),
    );
    final driftFile = File(
      AppConstants.resolveDatabasePath(
        root.path,
        primary: AppConstants.driftDatabaseName,
        legacy: AppConstants.legacyDriftDatabaseName,
      ),
    );
    if (!await noteFile.exists() || !await driftFile.exists()) {
      throw const FormatException(
        'Workspace database missing; recovery copies retained.',
      );
    }
    Database? notes;
    Database? productivity;
    try {
      notes = await openDatabase(noteFile.path, singleInstance: false);
      productivity = await openDatabase(driftFile.path, singleInstance: false);
      await notes.execute('PRAGMA synchronous=FULL');
      await productivity.execute('PRAGMA synchronous=FULL');
      final hashes = operation['hashes'] as Map;
      // Verify all ownership proofs before deleting any reserved record.
      for (final table in WorkspaceSnapshot.schemas.keys) {
        final db = table == 'notes' || table == 'attachments'
            ? notes
            : productivity;
        final rows = await selectedRows(db, table, hashes);
        for (final row in rows) {
          final key = table == 'task_label_links'
              ? '${row['task_id']}:${row['label_id']}'
              : '${row['id']}';
          if ((hashes[table] as Map)[key] != await restoreRowHash(row)) {
            throw const FormatException(
              'Recovery ownership mismatch; automatic rollback stopped.',
            );
          }
        }
      }
      final store = OwnedMediaStore(documents: () async => root);
      for (final dynamic file in operation['files'] as List) {
        final target = File(p.join(root.path, 'media', file['name'] as String));
        if (await target.exists() &&
            (!await store.isOwned(target.path) ||
                await target.length() != file['size'] ||
                (await OwnedMediaStore.digest(
                      target,
                    )).map((b) => b.toRadixString(16).padLeft(2, '0')).join() !=
                    file['sha256'])) {
          throw const FormatException('Recovery media ownership mismatch.');
        }
      }
      await productivity.transaction((txn) async {
        for (final table in [
          'task_label_links',
          'reminders',
          'task_subtasks',
          'schedules',
          'tasks',
          'task_labels',
        ]) {
          await deleteRows(txn, table, hashes);
        }
      });
      await notes.transaction((txn) async {
        for (final table in ['attachments', 'notes']) {
          await deleteRows(txn, table, hashes);
        }
      });
      for (final dynamic file in operation['files'] as List) {
        await store.deleteOwned(
          p.join(root.path, 'media', file['name'] as String),
        );
      }
      if (await Directory(p.join(root.path, 'media')).exists()) {
        await RestoreDurability.syncDirectory(
          Directory(p.join(root.path, 'media')),
        );
      }
      for (final entry in (operation['preferences'] as Map).entries) {
        await writePortablePreference(prefs, entry.key as String, entry.value);
      }
      await prefs.reload();
      final counts = await workspaceCounts(notes, productivity);
      if (counts.entries.any(
            (e) => e.value != (operation['beforeCounts'] as Map)[e.key],
          ) ||
          (operation['preferences'] as Map).entries.any(
            (e) =>
                jsonEncode(prefs.get(e.key as String)) != jsonEncode(e.value),
          )) {
        throw const FormatException(
          'Rollback verification failed; recovery copies retained.',
        );
      }
    } finally {
      await notes?.close();
      await productivity?.close();
    }
  }

  static Future<Map<String, int>> workspaceCounts(
    DatabaseExecutor notes,
    DatabaseExecutor productivity,
  ) async {
    final counts = <String, int>{};
    for (final table in WorkspaceSnapshot.schemas.keys) {
      final db = table == 'notes' || table == 'attachments'
          ? notes
          : productivity;
      counts[table] =
          (await db.rawQuery(
                'SELECT COUNT(*) AS count FROM $table',
              )).single['count']
              as int;
    }
    return counts;
  }

  static List<int> _ids(String table, Map hashes) => (hashes[table] as Map).keys
      .map((key) => int.parse(key as String))
      .toList();
  static Future<List<Map<String, Object?>>> selectedRows(
    DatabaseExecutor db,
    String table,
    Map hashes,
  ) async {
    final ids = table == 'task_label_links'
        ? _ids('tasks', hashes)
        : _ids(table, hashes);
    final rows = <Map<String, Object?>>[];
    for (var offset = 0; offset < ids.length; offset += 400) {
      final batch = ids.sublist(offset, (offset + 400).clamp(0, ids.length));
      rows.addAll(
        await db.query(
          table,
          where:
              '${table == 'task_label_links' ? 'task_id' : 'id'} IN (${List.filled(batch.length, '?').join(',')})',
          whereArgs: batch,
        ),
      );
    }
    return rows;
  }

  static Future<void> deleteRows(
    DatabaseExecutor db,
    String table,
    Map hashes,
  ) async {
    final ids = table == 'task_label_links'
        ? _ids('tasks', hashes)
        : _ids(table, hashes);
    for (var offset = 0; offset < ids.length; offset += 400) {
      final batch = ids.sublist(offset, (offset + 400).clamp(0, ids.length));
      await db.delete(
        table,
        where:
            '${table == 'task_label_links' ? 'task_id' : 'id'} IN (${List.filled(batch.length, '?').join(',')})',
        whereArgs: batch,
      );
    }
  }
}
