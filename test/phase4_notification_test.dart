import 'dart:async';
import 'package:timezone/timezone.dart' as tz;
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'support/phase1_fixtures.dart';

class FakeNotifications implements FlutterLocalNotificationsPlugin {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  final pending = <int, PendingNotificationRequest>{};
  final active = <int, ActiveNotification>{};
  @override
  Future<List<ActiveNotification>> getActiveNotifications() async =>
      active.values.toList();
  int schedules = 0, cancels = 0;
  bool failSchedule = false, failCancel = false;
  final modes = <AndroidScheduleMode>[];
  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => pending.values.toList();
  @override
  Future<void> cancel(int id, {String? tag}) async {
    if (failCancel) throw StateError('injected cancel failure');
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
    if (failSchedule) throw StateError('injected schedule failure');
    schedules++;
    modes.add(androidScheduleMode);
    pending[id] = PendingNotificationRequest(id, title, body, payload);
  }

  int initializations = 0;
  bool failInit = false;
  Completer<void>? gate;
  @override
  Future<bool?> initialize(
    InitializationSettings settings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    initializations++;
    if (gate != null) await gate!.future;
    if (failInit) throw StateError('injected initialization failure');
    return true;
  }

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
  late Phase1Fixture f;
  setUp(() async {
    f = Phase1Fixture();
    await f.open();
  });
  tearDown(() async {
    await f.close();
  });
  test(
    'concurrent initialization shares completion rather than premature readiness',
    () async {
      final plugin = FakeNotifications()..gate = Completer<void>();
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
      );
      final first = service.init();
      bool secondReady = false;
      final second = service.init().then((_) {
        secondReady = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(secondReady, isFalse);
      plugin.gate!.complete();
      await Future.wait([first, second]);
      expect(plugin.initializations, 1);
    },
  );
  test('failed initialization permits controlled retry', () async {
    final plugin = FakeNotifications()..failInit = true;
    final service = NotificationSyncService(
      f.reminders,
      f.tasks,
      plugin: plugin,
    );
    await expectLater(service.init(), throwsStateError);
    plugin.failInit = false;
    await service.init();
    expect(plugin.initializations, 2);
  });
  test(
    'all future intent reconciles once, permission changes and native failures converge',
    () async {
      final plugin = FakeNotifications();
      bool allowed = true, exact = false;
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => allowed,
        exactAlarmsEnabled: () async => exact,
      );
      final id = await f.addTask(
        reminderAt: DateTime.now().toUtc().add(const Duration(days: 30)),
      );
      await Future.wait([
        service.reconcile(),
        service.reconcile(),
        service.reconcile(),
      ]);
      expect(plugin.schedules, 1);
      expect(plugin.pending, hasLength(1));
      expect(plugin.modes.single, AndroidScheduleMode.inexactAllowWhileIdle);
      exact = true;
      await service.reconcile();
      expect(plugin.schedules, 2);
      expect(plugin.pending, hasLength(1));
      allowed = false;
      await service.reconcile();
      expect(plugin.pending, isEmpty);
      expect(service.issue.value, contains('disabled'));
      allowed = true;
      plugin.failSchedule = true;
      await expectLater(service.reconcile(), throwsStateError);
      expect(service.issue.value, contains('failed'));
      plugin.failSchedule = false;
      await service.reconcile();
      expect(plugin.pending, hasLength(1));
      await f.tasks.toggleComplete(id, true);
      plugin.failCancel = true;
      await expectLater(service.reconcile(), throwsStateError);
      expect(
        (await f.reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).single.status,
        kReminderCanceled,
      );
      plugin.failCancel = false;
      await service.reconcile();
      expect(plugin.pending, isEmpty);
      expect(
        (await f.reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).single.notificationId,
        '',
      );
      service.dispose();
    },
  );
  test(
    'deleted owners and invalid reminder types never schedule; stale native registrations cancel',
    () async {
      final plugin = FakeNotifications();
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
        noteExists: (_) async => false,
      );
      final at = DateTime.now().toUtc().add(const Duration(days: 2));
      final id = await f.addTask(reminderAt: at);
      await service.reconcile();
      expect(plugin.pending, hasLength(1));
      await f.tasks.deleteTask(id);
      for (final type in ['task', 'note', 'schedule', 'invalid']) {
        await f.reminders.insert(ownerType: type, ownerId: 999, fireAtUtc: at);
      }
      await service.reconcile();
      expect(plugin.pending, isEmpty);
      expect(
        (await f.reminders.all()).every((r) => r.status == kReminderCanceled),
        isTrue,
      );
      service.dispose();
    },
  );
  test(
    '32-bit mapping collisions do not overwrite another pending notification',
    () async {
      final plugin = FakeNotifications();
      plugin.pending[1] = const PendingNotificationRequest(
        1,
        'unrelated',
        'other feature',
        'other',
      );
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );
      final task = await f.addTask();
      await f.drift
          .into(f.drift.reminders)
          .insert(
            RemindersCompanion(
              id: const Value(3000000000),
              ownerType: const Value('task'),
              ownerId: Value(task),
              fireAt: Value(
                DateTime.now().toUtc().add(const Duration(days: 20)),
              ),
            ),
          );
      await service.reconcile();
      expect(plugin.pending.keys.toSet(), {1, 2});
      expect(plugin.pending[1]!.payload, 'other');
      expect((await f.reminders.all()).single.notificationId, '2');
      await service.reconcile();
      expect(plugin.schedules, 1);
      service.dispose();
    },
  );
  test(
    'foreground fallback excludes completed and consumes each due reminder once',
    () async {
      final plugin = FakeNotifications();
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => false,
        exactAlarmsEnabled: () async => false,
      );
      await service.enterForeground();
      final id = await f.addTask(
        reminderAt: DateTime.now().toUtc().add(const Duration(seconds: 2)),
      );
      await f.tasks.toggleComplete(id, true);
      final events = <ReminderAlert>[];
      final sub = service.foregroundAlerts.listen(events.add);
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      await service.checkDueReminders();
      await service.checkDueReminders();
      expect(events, isEmpty);
      await sub.cancel();
      service.dispose();
    },
  );
  test(
    'stale persisted mapping cannot overwrite an unrelated native request',
    () async {
      final plugin = FakeNotifications();
      plugin.pending[1] = const PendingNotificationRequest(
        1,
        'unrelated',
        'other',
        'other',
      );
      final id = await f.addTask(
        reminderAt: DateTime.now().toUtc().add(const Duration(days: 2)),
      );
      final r = (await f.reminders.forOwner(
        ownerType: 'task',
        ownerId: id,
      )).single;
      await f.reminders.setNotificationId(r.id, '1');
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );
      await service.reconcile();
      expect(plugin.pending[1]!.payload, 'other');
      expect((await f.reminders.all()).single.notificationId, '2');
      service.dispose();
    },
  );

  test(
    'reconciliation does not swallow a due foreground fallback before timer tick',
    () async {
      final plugin = FakeNotifications();
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => false,
        exactAlarmsEnabled: () async => false,
      );
      await service.enterForeground();
      final events = <ReminderAlert>[];
      final sub = service.foregroundAlerts.listen(events.add);
      final id = await f.addTask(
        reminderAt: DateTime.now().toUtc().add(const Duration(seconds: 1)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await service.reconcile();
      await service.checkDueReminders();
      await Future<void>.delayed(Duration.zero);
      expect(events.map((e) => e.ownerId), [id]);
      await service.checkDueReminders();
      expect(events, hasLength(1));
      await sub.cancel();
      service.dispose();
    },
  );
  test(
    'deleted task dismisses owned active notification while preserving other channels',
    () async {
      final plugin = FakeNotifications();
      final service = NotificationSyncService(
        f.reminders,
        f.tasks,
        plugin: plugin,
        notificationsEnabled: () async => true,
        exactAlarmsEnabled: () async => true,
      );
      final id = await f.addTask(
        reminderAt: DateTime.now().toUtc().add(const Duration(days: 1)),
      );
      await service.reconcile();
      final n = int.parse((await f.reminders.all()).single.notificationId!);
      plugin.pending.remove(n);
      plugin.active[n] = ActiveNotification(
        id: n,
        channelId: 'reminders_standard',
      );
      plugin.active[999] = const ActiveNotification(
        id: 999,
        channelId: 'other',
      );
      await f.tasks.deleteTask(id);
      await service.reconcile();
      expect(plugin.active.keys, [999]);
      service.dispose();
    },
  );
}
