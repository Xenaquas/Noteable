import 'dart:io';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/attachment_entity.dart';
import '../../domain/entities/note_entity.dart';
import '../../domain/repositories/note_repository.dart' as domain;
import '../local/databases/app_database.dart';
import '../models/attachment_model.dart';
import '../models/note_model.dart';
import '../../core/services/note_authorization.dart';
import '../../core/services/owned_media_store.dart';
import '../../core/services/workspace_access.dart';

class NoteRepository implements domain.NoteRepository {
  final AppDatabase _db;
  NoteRepository(this._db, {NoteAuthorization? authorization})
    : _authorization = authorization ?? NoteAuthorization();
  final NoteAuthorization _authorization;
  late final OwnedMediaStore _media = OwnedMediaStore(
    documents: () => _db.directory,
  );

  @override
  Future<bool> isNoteLocked(int id) => WorkspaceAccess.run(() async {
    final rows = await (await _db.db).query(
      'notes',
      columns: ['is_locked'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Note not found');
    }
    return rows.single['is_locked'] == 1;
  });

  Future<void> _require(int id, NoteOperation operation) async {
    final rows = await (await _db.db).query(
      'notes',
      columns: ['is_locked', 'is_deleted'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty || rows.single['is_deleted'] == 1) {
      throw StateError('Note not found');
    }
    if (rows.single['is_locked'] == 1) {
      _authorization.require(id, operation);
    }
  }

  Future<bool> _authorizeMutation(
    DatabaseExecutor db,
    int id,
    NoteOperation operation, {
    bool? nextLocked,
    bool allowDeleted = false,
  }) async {
    final rows = await db.query(
      'notes',
      columns: ['is_locked', 'is_deleted'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Note not found');
    }
    if (!allowDeleted && rows.single['is_deleted'] == 1) {
      throw StateError('Note is deleted');
    }
    final locked = rows.single['is_locked'] == 1;
    if (locked) {
      _authorization.require(id, operation);
    }
    if (nextLocked != null && nextLocked != locked) {
      _authorization.require(id, NoteOperation.changeLock);
    }
    return locked;
  }

  NoteEntity _summary(NoteEntity note) => !note.isLocked
      ? note
      : NoteEntity(
          id: note.id,
          title: 'Locked note',
          category: '',
          contentJson: '[]',
          contentPlain: '',
          isLocked: true,
          isPinned: false,
          createdAt: DateTime.fromMillisecondsSinceEpoch(0),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
        );

  @override
  Future<NoteEntity?> getNoteSummary(int id) => WorkspaceAccess.run(() async {
    final rows = await (await _db.db).query(
      'notes',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : _summary(_noteFromModel(NoteModel.fromMap(rows.single)));
  });

  final StreamController<void> _changeController = StreamController.broadcast();

  @override
  Stream<void> get changes => _changeController.stream;

  void _emitChange() {
    if (!_changeController.isClosed) {
      _changeController.add(null);
    }
  }

  @override
  void notifyWorkspaceChanged() => _emitChange();

  @override
  Future<int> createEmptyNote({String category = 'Personal'}) => insertNote(
    NoteEntity(
      id: null,
      title: '',
      category: category,
      contentJson: '[]',
      contentPlain: '',
      isLocked: false,
      isPinned: false,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
  );

  @override
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  }) => WorkspaceAccess.run(() async {
    final Database db = await _db.db;
    final rows = await db.query(
      'notes',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    if (rows.single['is_locked'] == 1) {
      _authorization.require(id, operation);
      _authorization.require(id, NoteOperation.read);
    }
    return _noteFromModel(NoteModel.fromMap(rows.first));
  });

  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) => WorkspaceAccess.run(() async {
    final Database db = await _db.db;
    final rows = await db.query(
      'notes',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'is_pinned DESC, updated_at DESC',
    );
    return rows
        .map(NoteModel.fromMap)
        .map(_noteFromModel)
        .map(_summary)
        .toList();
  });

  @override
  Future<List<NoteEntity>> searchNotes(String q) => WorkspaceAccess.run(() async {
    final Database db = await _db.db;
    final query = '%$q%';
    final rows = await db.query(
      'notes',
      where:
          '(title LIKE ? OR content_plain LIKE ?) AND is_locked = 0 AND is_deleted = 0',
      whereArgs: [query, query],
      orderBy: 'updated_at DESC',
    );
    return rows.map(NoteModel.fromMap).map(_noteFromModel).toList();
  });

  @override
  Future<int> upsert(NoteEntity note) => _store(note);

  @override
  Future<int> insertNote(NoteEntity note) {
    if (note.id != null) {
      throw ArgumentError('Insertion requires an unassigned ID');
    }
    return _store(note);
  }

  @override
  Future<void> updateNote(NoteEntity note) async {
    if (note.id == null) {
      throw ArgumentError('Update requires an existing ID');
    }
    await _store(note);
  }

  @override
  Future<int> saveNoteWithAttachments(
    NoteEntity note,
    List<AttachmentEntity> attachments,
  ) => _store(note, attachments: attachments);

  Map<String, Object?> _noteMap(NoteEntity note) => {
    'title': note.title,
    'category': note.category,
    'content_json': note.contentJson,
    'content_plain': note.contentPlain,
    'is_locked': note.isLocked ? 1 : 0,
    'is_pinned': note.isPinned ? 1 : 0,
    'created_at': note.createdAt.millisecondsSinceEpoch,
    'updated_at': note.updatedAt.millisecondsSinceEpoch,
  };

  Future<List<AttachmentEntity>> _prepareMedia(
    List<AttachmentEntity> attachments,
    Set<String> created, {
    Set<String> existingPaths = const {},
  }) async {
    final prepared = <AttachmentEntity>[];
    for (final attachment in attachments) {
      if (existingPaths.contains(attachment.localPath) &&
          !await File(attachment.localPath).exists()) {
        prepared.add(
          attachment,
        ); // Preserve unavailable legacy metadata, never invent bytes.
        continue;
      }
      final owned = await _media.importFile(
        attachment.localPath,
        extension: attachment.extension,
      );
      if (!p.equals(p.normalize(attachment.localPath), p.normalize(owned))) {
        created.add(owned);
      }
      prepared.add(attachment.copyWith(localPath: owned));
    }
    return prepared;
  }

  Future<void> _cleanupUnused(Iterable<String> paths) async {
    // Cleanup is retryable maintenance, never a reason to retry a committed insert.
    try {
      final db = await _db.db;
      final references = await db.query('attachments', columns: ['path']);
      final identities = await Future.wait(
        references.map(
          (row) => OwnedMediaStore.identity(row['path'] as String),
        ),
      );
      for (final path in paths.toSet()) {
        final identity = await OwnedMediaStore.identity(path);
        if (!identities.any((reference) => p.equals(reference, identity))) {
          await _media.deleteOwned(path);
        }
      }
    } catch (_) {
      debugPrint('Unused media cleanup deferred until startup.');
    }
  }

  Future<void> recoverUnusedMedia() => WorkspaceAccess.run(() async {
    final rows = await (await _db.db).query('attachments', columns: ['path']);
    await _media.collectUnused(
      rows.map((row) => row['path'] as String).toSet(),
    );
  });

  Future<void> _replaceRows(
    DatabaseExecutor txn,
    int id,
    List<AttachmentEntity> attachments,
  ) async {
    final old = await txn.query(
      'attachments',
      where: 'note_id = ?',
      whereArgs: [id],
    );
    await txn.delete('attachments', where: 'note_id = ?', whereArgs: [id]);
    final used = <int>{};
    for (var i = 0; i < attachments.length; i++) {
      final a = attachments[i];
      final matches = old.where(
        (row) =>
            !used.contains(row['id']) &&
            ((a.id != null && a.id == row['id']) || a.localPath == row['path']),
      );
      final previous = matches.isEmpty ? null : matches.first;
      if (previous != null) used.add(previous['id'] as int);
      await txn.insert('attachments', {
        if (previous != null) 'id': previous['id'],
        'note_id': id,
        'type': a.type,
        'path': a.localPath,
        'name': a.name,
        'mime': a.mime,
        'sort_index': i,
        'created_at':
            previous?['created_at'] ?? DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  Future<int> _store(NoteEntity note, {List<AttachmentEntity>? attachments}) =>
      WorkspaceAccess.run(() async {
        if (note.id == null && note.isLocked) {
          throw NoteAccessDenied();
        }
        final db = await _db.db;
        if (note.id != null) {
          await _authorizeMutation(
            db,
            note.id!,
            NoteOperation.edit,
            nextLocked: note.isLocked,
          );
        }
        final created = <String>{};
        final obsolete = <String>{};
        try {
          final existingPaths = note.id == null
              ? <String>{}
              : (await db.query(
                  'attachments',
                  columns: ['path'],
                  where: 'note_id = ?',
                  whereArgs: [note.id],
                )).map((row) => row['path'] as String).toSet();
          final prepared = attachments == null
              ? null
              : await _prepareMedia(
                  attachments,
                  created,
                  existingPaths: existingPaths,
                );
          final id = await db.transaction((txn) async {
            final wasLocked = note.id == null
                ? false
                : await _authorizeMutation(
                    txn,
                    note.id!,
                    NoteOperation.edit,
                    nextLocked: note.isLocked,
                  );
            final id = note.id ?? await txn.insert('notes', _noteMap(note));
            if (note.id != null) {
              final count = await txn.update(
                'notes',
                _noteMap(note),
                where: 'id = ? AND is_deleted = 0',
                whereArgs: [id],
              );
              if (count != 1) {
                throw StateError('Note update did not affect one record');
              }
            }
            if (prepared != null) {
              obsolete.addAll(
                (await txn.query(
                  'attachments',
                  columns: ['path'],
                  where: 'note_id = ?',
                  whereArgs: [id],
                )).map((row) => row['path'] as String),
              );
              await _replaceRows(txn, id, prepared);
            }
            if (wasLocked) {
              _authorization.require(id, NoteOperation.edit);
            }
            if (wasLocked != note.isLocked) {
              _authorization.require(id, NoteOperation.changeLock);
            }
            return id;
          });
          await _cleanupUnused(obsolete);
          _emitChange();
          return id;
        } catch (_) {
          await _cleanupUnused(created);
          rethrow;
        }
      });

  @override
  Future<void> deleteNote(int id) => WorkspaceAccess.run(() async {
    final db = await _db.db;
    await db.transaction((txn) async {
      final locked = await _authorizeMutation(
        txn,
        id,
        NoteOperation.delete,
        allowDeleted: true,
      );
      await txn.update(
        'notes',
        {'is_deleted': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (locked) {
        _authorization.require(id, NoteOperation.delete);
      }
    });
    // Retain note identity, bytes and all cross-database relationships for Undo.
    _emitChange();
  });

  @override
  Future<bool> restoreDeletedNote(int id) => WorkspaceAccess.run(() async {
    final db = await _db.db;
    final restored = await db.transaction((txn) async {
      final locked = await _authorizeMutation(
        txn,
        id,
        NoteOperation.delete,
        allowDeleted: true,
      );
      final count = await txn.update(
        'notes',
        {'is_deleted': 0},
        where: 'id = ? AND is_deleted = 1',
        whereArgs: [id],
      );
      if (locked) {
        _authorization.require(id, NoteOperation.delete);
      }
      return count == 1;
    });
    if (restored) _emitChange();
    return restored;
  });

  // Attachments (Phase 1 reorderable)
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) => WorkspaceAccess.run(() async {
    await _require(noteId, NoteOperation.attachment);
    final Database db = await _db.db;
    final rows = await db.query(
      'attachments',
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'sort_index ASC',
    );
    await _require(noteId, NoteOperation.attachment);
    return rows
        .map(AttachmentModel.fromMap)
        .map((m) => _attachmentFromModel(m))
        .toList();
  });

  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  ) => WorkspaceAccess.run(() async {
    if (noteIds.isEmpty) {
      return {};
    }
    final Database db = await _db.db;
    final Map<int, List<AttachmentEntity>> result = {};
    final protectedIds = <int>{};

    const int chunkSize = 500;
    for (var i = 0; i < noteIds.length; i += chunkSize) {
      final end = (i + chunkSize < noteIds.length)
          ? i + chunkSize
          : noteIds.length;
      final chunk = noteIds.sublist(i, end);

      final placeholders = List.filled(chunk.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT a.*, n.is_locked AS owner_locked FROM attachments a '
        'INNER JOIN notes n ON n.id = a.note_id '
        'WHERE n.is_deleted = 0 AND a.note_id IN ($placeholders) ORDER BY a.sort_index ASC',
        chunk,
      );

      for (final row in rows) {
        final model = AttachmentModel.fromMap(row);
        final entity = _attachmentFromModel(model);
        if (row['owner_locked'] == 1) {
          protectedIds.add(entity.noteId);
          if (!_authorization.allows(entity.noteId, NoteOperation.attachment)) {
            continue;
          }
        }
        if (!result.containsKey(entity.noteId)) {
          result[entity.noteId] = [];
        }
        result[entity.noteId]!.add(entity);
      }
    }
    result.removeWhere(
      (id, _) =>
          protectedIds.contains(id) &&
          !_authorization.allows(id, NoteOperation.attachment),
    );
    return result;
  });

  @override
  Future<void> replaceAttachments({
    required int noteId,
    required List<AttachmentEntity> attachments,
  }) => WorkspaceAccess.run(() async {
    await _require(noteId, NoteOperation.edit);
    final db = await _db.db;
    final created = <String>{};
    final old = <String>{};
    try {
      final existingPaths = (await db.query(
        'attachments',
        columns: ['path'],
        where: 'note_id = ?',
        whereArgs: [noteId],
      )).map((row) => row['path'] as String).toSet();
      final prepared = await _prepareMedia(
        attachments,
        created,
        existingPaths: existingPaths,
      );
      await db.transaction((txn) async {
        final locked = await _authorizeMutation(
          txn,
          noteId,
          NoteOperation.edit,
        );
        old.addAll(
          (await txn.query(
            'attachments',
            columns: ['path'],
            where: 'note_id = ?',
            whereArgs: [noteId],
          )).map((row) => row['path'] as String),
        );
        await _replaceRows(txn, noteId, prepared);
        if (locked) {
          _authorization.require(noteId, NoteOperation.edit);
        }
      });
      await _cleanupUnused(old);
      _emitChange();
    } catch (_) {
      await _cleanupUnused(created);
      rethrow;
    }
  });

  AttachmentEntity _attachmentFromModel(AttachmentModel m) {
    final ext = p.extension(m.path).replaceFirst('.', '').toLowerCase();
    return AttachmentEntity(
      id: m.id,
      noteId: m.noteId,
      name: m.name ?? p.basename(m.path),
      localPath: m.path,
      extension: ext,
      type: m.type,
      mime: m.mime,
      sortIndex: m.sortIndex,
    );
  }

  @override
  Future<List<AttachmentEntity>> listAllAttachments() => WorkspaceAccess.run(() async {
    final db = await _db.db;
    final rows = await db.rawQuery(
      'SELECT a.*, n.is_locked AS owner_locked FROM attachments a '
      'INNER JOIN notes n ON n.id = a.note_id WHERE n.is_deleted = 0 ORDER BY a.created_at DESC',
    );
    return rows
        .where(
          (row) =>
              row['owner_locked'] != 1 ||
              _authorization.allows(
                row['note_id'] as int,
                NoteOperation.attachment,
              ),
        )
        .map(AttachmentModel.fromMap)
        .map((m) => _attachmentFromModel(m))
        .toList();
  });

  NoteEntity _noteFromModel(NoteModel m) {
    return NoteEntity(
      id: m.id,
      title: m.title,
      category: m.category,
      contentJson: m.contentJson,
      contentPlain: m.contentPlain,
      isLocked: m.isLocked,
      isPinned: m.isPinned,
      createdAt: DateTime.fromMillisecondsSinceEpoch(m.createdAt),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(m.updatedAt),
    );
  }
}
