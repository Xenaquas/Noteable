import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

/// Independent review harness (Phase 4). Not part of the implementation suite.
/// Read-only relative to production source: this file exists only in the
/// review worktree.
class ReviewFakeNotifications implements FlutterLocalNotificationsPlugin {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  final pending = <int, PendingNotificationRequest>{};
  final active = <int, ActiveNotification>{};
  int schedules = 0;
  int cancels = 0;

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async =>
      active.values.toList();

  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => pending.values.toList();

  @override
  Future<void> cancel(int id, {String? tag}) async {
    cancels++;
    pending.remove(id);
    active.remove(id);
  }

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    schedules++;
    pending[id] = PendingNotificationRequest(id, title, body, payload);
  }

  @override
  Future<bool?> initialize(
    InitializationSettings settings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async => true;

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async => null;

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppDriftDatabase db;
  late TaskRepository tasks;
  late ReminderRepository reminders;

  Future<void> open() async {
    dir = await Directory.systemTemp.createTemp('review-phase4-');
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
  }

  Future<void> close() async {
    await db.close();
    await dir.delete(recursive: true);
  }

  setUp(open);
  tearDown(close);

  NotificationSyncService service(
    ReviewFakeNotifications plugin, {
    bool allowed = true,
  }) => NotificationSyncService(
    reminders,
    tasks,
    plugin: plugin,
    notificationsEnabled: () async => allowed,
    exactAlarmsEnabled: () async => true,
  );

  // ------------------------------------------------------------------ F06
  test('F06 exact review scenario: identity, completion, order survive save '
      'and process restart', () async {
    final id = await tasks.upsertTask(title: 'parent');
    await tasks.saveTask(
      TasksCompanion(id: Value(id)),
      subtasks: [
        const SubtaskEdit(title: 'A'),
        const SubtaskEdit(title: 'B'),
        const SubtaskEdit(title: 'C'),
      ],
    );
    var rows = await tasks.subtasksFor(id);
    expect(rows.map((r) => r.title), ['A', 'B', 'C']);
    final b = rows[1], c = rows[2];
    await tasks.toggleSubtask(b.id, true);
    await tasks.toggleSubtask(c.id, true);

    // Complete middle; rename parent; remove first; reorder remainder (C, B).
    await tasks.saveTask(
      TasksCompanion(id: Value(id), title: const Value('parent renamed')),
      subtasks: [
        SubtaskEdit(id: c.id, title: 'C', completed: true),
        SubtaskEdit(id: b.id, title: 'B', completed: true),
      ],
    );
    rows = await tasks.subtasksFor(id);
    expect(rows.map((r) => r.id), [c.id, b.id]);
    expect(rows.map((r) => r.isCompleted), [true, true]);
    expect(rows.map((r) => r.sortIndex), [0, 1]);
    expect(rows[1].createdAt, b.createdAt);

    // Simulate process restart: close and reopen the same database file.
    await db.close();
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
    final reopened = await tasks.subtasksFor(id);
    expect(reopened.map((r) => r.id), [c.id, b.id]);
    expect(reopened.map((r) => r.isCompleted), [true, true]);
    expect(reopened.map((r) => r.sortIndex), [0, 1]);
    expect((await tasks.getTask(id))!.title, 'parent renamed');
  });

  test('F06 removing every subtask is durable', () async {
    final id = await tasks.upsertTask(title: 'p');
    await tasks.saveTask(
      TasksCompanion(id: Value(id)),
      subtasks: [const SubtaskEdit(title: 'only')],
    );
    expect(await tasks.subtasksFor(id), hasLength(1));
    await tasks.saveTask(
      TasksCompanion(id: Value(id)),
      subtasks: const [],
    );
    expect(await tasks.subtasksFor(id), isEmpty);
  });

  // ------------------------------------------------------------------ F07
  test('F07 rapid reminder reschedule converges to one active row', () async {
    final at1 = DateTime.now().toUtc().add(const Duration(days: 1));
    final at2 = DateTime.now().toUtc().add(const Duration(days: 2));
    final id = await tasks.upsertTask(title: 'reschedule');
    await Future.wait([
      tasks.saveTask(
        TasksCompanion(id: Value(id), reminderAt: Value(at1)),
      ),
      tasks.saveTask(
        TasksCompanion(id: Value(id), reminderAt: Value(at2)),
      ),
    ]);
    final rows = await reminders.forOwner(ownerType: 'task', ownerId: id);
    expect(rows.where((r) => r.status == kReminderScheduled), hasLength(1));
    final current = (await tasks.getTask(id))!.reminderAt!;
    expect(
      rows.singleWhere((r) => r.status == kReminderScheduled).fireAt
          .isAtSameMomentAs(current),
      isTrue,
    );

    final plugin = ReviewFakeNotifications();
    final sync = service(plugin);
    await sync.reconcile();
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    expect(plugin.schedules, 1);
    sync.dispose();
  });

  test('F07 completion cancels the native registration transactionally',
      () async {
    final plugin = ReviewFakeNotifications();
    final sync = service(plugin);
    final at = DateTime.now().toUtc().add(const Duration(minutes: 5));
    final id = await tasks.upsertTask(title: 'cancel me');
    await tasks.saveTask(
      TasksCompanion(id: Value(id), reminderAt: Value(at)),
    );
    await sync.reconcile();
    expect(plugin.pending, hasLength(1));
    await tasks.toggleComplete(id, true);
    expect(
      (await reminders.forOwner(ownerType: 'task', ownerId: id))
          .every((r) => r.status == kReminderCanceled),
      isTrue,
    );
    await sync.reconcile();
    expect(plugin.pending, isEmpty);
    sync.dispose();
  });

  test('REMEDIATION P4-01: a stale editor save preserves completion and '
      'resurrects the reminder (last-write-wins)', () async {
    final plugin = ReviewFakeNotifications();
    final sync = service(plugin);
    final at = DateTime.now().toUtc().add(const Duration(hours: 2));
    final id = await tasks.upsertTask(title: 'stale');
    await tasks.saveTask(
      TasksCompanion(id: Value(id), reminderAt: Value(at)),
    );
    await sync.reconcile();

    // Another surface completes the task while the editor still holds
    // isCompleted=false/draft subtasks (e.g. in-app banner "Mark Done",
    // second editor route, or multi-window).
    await tasks.toggleComplete(id, true);
    await sync.reconcile();
    expect(plugin.pending, isEmpty);

    // Stale editor Save (TasksViewModel.saveTask is the editor's exact path).
    final vm = TasksViewModel(tasks, reminders, sync);
    await vm.saveTask(
      id: id,
      title: 'stale',
      reminderAt: at.toLocal(),
      isCompleted: false,
    );

    final stored = await tasks.getTask(id);
    final scheduled = (await reminders.forOwner(
      ownerType: 'task',
      ownerId: id,
    )).where((r) => r.status == kReminderScheduled);
    // Remediation P4-01: stale completion flag does not win; newer completion
    // is preserved and reminder cancellation remains intact.
    expect(stored!.isCompleted, isTrue,
        reason: 'remediation: stale editor save preserves completion');
    expect(scheduled, isEmpty,
        reason: 'remediation: completion cancellation is preserved, reminder not resurrected');
    vm.dispose();
    sync.dispose();
  });

  // ------------------------------------------------------------------ F10
  test('F10 current schema facts: no idx_ indexes are created and foreign '
      'keys are not enforced', () async {
    final indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type='index' "
            "AND name LIKE 'idx_%'")
        .get();
    expect(indexes, isEmpty,
        reason: 'seven declared Table.indexes getters are never generated');
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.data.values.first, 0,
        reason: 'FK enforcement is off; ON DELETE CASCADE is inert');
    final userVersion = await db.customSelect('PRAGMA user_version').getSingle();
    expect(userVersion.data.values.first, 3);
  });
}
