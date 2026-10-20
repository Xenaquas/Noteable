import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../../../test/phase4_notification_test.dart' show FakeNotifications;

/// Independent review tests for F07/F08 (notification lifecycle).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppDriftDatabase db;
  late TaskRepository tasks;
  late ReminderRepository reminders;
  late FakeNotifications plugin;
  late NotificationSyncService sync;
  var allowed = true;
  var exact = true;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('review-f07-');
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
    plugin = FakeNotifications();
    allowed = true;
    exact = true;
    sync = NotificationSyncService(
      reminders,
      tasks,
      plugin: plugin,
      notificationsEnabled: () async => allowed,
      exactAlarmsEnabled: () async => exact,
    );
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });

  test('long-horizon reminder (30 days) is registered once with generic text',
      () async {
    final id = await tasks.upsertTask(title: 'PRIVATE TASK TITLE');
    final at = DateTime.now().toUtc().add(const Duration(days: 30));
    await tasks.saveTask(
      TasksCompanion(id: Value(id), reminderAt: Value(at)),
    );
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    final pending = plugin.pending.values.single;
    expect(pending.title, 'Reminder');
    expect(pending.body, 'A reminder is due. Open the app to view it.');
    expect(pending.body, isNot(contains('PRIVATE')));
    expect(pending.payload, startsWith('v2:'));
    expect(pending.payload, isNot(contains('PRIVATE')));
  });

  test('permission denial withholds native scheduling, regrant restores it',
      () async {
    final id = await tasks.upsertTask(title: 'gated');
    await tasks.saveTask(
      TasksCompanion(
        id: Value(id),
        reminderAt: Value(DateTime.now().toUtc().add(const Duration(days: 1))),
      ),
    );
    allowed = false;
    await sync.reconcile();
    expect(plugin.pending, isEmpty);
    expect(sync.issue.value, contains('disabled'));
    // Intent is durable, not lost.
    expect(
      (await reminders.forOwner(ownerType: 'task', ownerId: id)).single.status,
      kReminderScheduled,
    );
    allowed = true;
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    expect(sync.issue.value, isNull);
  });

  test('deletion removes persisted intent and the pending registration',
      () async {
    final id = await tasks.upsertTask(title: 'delete me');
    await tasks.saveTask(
      TasksCompanion(
        id: Value(id),
        reminderAt: Value(DateTime.now().toUtc().add(const Duration(days: 1))),
      ),
    );
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    await tasks.deleteTask(id);
    await sync.reconcile();
    expect(plugin.pending, isEmpty);
    expect(await tasks.getTask(id), isNull);
    expect(await reminders.forOwner(ownerType: 'task', ownerId: id), isEmpty);
  });

  test('platform cancellation failure keeps DB cancellation and retries '
      'cleanly', () async {
    final id = await tasks.upsertTask(title: 'cancel failure');
    await tasks.saveTask(
      TasksCompanion(
        id: Value(id),
        reminderAt: Value(DateTime.now().toUtc().add(const Duration(days: 1))),
      ),
    );
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    await tasks.toggleComplete(id, true);
    plugin.failCancel = true;
    await expectLater(sync.reconcile(), throwsA(anything));
    expect(
      (await reminders.forOwner(ownerType: 'task', ownerId: id))
          .every((r) => r.status == kReminderCanceled),
      isTrue,
    );
    plugin.failCancel = false;
    await sync.reconcile();
    expect(plugin.pending, isEmpty);
  });

  test('bulk completion cancels every owned registration in one pass',
      () async {
    final at = DateTime.now().toUtc().add(const Duration(minutes: 10));
    final a = await tasks.upsertTask(title: 'a');
    final b = await tasks.upsertTask(title: 'b');
    await tasks.saveTask(TasksCompanion(id: Value(a), reminderAt: Value(at)));
    await tasks.saveTask(TasksCompanion(id: Value(b), reminderAt: Value(at)));
    await sync.reconcile();
    expect(plugin.pending, hasLength(2));
    await tasks.completeTasks([a, b]);
    await sync.reconcile();
    expect(plugin.pending, isEmpty);
  });
}
