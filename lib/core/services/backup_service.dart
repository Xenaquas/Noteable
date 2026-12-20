import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../data/local/databases/app_database.dart';
import '../../data/local/databases/app_drift_database.dart';
import '../../domain/entities/note_entity.dart';
import '../../domain/repositories/note_repository.dart';
import '../../presentation/view_models/di.dart';
import 'backup_archive.dart';
import 'note_authorization.dart';
import 'owned_media_store.dart';
import 'workspace_access.dart';
import 'workspace_snapshot.dart';

class BackupCanceled implements Exception {}

class BackupCancellation {
  bool _canceled = false;
  void cancel() {
    _canceled = true;
  }

  void check() {
    if (_canceled) {
      throw BackupCanceled();
    }
  }
}

class BackupArtifact {
  BackupArtifact(this.file, this.counts, this.mediaBytes);
  final File file;
  final Map<String, int> counts;
  final int mediaBytes;
}

class BackupService {
  BackupService(
    this._noteRepo, {
    AppDatabase? database,
    AppDriftDatabase? productivity,
    SharedPreferences? preferences,
    NoteAuthorization? authorization,
  }) : _database = database,
       _productivity = productivity,
       _preferences = preferences,
       _authorization = authorization;
  final NoteRepository _noteRepo;
  final AppDatabase? _database;
  final AppDriftDatabase? _productivity;
  final SharedPreferences? _preferences;
  final NoteAuthorization? _authorization;

  void _configured() {
    if (_database == null ||
        _productivity == null ||
        _preferences == null ||
        _authorization == null) {
      throw StateError('Secure workspace backup dependencies are unavailable.');
    }
  }

  // Plaintext entry points cannot silently produce incomplete backups.
  Future<void> exportAllNotes() async =>
      throw UnsupportedError('Use encrypted workspace backup.');
  Future<void> exportNote(NoteEntity note) async =>
      throw UnsupportedError('Use encrypted workspace backup.');
  Future<void> restoreFromBackup() async =>
      throw UnsupportedError('Validated workspace restore is unavailable.');

  Future<List<NoteEntity>> listNotes() async {
    final summaries = await _noteRepo.listNotes();
    for (final note in summaries.where((note) => note.isLocked)) {
      if (_authorization == null) {
        throw NoteAccessDenied();
      }
      _authorization.require(note.id!, NoteOperation.export);
    }
    return summaries;
  }

  Future<BackupArtifact> createWorkspaceBackup({
    required String passphrase,
    int? noteId,
    BackupCancellation? cancellation,
    void Function(String)? onProgress,
  }) => WorkspaceAccess.run(() async {
    _configured();
    BackupArchive.validatePassphrase(passphrase);
    final token = cancellation ?? BackupCancellation();
    void progress(String stage) {
      token.check();
      WorkspaceAccess.withoutLease(() => onProgress?.call(stage));
      token.check();
    }

    progress('Reading workspace');
    final db = await _database!.db;
    final tables = <String, List<Map<String, dynamic>>>{};
    var recordCount = 0;
    var recordBytes = 0;
    for (final schema in WorkspaceSnapshot.schemas.entries) {
      if (noteId != null &&
          schema.key != 'notes' &&
          schema.key != 'attachments') {
        continue;
      }
      final lengths = schema.value.entries
          .where((e) => e.value.endsWith('s'))
          .map((e) => 'COALESCE(length(CAST(${e.key} AS BLOB)),0)')
          .join('+');
      final sql =
          'SELECT COUNT(*) AS records, COALESCE(SUM(${lengths.isEmpty ? '0' : lengths}),0) AS bytes FROM ${schema.key}${noteId == null ? '' : ' WHERE ${schema.key == 'notes' ? 'id' : 'note_id'} = ?'}';
      final summary = schema.key == 'notes' || schema.key == 'attachments'
          ? (await db.rawQuery(sql, noteId == null ? null : [noteId])).single
          : (await _productivity!.customSelect(sql).getSingle()).data;
      recordCount += summary['records'] as int;
      recordBytes += summary['bytes'] as int;
      if (recordCount > WorkspaceSnapshot.maxRecords ||
          recordBytes > BackupArchive.maxPlainBytes) {
        throw const FormatException('Workspace exceeds backup record limits.');
      }
    }
    for (final table in WorkspaceSnapshot.schemas.keys) {
      if (noteId != null && table != 'notes' && table != 'attachments') {
        tables[table] = [];
        continue;
      }
      final rows = table == 'notes' || table == 'attachments'
          ? await db.query(
              table,
              orderBy: 'id',
              where: noteId == null
                  ? null
                  : table == 'notes'
                  ? 'id = ?'
                  : 'note_id = ?',
              whereArgs: noteId == null ? null : [noteId],
            )
          : (await _productivity!
                    .customSelect(
                      'SELECT * FROM $table ORDER BY ${table == 'task_label_links' ? 'task_id, label_id' : 'id'}',
                    )
                    .get())
                .map((row) => row.data)
                .toList();
      tables[table] = rows
          .map(
            (row) => Map<String, dynamic>.from(row)..remove('notification_id'),
          )
          .toList();
    }
    if (noteId != null) {
      tables['notes']!.removeWhere((row) => row['id'] != noteId);
      if (tables['notes']!.length != 1) {
        throw const FormatException('Selected note no longer exists.');
      }
      tables['attachments']!.removeWhere((row) => row['note_id'] != noteId);
      for (final key in tables.keys.where(
        (key) => key != 'notes' && key != 'attachments',
      )) {
        tables[key]!.clear();
      }
    }
    void authorize() {
      for (final row in tables['notes']!.where(
        (row) => row['is_locked'] == 1,
      )) {
        _authorization!.require(row['id'] as int, NoteOperation.export);
      }
    }

    authorize();
    final preferences = <String, dynamic>{
      for (final key in WorkspaceSnapshot.portablePreferences)
        if (noteId == null && _preferences!.containsKey(key))
          key: _preferences.get(key),
    };
    final media = <String, Uint8List>{};
    var mediaTotal = 0;
    progress('Reading attachments');
    for (final row in tables['attachments']!) {
      authorize();
      token.check();
      final source = File(row['path'] as String);
      if (!p.isAbsolute(source.path) ||
          await FileSystemEntity.type(source.path, followLinks: false) !=
              FileSystemEntityType.file) {
        throw const FormatException(
          'An attachment is missing or unsafe. Full backup was not created.',
        );
      }
      final length = await source.length();
      if (length > WorkspaceSnapshot.maxSingleMediaBytes ||
          mediaTotal + length > WorkspaceSnapshot.maxMediaBytes ||
          media.length >= WorkspaceSnapshot.maxFiles) {
        throw const FormatException(
          'Workspace exceeds backup media limits (32 MiB per file, 40 MiB total, 4096 files).',
        );
      }
      final builder = BytesBuilder(copy: false);
      var read = 0;
      await for (final chunk in source.openRead()) {
        token.check();
        read += chunk.length;
        if (read > WorkspaceSnapshot.maxSingleMediaBytes ||
            mediaTotal + read > WorkspaceSnapshot.maxMediaBytes) {
          throw const FormatException('Attachment grew beyond backup limits.');
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      if (bytes.length != length ||
          await source.length() != length ||
          !listEquals(
            await OwnedMediaStore.digest(source),
            await _shaBytes(bytes),
          )) {
        throw const FormatException(
          'Attachment changed during backup. Try again.',
        );
      }
      final extension = p
          .extension(source.path)
          .replaceFirst('.', '')
          .toLowerCase();
      final suffix = RegExp(r'^[a-z0-9]{1,12}$').hasMatch(extension)
          ? extension
          : 'bin';
      final path = 'media/${const Uuid().v4()}.$suffix';
      row['path'] = path;
      media[path] = bytes;
      mediaTotal += bytes.length;
    }
    final snapshot = WorkspaceSnapshot(
      tables,
      preferences,
      media,
      scope: noteId == null ? 'workspace' : 'note',
    );
    progress('Validating snapshot');
    final payload = await compute(_encodeSnapshot, snapshot);
    authorize();
    progress('Encrypting backup');
    final encrypted = await BackupArchive.seal(payload, passphrase);
    authorize();
    progress('Verifying encrypted backup');
    await compute(
      _decodeSnapshot,
      await BackupArchive.open(encrypted, passphrase),
    );
    authorize();
    token.check();
    final output = Directory(
      p.join((await _database.directory).path, 'backup-output'),
    );
    await output.create(recursive: true);
    final partial = File(p.join(output.path, '${const Uuid().v4()}.part'));
    final target = File('${partial.path}.nblbackup');
    try {
      progress('Writing encrypted backup');
      await partial.writeAsBytes(encrypted, flush: true);
      if (await partial.length() != encrypted.length ||
          !listEquals(
            await OwnedMediaStore.digest(partial),
            await _shaBytes(encrypted),
          )) {
        throw const FileSystemException(
          'Encrypted backup write verification failed.',
        );
      }
      authorize();
      token.check();
      await partial.rename(target.path);
      return BackupArtifact(target, snapshot.counts, mediaTotal);
    } finally {
      if (await partial.exists()) {
        await partial.delete();
      }
    }
  });
}

Future<List<int>> _shaBytes(List<int> bytes) => compute(_hashBytes, bytes);
Future<List<int>> _hashBytes(List<int> bytes) async =>
    (await Sha256().hash(bytes)).bytes;
Future<Map<String, dynamic>> _encodeSnapshot(WorkspaceSnapshot snapshot) =>
    snapshot.encode();
Future<WorkspaceSnapshot> _decodeSnapshot(Map<String, dynamic> payload) =>
    WorkspaceSnapshot.decode(payload);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    ref.read(noteRepoProvider),
    database: ref.read(dbProvider),
    productivity: ref.read(driftDbProvider),
    preferences: ref.read(sharedPreferencesProvider),
    authorization: ref.read(noteAuthorizationProvider),
  ),
);
