import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._();
  AppDatabase._() : _directoryOverride = null;
  AppDatabase.inDirectory(String directory) : _directoryOverride = directory;
  final String? _directoryOverride;
  Future<Directory> get directory async => _directoryOverride == null
      ? getApplicationDocumentsDirectory()
      : Directory(_directoryOverride);

  Database? _db;

  Future<Database> get db async {
    if (_db?.isOpen ?? false) {
      return _db!;
    }
    final dir = await directory;
    await dir.create(recursive: true);
    final path = AppConstants.resolveDatabasePath(
      dir.path,
      primary: AppConstants.databaseName,
      legacy: AppConstants.legacyDatabaseName,
    );
    _db = await openDatabase(
      path,
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, from, to) async {
        if (from < 2) {
          await db.execute(
            'ALTER TABLE notes ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
          );
        }
      },
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE notes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL DEFAULT '',
            category TEXT NOT NULL DEFAULT 'Personal',
            content_json TEXT NOT NULL DEFAULT '[]',
            content_plain TEXT NOT NULL DEFAULT '',
            is_locked INTEGER NOT NULL DEFAULT 0,
            is_pinned INTEGER NOT NULL DEFAULT 0,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          );
        ''');

        await db.execute('''
          CREATE TABLE attachments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            note_id INTEGER NOT NULL,
            type TEXT NOT NULL,
            path TEXT NOT NULL,
            name TEXT,
            mime TEXT,
            sort_index INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            FOREIGN KEY(note_id) REFERENCES notes(id) ON DELETE CASCADE
          );
        ''');

        await db.execute(
          'CREATE INDEX idx_notes_updated ON notes(updated_at);',
        );
        await db.execute(
          'CREATE INDEX idx_att_note ON attachments(note_id, sort_index);',
        );
      },
    );
    return _db!;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
