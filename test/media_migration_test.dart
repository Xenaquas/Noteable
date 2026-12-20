import 'dart:io';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/core/services/owned_media_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('schema v1 upgrade retains content and external media references', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final root = await Directory.systemTemp.createTemp('noteable-migration-');
    final legacy = await openDatabase(
      p.join(root.path, 'second_brain.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          "CREATE TABLE notes(id INTEGER PRIMARY KEY, title TEXT, category TEXT, content_json TEXT, content_plain TEXT, is_locked INTEGER, is_pinned INTEGER, created_at INTEGER, updated_at INTEGER)",
        );
        await db.execute(
          "CREATE TABLE attachments(id INTEGER PRIMARY KEY, note_id INTEGER, type TEXT, path TEXT, name TEXT, mime TEXT, sort_index INTEGER, created_at INTEGER)",
        );
      },
    );
    final original = File(p.join(root.path, 'external.txt'));
    await original.writeAsString('fixture');
    await legacy.insert('notes', {
      'id': 87,
      'title': 'Retained',
      'category': 'Personal',
      'content_json': '[]',
      'content_plain': 'original',
      'is_locked': 0,
      'is_pinned': 1,
      'created_at': 12,
      'updated_at': 34,
    });
    await legacy.insert('attachments', {
      'id': 92,
      'note_id': 87,
      'type': 'file',
      'path': original.path,
      'name': 'external.txt',
      'sort_index': 0,
      'created_at': 12,
    });
    await legacy.close();
    final database = AppDatabase.inDirectory(root.path);
    try {
      final repo = NoteRepository(database);
      expect((await repo.getNote(87))!.contentPlain, 'original');
      final media = await repo.listAttachments(87);
      expect(media.single.id, 92);
      await repo.saveNoteWithAttachments((await repo.getNote(87))!, media);
      final owned = (await repo.listAttachments(87)).single;
      expect(owned.id, 92);
      expect(owned.localPath != original.path, isTrue);
      expect(await original.exists(), isTrue);
      await database.close();
      expect((await repo.getNote(87))!.createdAt.millisecondsSinceEpoch, 12);
    } finally {
      await database.close();
      await root.delete(recursive: true);
    }
  });

  test('orphan cleanup only removes generated unreferenced media', () async {
    final root = await Directory.systemTemp.createTemp(
      'noteable-media-cleanup-',
    );
    final store = OwnedMediaStore(documents: () async => root);
    try {
      final source = File(p.join(root.path, 'source.txt'));
      await source.writeAsString('fixture');
      final orphan = await store.importFile(source.path);
      final kept = await store.importFile(source.path);
      final user = File(p.join((await store.directory).path, 'user.txt'));
      await user.writeAsString('retain');
      await store.collectUnused({kept});
      expect(await File(orphan).exists(), isFalse);
      expect(await File(kept).exists(), isTrue);
      expect(await source.exists(), isTrue);
      expect(await user.exists(), isTrue);
    } finally {
      await root.delete(recursive: true);
    }
  });
}
