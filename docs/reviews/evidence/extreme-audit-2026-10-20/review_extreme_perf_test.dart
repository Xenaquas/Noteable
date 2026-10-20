import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'phase4_notification_test.dart' show FakeNotifications;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bounded host workload: task list and reminder reconcile', () async {
    final dir = await Directory.systemTemp.createTemp('perf-audit-');
    final db = AppDriftDatabase.inDirectory(dir.path);
    final tasks = TaskRepository(db);
    final reminders = ReminderRepository(db);
    const taskCount = 500;
    const reminderCount = 200;
    final sw = Stopwatch()..start();
    await db.batch((b) {
      for (var i = 0; i < taskCount; i++) {
        b.insert(
          db.tasks,
          TasksCompanion(
            title: Value('task ' + i.toString()),
            dueAt: Value(DateTime.now().toUtc().add(Duration(days: i % 30))),
            isCompleted: Value(i % 3 == 0),
          ),
        );
      }
    });
    final insertMs = sw.elapsedMilliseconds;
    sw.reset();
    final list = await tasks.allTasks();
    final listMs = sw.elapsedMilliseconds;
    sw.reset();
    var subtaskRows = 0;
    for (final t in list.take(100)) {
      subtaskRows += (await tasks.subtasksFor(t.id)).length;
    }
    final hydrateMs = sw.elapsedMilliseconds;
    sw.reset();
    final now = DateTime.now().toUtc();
    await db.batch((b) {
      for (var i = 1; i <= reminderCount; i++) {
        b.insert(
          db.reminders,
          RemindersCompanion(
            ownerType: const Value('task'),
            ownerId: Value(i),
            fireAt: Value(now.add(Duration(days: 1, minutes: i))),
          ),
        );
      }
    });
    final reminderInsertMs = sw.elapsedMilliseconds;
    sw.reset();
    final plugin = FakeNotifications();
    final sync = NotificationSyncService(
      reminders,
      tasks,
      plugin: plugin,
      notificationsEnabled: () async => true,
      exactAlarmsEnabled: () async => true,
    );
    await sync.reconcile();
    final firstReconcileMs = sw.elapsedMilliseconds;
    sw.reset();
    await sync.reconcile();
    final secondReconcileMs = sw.elapsedMilliseconds;
    // Tasks with id % 3 == 1 were completed, so only 133 of 200 owners are eligible.
    expect(plugin.pending.length, 133);
    expect(plugin.schedules, 133);
    // ignore: avoid_print
    print('PERF tasks=' + taskCount.toString() + ' reminders=' + reminderCount.toString() +
        ' insert=' + insertMs.toString() + 'ms list=' + listMs.toString() + 'ms' +
        ' subtaskHydration100=' + hydrateMs.toString() + 'ms' +
        ' reminderInsert=' + reminderInsertMs.toString() + 'ms' +
        ' firstReconcile=' + firstReconcileMs.toString() + 'ms' +
        ' secondReconcile=' + secondReconcileMs.toString() + 'ms' +
        ' subtaskRows=' + subtaskRows.toString());
    sync.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });
}
