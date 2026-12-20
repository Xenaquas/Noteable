import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'privacy_fixture.dart';

/// Deterministic synthetic dataset for Phase 1+ tests.
///
/// Notes/attachments use the real Sqflite database from [PrivacyFixture];
/// tasks/subtasks/schedules/reminders use a real Drift database. Both live in
/// the fixture-owned temporary directory (asserted below) and are deleted on
/// [close]. No production database, preference file or platform channel is
/// touched. IDs and timestamps are caller-supplied so runs are reproducible.
class Phase1Fixture {
  Phase1Fixture({this.seedPrivacyRows = false});

  /// When true, reuses [PrivacyFixture] PUBLIC/PRIVATE seed rows.
  final bool seedPrivacyRows;

  final PrivacyFixture privacy = PrivacyFixture();
  AppDriftDatabase? _drift;
  TaskRepository? _tasks;
  ScheduleRepository? _schedules;
  ReminderRepository? _reminders;

  /// Temporary directory owned by this fixture (deleted by [close]).
  String get directory => privacy.directory.path;
  AppDriftDatabase get drift => _drift!;
  TaskRepository get tasks => _tasks!;
  ScheduleRepository get schedules => _schedules!;
  ReminderRepository get reminders => _reminders!;

  static const int baseEpochMs = 1730000000000;
  static DateTime epoch(int offsetMs) =>
      DateTime.fromMillisecondsSinceEpoch(baseEpochMs + offsetMs);

  Future<void> open() async {
    await privacy.open(seed: seedPrivacyRows);
    _drift = AppDriftDatabase();
    _tasks = TaskRepository(_drift!);
    _schedules = ScheduleRepository(_drift!);
    _reminders = ReminderRepository(_drift!);
    final rows = await _drift!.customSelect('PRAGMA database_list').get();
    for (final row in rows) {
      final path = row.read<String?>('file');
      if (path != null && path.isNotEmpty && !p.isWithin(directory, path)) {
        fail('Drift test database escaped the fixture temporary directory');
      }
    }
  }

  // ---------------- notes ----------------

  Future<int> addNote({
    int? id,
    String title = 'NOTE',
    String body = 'NOTE BODY',
    bool locked = false,
    bool pinned = false,
    String category = 'Personal',
    int createdAtOffsetMs = 0,
  }) async {
    final db = await AppDatabase.instance.db;
    final created = epoch(createdAtOffsetMs).millisecondsSinceEpoch;
    return db.insert('notes', {
      if (id != null) 'id': id,
      'title': title,
      'category': category,
      'content_json': jsonEncode([{'insert': '$body\n'}]),
      'content_plain': body,
      'is_locked': locked ? 1 : 0,
      'is_pinned': pinned ? 1 : 0,
      'created_at': created,
      'updated_at': created,
    });
  }

  Future<int> addAttachment({
    required int noteId,
    String name = 'FILE.txt',
    String contents = 'SYNTHETIC ATTACHMENT',
    String type = 'file',
    int sortIndex = 0,
  }) async {
    final file = File(p.join(directory, 'fixture-attachment-$sortIndex.txt'));
    await file.writeAsString(contents);
    final db = await AppDatabase.instance.db;
    return db.insert('attachments', {
      'note_id': noteId,
      'type': type,
      'path': file.path,
      'name': name,
      'sort_index': sortIndex,
      'created_at': epoch(0).millisecondsSinceEpoch,
    });
  }

  Future<int> noteRowCount() async {
    final db = await AppDatabase.instance.db;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM notes');
    return rows.first['c'] as int;
  }

  Future<List<Map<String, Object?>>> noteRows() async {
    final db = await AppDatabase.instance.db;
    return db.query('notes', orderBy: 'id');
  }

  // ---------------- tasks ----------------

  Future<int> addTask({
    int? id,
    String title = 'TASK',
    String? description,
    bool completed = false,
    int priority = kPriorityMedium,
    DateTime? dueAt,
    DateTime? reminderAt,
    int? noteId,
    List<String> subtasks = const [],
    Set<int> completedSubtasks = const {},
  }) async {
    final taskId = await tasks.upsertTask(
      id: id,
      title: title,
      description: description,
      isCompleted: completed,
      priority: priority,
      dueAtUtc: dueAt?.toUtc(),
      reminderAtUtc: reminderAt?.toUtc(),
      noteId: noteId,
    );
    if (subtasks.isNotEmpty) {
      await tasks.replaceSubtasks(taskId, subtasks);
      final rows = await tasks.subtasksFor(taskId);
      for (var i = 0; i < rows.length; i++) {
        if (completedSubtasks.contains(i)) {
          await tasks.toggleSubtask(rows[i].id, true);
        }
      }
    }
    if (reminderAt != null) {
      await reminders.insert(
        ownerType: 'task',
        ownerId: taskId,
        fireAtUtc: reminderAt.toUtc(),
      );
    }
    return taskId;
  }

  // ---------------- schedules ----------------

  Future<int> addSchedule({
    int? id,
    String title = 'EVENT',
    DateTime? startAt,
    Duration duration = const Duration(minutes: 30),
    bool isAllDay = false,
    int? noteId,
    String? location,
  }) async {
    final start = startAt ?? DateTime(2026, 10, 20, 9);
    return schedules.upsertSchedule(
      id: id,
      title: title,
      startAtUtc: start.toUtc(),
      endAtUtc: isAllDay ? null : start.add(duration).toUtc(),
      isAllDay: isAllDay,
      noteId: noteId,
      location: location,
    );
  }

  // ---------------- backup archives ----------------

  /// Note JSON in the shape `BackupService.exportAllNotes` writes
  /// (a JSON array of encoded notes), zipped as a JSON member.
  Map<String, Object?> noteJson({
    required int id,
    String title = 'RESTORED NOTE',
    String category = 'Personal',
    String contentPlain = 'RESTORED BODY',
    bool isLocked = false,
    bool isPinned = false,
  }) =>
      {
        'id': id,
        'title': title,
        'category': category,
        'contentJson': jsonEncode([{'insert': '$contentPlain\n'}]),
        'contentPlain': contentPlain,
        'isLocked': isLocked,
        'isPinned': isPinned,
        'createdAt': epoch(0).toIso8601String(),
        'updatedAt': epoch(0).toIso8601String(),
      };

  /// Writes a valid ZIP containing one JSON array entry.
  Future<File> writeNotesArchive({
    required List<Map<String, Object?>> notes,
    String fileName = 'legacy_notes_backup.zip',
    String entryName = 'notes.json',
  }) async {
    final file = File(p.join(directory, fileName));
    final bytes = utf8.encode(jsonEncode(notes));
    final archive = Archive()
      ..addFile(ArchiveFile(entryName, bytes.length, bytes));
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return file;
  }

  /// Writes a ZIP whose only JSON member is not a list (single-note object),
  /// matching the single-note export shape.
  Future<File> writeSingleObjectArchive({
    Map<String, Object?>? note,
    String fileName = 'single_note_backup.zip',
  }) async {
    final file = File(p.join(directory, fileName));
    final bytes = utf8.encode(jsonEncode(note ?? noteJson(id: 1)));
    final archive = Archive()
      ..addFile(ArchiveFile('single.json', bytes.length, bytes));
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return file;
  }

  /// Writes an archive that is not decodable as ZIP at all.
  Future<File> writeMalformedArchive({String fileName = 'malformed.zip'}) async {
    final file = File(p.join(directory, fileName));
    await file.writeAsBytes(utf8.encode('this is not a zip archive'));
    return file;
  }

  Future<void> close() async {
    await _drift?.close();
    _drift = null;
    await privacy.close();
  }
}
