import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

class _QuietSync extends NotificationSyncService {
  _QuietSync(super.reminders, super.tasks);
  @override
  Future<void> reschedulePending(DateTime untilUtc) async {}
}

/// Residual concurrency gaps in the P4-01 correction. These tests assert the
/// behaviour the audit contract requires; on corrective HEAD they are expected
/// to FAIL and are retained as red evidence (not part of the passing suite).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDriftDatabase db;
  late TaskRepository tasks;
  late ReminderRepository reminders;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('extreme-red-');
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  TasksViewModel vm() => TasksViewModel(tasks, reminders, _QuietSync(reminders, tasks));

  test('RED: stale editor save must not revert a subtask completed elsewhere', () async {
    final model = vm();
    final id = await tasks.upsertTask(title: 'parent');
    await tasks.saveTask(
      TasksCompanion(id: Value(id)),
      subtasks: const [SubtaskEdit(title: 'A'), SubtaskEdit(title: 'B')],
    );
    final hydrated = await tasks.subtasksFor(id);
    await tasks.toggleSubtask(hydrated[0].id, true);
    await model.saveTask(
      id: id,
      title: 'parent edited',
      subtasks: [
        SubtaskEdit(id: hydrated[0].id, title: 'A', completed: false),
        SubtaskEdit(id: hydrated[1].id, title: 'B', completed: false),
      ],
      expectedCompleted: false,
      expectedUpdatedAt: (await tasks.getTask(id))!.updatedAt,
    );
    final after = await tasks.subtasksFor(id);
    expect(after[0].isCompleted, isTrue,
        reason: 'newer subtask completion must survive a stale parent save');
    model.dispose();
  });

  test('RED: stale editor save must not overwrite a newer title', () async {
    final model = vm();
    final id = await tasks.upsertTask(title: 'original');
    final oldVersion = (await tasks.getTask(id))!.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await tasks.saveTask(
      TasksCompanion(id: Value(id), title: const Value('newer title')),
    );
    await model.saveTask(
      id: id,
      title: 'stale title',
      expectedCompleted: false,
      expectedUpdatedAt: oldVersion,
    );
    expect((await tasks.getTask(id))!.title, 'newer title',
        reason: 'expectedUpdatedAt exists; stale write should be rejected or merged');
    model.dispose();
  });

  test('RED: stale editor save must not overwrite a newer due date', () async {
    final model = vm();
    final id = await tasks.upsertTask(title: 'due');
    final oldDue = DateTime.utc(2030, 1, 1);
    await tasks.saveTask(TasksCompanion(id: Value(id), dueAt: Value(oldDue)));
    final oldVersion = (await tasks.getTask(id))!.updatedAt;
    final newDue = DateTime.utc(2031, 6, 1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await tasks.saveTask(TasksCompanion(id: Value(id), dueAt: Value(newDue)));
    await model.saveTask(
      id: id,
      title: 'due',
      dueAt: oldDue.toLocal(),
      expectedCompleted: false,
      expectedUpdatedAt: oldVersion,
    );
    expect((await tasks.getTask(id))!.dueAt!.toUtc().isAtSameMomentAs(newDue), isTrue,
        reason: 'newer due date must survive a stale editor save');
    model.dispose();
  });
}
