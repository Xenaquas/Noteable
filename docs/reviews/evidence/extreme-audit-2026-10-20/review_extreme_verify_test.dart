import 'dart:async';
import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phase4_notification_test.dart' show FakeNotifications;

class GatedFake extends FakeNotifications {
  Completer<void>? gate;
  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    if (gate != null) await gate!.future;
    return super.pendingNotificationRequests();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDriftDatabase db;
  late TaskRepository tasks;
  late ReminderRepository reminders;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('extreme-audit-');
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  NotificationSyncService service(FakeNotifications plugin) =>
      NotificationSyncService(
        reminders,
        tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );

  test('P4-01 verification: stale completion does not survive and reminder is not resurrected', () async {
    final plugin = FakeNotifications();
    final sync = service(plugin);
    final at = DateTime.now().toUtc().add(const Duration(hours: 2));
    final id = await tasks.upsertTask(title: 'stale');
    await tasks.saveTask(TasksCompanion(id: Value(id), reminderAt: Value(at)));
    await sync.reconcile();
    await tasks.toggleComplete(id, true);
    await sync.reconcile();
    expect(plugin.pending, isEmpty);

    final vm = TasksViewModel(tasks, reminders, sync);
    await vm.saveTask(
      id: id,
      title: 'stale edited',
      reminderAt: at.toLocal(),
      isCompleted: false,
      expectedCompleted: false,
      expectedUpdatedAt: (await tasks.getTask(id))!.updatedAt,
    );
    final stored = await tasks.getTask(id);
    expect(stored!.isCompleted, isTrue,
        reason: 'P4-01 regression: completion must survive a stale save');
    expect(
      (await reminders.forOwner(ownerType: 'task', ownerId: id))
          .where((r) => r.status == kReminderScheduled),
      isEmpty,
      reason: 'P4-01 regression: reminder must not be resurrected',
    );
    expect(stored.title, 'stale edited', reason: 'non-conflicting edit is applied');
    vm.dispose();
    sync.dispose();
  });

  test('P4-02 verification: repository reads complete while native pending query is blocked', () async {
    final plugin = GatedFake()..gate = Completer<void>();
    final sync = service(plugin);
    final id = await tasks.upsertTask(title: 'lease');
    unawaited(sync.reconcile());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final watch = Stopwatch()..start();
    final task = await tasks
        .getTask(id)
        .timeout(const Duration(milliseconds: 800));
    watch.stop();
    expect(task, isNotNull);
    expect(watch.elapsedMilliseconds < 500, isTrue,
        reason: 'DB read must not wait for blocked platform I/O');
    plugin.gate!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    sync.dispose();
  });

  test('P4-08 verification: fired reminder history is preserved on later sync', () async {
    final plugin = FakeNotifications();
    final sync = service(plugin);
    final id = await tasks.upsertTask(title: 'fired history');
    final past = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
    // Seed a real past intent row, then let reconciliation consume it as fired.
    await reminders.insert(ownerType: 'task', ownerId: id, fireAtUtc: past);
    await sync.reconcile();
    final before = await reminders.forOwner(ownerType: 'task', ownerId: id);
    expect(before.single.status, kReminderFired);
    // Later save must not rewrite fired history to canceled.
    final vm = TasksViewModel(tasks, reminders, sync);
    await vm.saveTask(id: id, title: 'renamed', isCompleted: false);
    final after = await reminders.forOwner(ownerType: 'task', ownerId: id);
    expect(after.single.status, kReminderFired,
        reason: 'P4-08 regression: fired history was overwritten');
    expect(after.map((r) => r.id), before.map((r) => r.id));
    vm.dispose();
    sync.dispose();
  });

  test('P4-09 verification: bounded reconcile schedules only inside horizon', () async {
    final plugin = FakeNotifications();
    final sync = service(plugin);
    final near = await tasks.upsertTask(title: 'near');
    final far = await tasks.upsertTask(title: 'far');
    await tasks.saveTask(TasksCompanion(
        id: Value(near),
        reminderAt: Value(DateTime.now().toUtc().add(const Duration(hours: 1)))));
    await tasks.saveTask(TasksCompanion(
        id: Value(far),
        reminderAt: Value(DateTime.now().toUtc().add(const Duration(days: 10)))));
    await sync.reconcile(untilUtc: DateTime.now().toUtc().add(const Duration(days: 1)));
    expect(plugin.pending, hasLength(1), reason: 'in-horizon reminder scheduled');
    expect(
      (await reminders.forOwner(ownerType: 'task', ownerId: far)).single.status,
      kReminderScheduled,
      reason: 'out-of-horizon intent must remain durable',
    );
    await sync.reconcile();
    expect(plugin.pending, hasLength(2), reason: 'unbounded reconcile schedules both');
    sync.dispose();
  });

  test('database facts at corrective HEAD: no idx_ indexes, FK enforcement off', () async {
    final indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type='index' AND name LIKE 'idx_%'")
        .get();
    expect(indexes, isEmpty);
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.data.values.first, 0);
  });
}
