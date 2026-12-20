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
import 'package:shared_preferences/shared_preferences.dart';

import 'phase4_notification_test.dart' show FakeNotifications;

class ControllableGatedNotifications extends FakeNotifications {
  Completer<void>? pendingGate;
  Completer<void>? scheduleGate;
  Completer<void>? scheduleEntered;

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    if (pendingGate != null) await pendingGate!.future;
    return super.pendingNotificationRequests();
  }

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    dynamic scheduledDate,
    NotificationDetails notificationDetails, {
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (scheduleEntered case final entered? when !entered.isCompleted) {
      entered.complete();
    }
    if (scheduleGate != null) await scheduleGate!.future;
    return super.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      notificationDetails,
      androidScheduleMode: androidScheduleMode,
      payload: payload,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppDriftDatabase db;
  late TaskRepository tasks;
  late ReminderRepository reminders;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('remediation-test-');
    db = AppDriftDatabase.inDirectory(dir.path);
    tasks = TaskRepository(db);
    reminders = ReminderRepository(db);
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  // ---------------------------------------------------------------------------
  // SECTION 3: P4-01 STALE EDITOR OVERWRITE TESTS
  // ---------------------------------------------------------------------------
  group('P4-01 Stale Editor Overwrite Concurrency Protection', () {
    test(
      'Editor A loads pending task; Editor B completes it; A edits title and saves. '
      'B completion remains intact and old reminder is not resurrected',
      () async {
        final plugin = ControllableGatedNotifications();
        final sync = NotificationSyncService(
          reminders,
          tasks,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        final at = DateTime.now().toUtc().add(const Duration(hours: 4));
        final id = await tasks.upsertTask(
          title: 'Initial Title',
          reminderAtUtc: at,
        );
        await tasks.saveTask(
          TasksCompanion(id: Value(id), reminderAt: Value(at)),
        );
        await sync.reconcile();
        expect(plugin.pending, hasLength(1));

        // Editor A loads task snapshot (pending)
        final editorASnapshot = (await tasks.getTask(id))!;
        expect(editorASnapshot.isCompleted, isFalse);

        // Editor B completes the task concurrently
        await tasks.toggleComplete(id, true);
        await sync.reconcile();
        expect(plugin.pending, isEmpty);

        // Editor A now saves a new title with its stale snapshot (isCompleted: false)
        final vmA = TasksViewModel(tasks, reminders, sync);
        await vmA.saveTask(
          id: id,
          title: 'Updated Title by A',
          reminderAt: at.toLocal(),
          isCompleted: editorASnapshot.isCompleted,
          expectedUpdatedAt: editorASnapshot.updatedAt,
          expectedCompleted: editorASnapshot.isCompleted,
        );

        // B's completion must remain intact
        final stored = (await tasks.getTask(id))!;
        expect(stored.title, 'Updated Title by A');
        expect(
          stored.isCompleted,
          isTrue,
          reason: 'Completion was preserved against stale editor save',
        );

        // Conflict warning surfaced to user
        expect(vmA.synchronizationWarning, contains('completed elsewhere'));

        // Old reminder must NOT be resurrected
        final activeReminders = (await reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).where((r) => r.status == kReminderScheduled);
        expect(
          activeReminders,
          isEmpty,
          reason: 'Reminder was not resurrected for completed task',
        );

        await sync.reconcile();
        expect(
          plugin.pending,
          isEmpty,
          reason: 'Native scheduler remains empty',
        );

        vmA.dispose();
        sync.dispose();
      },
    );

    test(
      'Subtasks, due dates and unrelated fields are preserved when completion is protected',
      () async {
        final at = DateTime.now().toUtc().add(const Duration(days: 2));
        final due = DateTime.now().toUtc().add(const Duration(days: 3));
        final id = await tasks.saveTask(
          TasksCompanion(
            title: const Value('Parent'),
            dueAt: Value(due),
            reminderAt: Value(at),
            priority: const Value(kPriorityHigh),
          ),
          subtasks: [
            const SubtaskEdit(title: 'Subtask 1', completed: true),
            const SubtaskEdit(title: 'Subtask 2', completed: false),
          ],
        );

        final loaded = (await tasks.getTask(id))!;
        // Concurrently mark complete
        await tasks.toggleComplete(id, true);

        // Save with modified subtask and title from stale editor
        await tasks.saveTask(
          TasksCompanion(
            id: Value(id),
            title: const Value('Parent Renamed'),
            dueAt: Value(due),
            reminderAt: Value(at),
            priority: const Value(kPriorityHigh),
            isCompleted: const Value(false), // stale
          ),
          subtasks: [
            SubtaskEdit(
              id: (await tasks.subtasksFor(id))[0].id,
              title: 'Subtask 1 Renamed',
              completed: true,
            ),
            const SubtaskEdit(title: 'Subtask 3 New', completed: false),
          ],
          expectedCompleted: loaded.isCompleted,
        );

        final stored = (await tasks.getTask(id))!;
        expect(stored.title, 'Parent Renamed');
        expect(stored.isCompleted, isTrue);
        expect(stored.priority, kPriorityHigh);

        final subs = await tasks.subtasksFor(id);
        expect(subs, hasLength(2));
        expect(subs[0].title, 'Subtask 1 Renamed');
        expect(subs[0].isCompleted, isTrue);
        expect(subs[1].title, 'Subtask 3 New');
      },
    );

    test('Rapid competing saves have deterministic outcomes', () async {
      final id = await tasks.upsertTask(title: 'Race');
      await Future.wait([
        tasks.saveTask(
          TasksCompanion(id: Value(id), title: const Value('Save 1')),
        ),
        tasks.saveTask(
          TasksCompanion(id: Value(id), title: const Value('Save 2')),
        ),
        tasks.saveTask(
          TasksCompanion(id: Value(id), title: const Value('Save 3')),
        ),
      ]);

      final stored = await tasks.getTask(id);
      expect(stored, isNotNull);
      expect(['Save 1', 'Save 2', 'Save 3'].contains(stored!.title), isTrue);
    });

    test(
      'Force-stop and relaunch preserves the final committed state',
      () async {
        final at = DateTime.now().toUtc().add(const Duration(hours: 1));
        final id = await tasks.saveTask(
          TasksCompanion(title: const Value('Durable'), reminderAt: Value(at)),
        );
        await tasks.toggleComplete(id, true);

        // Stale save attempted
        await tasks.saveTask(
          TasksCompanion(
            id: Value(id),
            title: const Value('Durable Updated'),
            isCompleted: const Value(false),
          ),
          expectedCompleted: false,
        );

        // Simulate process exit / reopen
        await db.close();
        db = AppDriftDatabase.inDirectory(dir.path);
        tasks = TaskRepository(db);
        reminders = ReminderRepository(db);

        final reopened = (await tasks.getTask(id))!;
        expect(reopened.title, 'Durable Updated');
        expect(reopened.isCompleted, isTrue);

        final activeReminders = (await reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).where((r) => r.status == kReminderScheduled);
        expect(activeReminders, isEmpty);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // SECTION 4: P4-02 DATABASE LEASE BLOCKING TESTS
  // ---------------------------------------------------------------------------
  group('P4-02 Database Lease Non-Blocking Reconciliation', () {
    test(
      'reminder changed during native scheduling cancels stale registration',
      () async {
        final plugin = ControllableGatedNotifications();
        plugin.scheduleGate = Completer<void>();
        plugin.scheduleEntered = Completer<void>();
        final sync = NotificationSyncService(
          reminders,
          tasks,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        final at = DateTime.now().toUtc().add(const Duration(hours: 2));
        final taskId = await tasks.saveTask(
          TasksCompanion(
            title: const Value('Moved reminder'),
            reminderAt: Value(at),
          ),
        );
        final pendingSync = sync.reconcile();
        await plugin.scheduleEntered!.future.timeout(
          const Duration(seconds: 5),
        );
        final row = (await reminders.forOwner(
          ownerType: 'task',
          ownerId: taskId,
        )).single;
        final moved = at.add(const Duration(hours: 1));
        await (db.update(db.reminders)..where((r) => r.id.equals(row.id)))
            .write(RemindersCompanion(fireAt: Value(moved)));
        plugin.scheduleGate!.complete();
        await pendingSync;
        expect(plugin.pending, isEmpty);
        plugin.scheduleGate = null;
        await sync.reconcile();
        expect(plugin.pending, hasLength(1));
        final persisted = (await reminders.forOwner(
          ownerType: 'task',
          ownerId: taskId,
        )).single;
        expect(
          plugin.pending.values.single.payload,
          contains(persisted.fireAt.millisecondsSinceEpoch.toString()),
        );
        sync.dispose();
      },
    );
    test(
      'While native scheduling is blocked on platform channel, TaskRepository.getTask completes immediately',
      () async {
        final plugin = ControllableGatedNotifications();
        plugin.pendingGate = Completer<void>();
        final sync = NotificationSyncService(
          reminders,
          tasks,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        final id = await tasks.upsertTask(title: 'Lease Test');

        // Start reconciliation, which blocks on native pending requests
        unawaited(sync.reconcile());
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Database read must NOT time out and completes within 100ms
        final task = await tasks
            .getTask(id)
            .timeout(const Duration(milliseconds: 200));
        expect(task, isNotNull);
        expect(task!.title, 'Lease Test');

        // Unblock plugin
        plugin.pendingGate!.complete();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        sync.dispose();
      },
    );

    test(
      'Concurrent completion during native scheduling does not leave stale notification',
      () async {
        final plugin = ControllableGatedNotifications();
        plugin.scheduleGate = Completer<void>();
        final sync = NotificationSyncService(
          reminders,
          tasks,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        final at = DateTime.now().toUtc().add(const Duration(hours: 2));
        final id = await tasks.saveTask(
          TasksCompanion(
            title: const Value('Concurrent Task'),
            reminderAt: Value(at),
          ),
        );

        // Start reconciliation, which gates during zonedSchedule
        final reconcileFuture = sync.reconcile();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // While scheduling is blocked, complete the task
        await tasks.toggleComplete(id, true);

        // Release the schedule gate
        plugin.scheduleGate!.complete();
        await reconcileFuture;

        // Post-verification phase must cancel the native alert
        expect(
          plugin.pending,
          isEmpty,
          reason:
              'Scheduled notification canceled after detecting concurrent completion',
        );

        sync.dispose();
      },
    );

    test('Repeated reconciliation remains idempotent', () async {
      final plugin = FakeNotifications();
      final sync = NotificationSyncService(
        reminders,
        tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );
      final at = DateTime.now().toUtc().add(const Duration(days: 1));
      await tasks.saveTask(
        TasksCompanion(title: const Value('Idempotent'), reminderAt: Value(at)),
      );

      await sync.reconcile();
      expect(plugin.pending, hasLength(1));
      expect(plugin.schedules, 1);

      await sync.reconcile();
      expect(plugin.pending, hasLength(1));
      expect(
        plugin.schedules,
        1,
        reason: 'No duplicate schedule call on second reconcile',
      );

      sync.dispose();
    });

    test(
      'Platform exceptions during reconciliation do not retain the lease',
      () async {
        final plugin = FakeNotifications();
        final sync = NotificationSyncService(
          reminders,
          tasks,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        final at = DateTime.now().toUtc().add(const Duration(minutes: 30));
        final id = await tasks.saveTask(
          TasksCompanion(title: const Value('Fail'), reminderAt: Value(at)),
        );
        // Reconcile once so the notification is scheduled natively
        await sync.reconcile();
        expect(plugin.pending, hasLength(1));

        // Now complete the task and inject cancellation failure
        await tasks.toggleComplete(id, true);
        plugin.failCancel = true;

        // Reconcile throws platform exception on cancellation
        await expectLater(sync.reconcile(), throwsA(anything));

        // Lease must be free: normal read and write immediately succeed
        final task = await tasks
            .getTask(id)
            .timeout(const Duration(milliseconds: 200));
        expect(task, isNotNull);
        final newId = await tasks.upsertTask(title: 'After Fail');
        expect(newId, isPositive);

        sync.dispose();
      },
    );
  });

  // ---------------------------------------------------------------------------
  // SECTION 5: P4-08 & P4-09 STATUS AND API CONTRACT TESTS
  // ---------------------------------------------------------------------------
  group('P4-08 & P4-09 Status and API Semantics', () {
    test(
      'P4-08: fired reminder rows are not overwritten to canceled on subsequent task edits',
      () async {
        final at = DateTime.now().toUtc().subtract(const Duration(hours: 1));
        final id = await tasks.upsertTask(title: 'Fired Task');
        final reminderId = await reminders.insert(
          ownerType: 'task',
          ownerId: id,
          fireAtUtc: at,
        );
        await reminders.markStatus(reminderId, kReminderFired);

        // Later edit on task
        await tasks.saveTask(
          TasksCompanion(
            id: Value(id),
            title: const Value('Fired Task Renamed'),
          ),
        );

        final rows = await reminders.forOwner(ownerType: 'task', ownerId: id);
        expect(
          rows.single.status,
          kReminderFired,
          reason: 'Fired reminder history preserved',
        );
      },
    );

    test('P4-09: reschedulePending(until) honors horizon boundary', () async {
      final plugin = FakeNotifications();
      final sync = NotificationSyncService(
        reminders,
        tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );
      final near = DateTime.now().toUtc().add(const Duration(days: 2));
      final far = DateTime.now().toUtc().add(const Duration(days: 10));
      await tasks.saveTask(
        TasksCompanion(title: const Value('Near'), reminderAt: Value(near)),
      );
      await tasks.saveTask(
        TasksCompanion(title: const Value('Far'), reminderAt: Value(far)),
      );

      // Reconcile with horizon of 5 days
      final horizon = DateTime.now().toUtc().add(const Duration(days: 5));
      await sync.reschedulePending(horizon);

      // Only near task within horizon should be scheduled
      expect(plugin.pending, hasLength(1));

      // Reconcile without horizon schedules all future intent
      await sync.reconcile();
      expect(plugin.pending, hasLength(2));

      sync.dispose();
    });
  });
}
