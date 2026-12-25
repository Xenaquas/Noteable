import 'dart:async';
import 'dart:io';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/widgets/in_app_reminder_host.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _RecordedSchedule {
  _RecordedSchedule({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.mode,
    required this.payload,
  });

  final int id;
  final String? title;
  final String? body;
  final tz.TZDateTime scheduledDate;
  final AndroidScheduleMode mode;
  final String? payload;
}

class _SpyNotificationsPlugin implements FlutterLocalNotificationsPlugin {
  final pending = <int, PendingNotificationRequest>{};
  final active = <int, ActiveNotification>{};
  final history = <_RecordedSchedule>[];
  int permissionRequests = 0;
  int cancelCalls = 0;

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
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => pending.values.toList();

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async =>
      active.values.toList();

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
    history.add(
      _RecordedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        mode: androidScheduleMode,
        payload: payload,
      ),
    );
    pending[id] = PendingNotificationRequest(id, title, body, payload);
  }

  @override
  Future<void> cancel(int id, {String? tag}) async {
    cancelCalls++;
    pending.remove(id);
    active.remove(id);
  }

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNoteRepo implements NoteRepository {
  _FakeNoteRepo(this._notes);

  final Map<int, NoteEntity> _notes;

  @override
  Future<NoteEntity?> getNoteSummary(int id) async {
    final note = _notes[id];
    if (note == null) return null;
    return note.isLocked
        ? note.copyWith(
            title: 'Locked note',
            contentJson: '[]',
            contentPlain: '',
          )
        : note;
  }

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  void notifyWorkspaceChanged() {}
  @override
  Future<int> createEmptyNote({String category = 'Personal'}) =>
      throw UnimplementedError();
  @override
  Future<void> deleteNote(int id) => throw UnimplementedError();
  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  ) => throw UnimplementedError();
  @override
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  }) => throw UnimplementedError();
  @override
  Future<int> insertNote(NoteEntity note) => throw UnimplementedError();
  @override
  Future<bool> isNoteLocked(int id) async => _notes[id]?.isLocked ?? false;
  @override
  Future<List<AttachmentEntity>> listAllAttachments() =>
      throw UnimplementedError();
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) =>
      throw UnimplementedError();
  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) async =>
      _notes.values.toList();
  @override
  Future<void> replaceAttachments({
    required int noteId,
    required List<AttachmentEntity> attachments,
  }) => throw UnimplementedError();
  @override
  Future<bool> restoreDeletedNote(int id) => throw UnimplementedError();
  @override
  Future<int> saveNoteWithAttachments(
    NoteEntity note,
    List<AttachmentEntity> attachments,
  ) => throw UnimplementedError();
  @override
  Future<List<NoteEntity>> searchNotes(String query) =>
      throw UnimplementedError();
  @override
  Future<void> updateNote(NoteEntity note) => throw UnimplementedError();
  @override
  Future<int> upsert(NoteEntity note) => throw UnimplementedError();
}

class _InMemoryReminderRepo implements ReminderRepository {
  final rows = <Reminder>[];
  int _nextId = 1;

  @override
  Future<int> insert({
    required String ownerType,
    required int ownerId,
    required DateTime fireAtUtc,
    String? notificationId,
  }) async {
    final id = _nextId++;
    final now = DateTime.now().toUtc();
    rows.add(
      Reminder(
        id: id,
        ownerType: ownerType,
        ownerId: ownerId,
        fireAt: fireAtUtc.toUtc(),
        status: kReminderScheduled,
        notificationId: notificationId,
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemorySyncService implements NotificationSyncService {
  _InMemorySyncService(this._reminders, this._alerts);

  final _InMemoryReminderRepo _reminders;
  final Stream<ReminderAlert> _alerts;
  final pending = <int, PendingNotificationRequest>{};

  @override
  Stream<ReminderAlert> get foregroundAlerts => _alerts;

  @override
  Stream<NotificationTap> get tapEvents => const Stream.empty();

  @override
  Future<void> enterForeground() async {}

  @override
  Future<void> enterBackground() async {}

  @override
  Future<void> reconcile({DateTime? untilUtc}) async {
    pending.clear();
    for (final r in _reminders.rows) {
      if (r.status == kReminderScheduled) {
        pending[r.id] = PendingNotificationRequest(
          r.id,
          r.ownerType == 'schedule' ? 'Event reminder' : 'Reminder',
          'A reminder is due. Open the app to view it.',
          'v2:${r.id}:${r.ownerType}:${r.ownerId}:${r.fireAt.millisecondsSinceEpoch}:1:standard',
        );
      }
    }
  }

  @override
  Future<int> scheduleReminder(
    Reminder reminder, {
    String? title,
    String? body,
    ReminderTone tone = ReminderTone.standard,
  }) async {
    await reconcile();
    return reminder.id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryScheduleRepo implements ScheduleRepository {
  _InMemoryScheduleRepo(this._schedule, this._reminders, this._sync);

  Schedule _schedule;
  final _InMemoryReminderRepo _reminders;
  final _InMemorySyncService _sync;

  @override
  String? synchronizationWarning;

  @override
  Future<Schedule?> getSchedule(int id) async =>
      _schedule.id == id ? _schedule : null;

  @override
  Future<int> upsertSchedule({
    int? id,
    required String title,
    String? description,
    required DateTime startAtUtc,
    DateTime? endAtUtc,
    bool isAllDay = false,
    String? recurrenceRule,
    DateTime? reminderAtUtc,
    String? notificationId,
    int? noteId,
    String? location,
  }) async {
    // Mirrors production ScheduleRepository.upsertSchedule: persists reminderAt,
    // inserts the scheduled reminder intent, and reconciles NotificationSyncService.
    _schedule = Schedule(
      id: id ?? _schedule.id,
      title: title,
      description: description,
      startAt: startAtUtc,
      endAt: endAtUtc,
      isAllDay: isAllDay,
      recurrenceRule: recurrenceRule,
      reminderAt: reminderAtUtc,
      notificationId: notificationId,
      noteId: noteId,
      location: location,
      createdAt: _schedule.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
    if (reminderAtUtc != null) {
      await _reminders.insert(
        ownerType: 'schedule',
        ownerId: _schedule.id,
        fireAtUtc: reminderAtUtc,
      );
    }
    await _sync.reconcile();
    return _schedule.id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();

  DateTime truncateToSeconds(DateTime dt) =>
      DateTime.fromMillisecondsSinceEpoch(
        (dt.millisecondsSinceEpoch ~/ 1000) * 1000,
        isUtc: dt.isUtc,
      );

  group('Phase 04B: Drift & NotificationSyncService Reliability', () {
    late Directory tempDir;
    late AppDriftDatabase db;
    late ReminderRepository reminderRepo;
    late TaskRepository taskRepo;

    setUp(() async {
      WorkspaceAccess.resetForTest();
      tempDir = Directory.systemTemp.createTempSync('nh_phase04b_acceptance_');
      db = AppDriftDatabase.inDirectory(tempDir.path);
      reminderRepo = ReminderRepository(db);
      taskRepo = TaskRepository(db);
    });

    tearDown(() async {
      WorkspaceAccess.resetForTest();
      try {
        await db.close();
      } catch (_) {}
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test(
      'denied permission cancels NoteHaven v2 reminders, preserves unrelated pending entries, and regrant restores without duplicates',
      () async {
        var notificationsAllowed = true;
        var exactAlarmsAllowed = true;
        final plugin = _SpyNotificationsPlugin();
        plugin.pending[999001] = const PendingNotificationRequest(
          999001,
          'Other',
          'Non-v2',
          'legacy-unrelated',
        );

        final service = NotificationSyncService(
          reminderRepo,
          taskRepo,
          plugin: plugin,
          notificationsEnabled: () async => notificationsAllowed,
          exactAlarmsEnabled: () async => exactAlarmsAllowed,
        );
        addTearDown(service.dispose);

        final scheduleRepo = ScheduleRepository(
          db,
          notificationSyncService: service,
        );
        final futureAt = truncateToSeconds(
          DateTime.now().toUtc().add(const Duration(hours: 2)),
        );

        await scheduleRepo.upsertSchedule(
          title: 'SYNTH_DENIED_FLOW_EVENT',
          startAtUtc: futureAt.add(const Duration(minutes: 15)),
          reminderAtUtc: futureAt,
        );

        final reminders = await reminderRepo.all();
        expect(reminders, hasLength(1));
        final expectedNotifId = int.parse(reminders.single.notificationId!);
        expect(plugin.pending.containsKey(expectedNotifId), isTrue);
        expect(service.issue.value, isNull);

        // Negative control: revoke POST_NOTIFICATIONS.
        notificationsAllowed = false;
        await service.reconcile();

        expect(plugin.pending.containsKey(expectedNotifId), isFalse);
        expect(plugin.pending.containsKey(999001), isTrue);
        expect(
          service.issue.value,
          contains('System notifications are disabled'),
        );

        // Regrant POST_NOTIFICATIONS -> restores single pending reminder.
        notificationsAllowed = true;
        final schedulesBeforeRegrant = plugin.history.length;
        await service.reconcile();

        expect(plugin.pending.containsKey(expectedNotifId), isTrue);
        expect(
          plugin.pending.keys.where((k) => k != 999001).toList(),
          equals([expectedNotifId]),
        );
        expect(plugin.history.length, schedulesBeforeRegrant + 1);
        expect(service.issue.value, isNull);

        // Idempotent second reconcile does not duplicate schedule calls.
        await service.reconcile();
        expect(plugin.history.length, schedulesBeforeRegrant + 1);
        expect(plugin.permissionRequests, 0);
      },
    );

    test(
      'inexact alarm fallback uses inexactAllowWhileIdle with honest delay notice and upgrades cleanly when exact alarms return',
      () async {
        var exactAlarmsAllowed = false;
        final plugin = _SpyNotificationsPlugin();
        final service = NotificationSyncService(
          reminderRepo,
          taskRepo,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => exactAlarmsAllowed,
        );
        addTearDown(service.dispose);

        final futureAt = truncateToSeconds(
          DateTime.now().toUtc().add(const Duration(hours: 3)),
        );
        final taskId = await taskRepo.saveTask(
          TasksCompanion(
            title: const Value('SYNTH_INEXACT_TASK'),
            dueAt: Value(futureAt),
            reminderAt: Value(futureAt),
          ),
        );
        expect(taskId, isPositive);

        await service.reconcile();

        expect(plugin.pending.values, hasLength(1));
        expect(
          plugin.history.last.mode,
          AndroidScheduleMode.inexactAllowWhileIdle,
        );
        expect(plugin.history.last.payload, contains(':0:'));
        expect(service.issue.value, contains('Exact alarms are unavailable'));

        // Re-enabling exact alarms replaces inexact alarm with exactAllowWhileIdle.
        exactAlarmsAllowed = true;
        await service.reconcile();

        expect(plugin.pending.values, hasLength(1));
        expect(
          plugin.history.last.mode,
          AndroidScheduleMode.exactAllowWhileIdle,
        );
        expect(plugin.history.last.payload, contains(':1:'));
        expect(service.issue.value, isNull);
      },
    );

    test(
      'editing, rescheduling, completing, and deleting tasks & schedules never leave duplicate or stale native notifications',
      () async {
        final plugin = _SpyNotificationsPlugin();
        final service = NotificationSyncService(
          reminderRepo,
          taskRepo,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        addTearDown(service.dispose);

        final scheduleRepo = ScheduleRepository(
          db,
          notificationSyncService: service,
        );

        final t1 = truncateToSeconds(
          DateTime.now().toUtc().add(const Duration(hours: 2)),
        );
        final t2 = t1.add(const Duration(hours: 4));

        // 1. Create schedule -> 1 pending notification.
        final schedId = await scheduleRepo.upsertSchedule(
          title: 'SYNTH_EDITABLE_EVENT',
          startAtUtc: t1.add(const Duration(minutes: 30)),
          reminderAtUtc: t1,
        );
        expect(plugin.pending, hasLength(1));
        final firstSchedNotifId = plugin.pending.keys.single;

        // 2. Reschedule schedule -> old notification canceled, exactly 1 new pending.
        await scheduleRepo.upsertSchedule(
          id: schedId,
          title: 'SYNTH_EDITABLE_EVENT_MOVED',
          startAtUtc: t2.add(const Duration(minutes: 30)),
          reminderAtUtc: t2,
        );
        expect(plugin.pending, hasLength(1));
        expect(
          plugin.pending.values.single.payload,
          contains(':${t2.millisecondsSinceEpoch}:'),
        );
        expect(
          plugin.pending.containsKey(firstSchedNotifId),
          isFalse,
          reason: 'Old schedule reminder notification ID must be canceled',
        );

        // 3. Clear schedule reminder -> 0 pending notifications.
        await scheduleRepo.upsertSchedule(
          id: schedId,
          title: 'SYNTH_EDITABLE_EVENT_MOVED',
          startAtUtc: t2.add(const Duration(minutes: 30)),
          reminderAtUtc: null,
        );
        expect(plugin.pending, isEmpty);

        // 4. Create task with reminder -> reschedule -> complete -> 0 pending.
        final taskId = await taskRepo.saveTask(
          TasksCompanion(
            title: const Value('SYNTH_COMPLETABLE_TASK'),
            dueAt: Value(t1),
            reminderAt: Value(t1),
          ),
        );
        await service.reconcile();
        expect(plugin.pending, hasLength(1));

        await taskRepo.saveTask(
          TasksCompanion(id: Value(taskId), reminderAt: Value(t2)),
        );
        await service.reconcile();
        expect(plugin.pending, hasLength(1));
        expect(
          plugin.pending.values.single.payload,
          contains(':${t2.millisecondsSinceEpoch}:'),
        );

        await taskRepo.toggleComplete(taskId, true);
        await service.reconcile();
        expect(plugin.pending, isEmpty);

        // Subsequent reconcile must never re-schedule completed task.
        await service.reconcile();
        expect(plugin.pending, isEmpty);
      },
    );

    test(
      'simulated restart & reboot restores future reminders, skips past-due catch-up spam, and persists task/Today/schedule state',
      () async {
        final nowUtc = truncateToSeconds(DateTime.now().toUtc());
        final todayUtc = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
        final todayTaskDue = todayUtc.add(
          const Duration(hours: 23, minutes: 55),
        );
        final futureReminder = nowUtc.add(const Duration(hours: 5));
        final pastReminder = nowUtc.subtract(const Duration(minutes: 15));

        final openTaskId = await taskRepo.saveTask(
          TasksCompanion(
            title: const Value('SYNTH_TODAY_OPEN_TASK'),
            dueAt: Value(todayTaskDue),
            reminderAt: Value(futureReminder),
            priority: const Value(kPriorityHigh),
          ),
        );
        final doneTaskId = await taskRepo.saveTask(
          TasksCompanion(
            title: const Value('SYNTH_TODAY_DONE_TASK'),
            dueAt: Value(todayTaskDue),
            isCompleted: const Value(true),
          ),
        );
        final schedRepo = ScheduleRepository(db);
        final schedId = await schedRepo.upsertSchedule(
          title: 'SYNTH_REBOOT_SCHEDULE',
          startAtUtc: futureReminder.add(const Duration(minutes: 30)),
          reminderAtUtc: futureReminder,
        );
        final pastReminderId = await reminderRepo.insert(
          ownerType: 'schedule',
          ownerId: schedId,
          fireAtUtc: pastReminder,
        );

        // Simulate app close + device reboot (DB closed, empty OS pending queue).
        await db.close();

        final reopenedDb = AppDriftDatabase.inDirectory(tempDir.path);
        db = reopenedDb;
        final reopenedReminders = ReminderRepository(reopenedDb);
        final reopenedTasks = TaskRepository(reopenedDb);
        final reopenedSchedules = ScheduleRepository(reopenedDb);
        final rebootedPlugin = _SpyNotificationsPlugin();
        final rebootedService = NotificationSyncService(
          reopenedReminders,
          reopenedTasks,
          plugin: rebootedPlugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        addTearDown(rebootedService.dispose);

        final foregroundAlerts = <ReminderAlert>[];
        final sub = rebootedService.foregroundAlerts.listen(
          foregroundAlerts.add,
        );
        addTearDown(sub.cancel);

        await rebootedService.reconcile();

        // Future task + future schedule restored into OS pending queue.
        expect(rebootedPlugin.pending, hasLength(2));

        // Past-due reminder consumed as fired without catch-up alert spam.
        final allReminders = await reopenedReminders.all();
        final pastRow = allReminders.firstWhere((r) => r.id == pastReminderId);
        expect(pastRow.status, kReminderFired);
        expect(foregroundAlerts, isEmpty);

        // Task status, due date, Today query, and schedule persist across restart.
        final todayTasks = await reopenedTasks.tasksForDayUtc(todayUtc);
        expect(
          todayTasks.map((t) => t.id),
          containsAll([openTaskId, doneTaskId]),
        );
        expect(
          todayTasks.firstWhere((t) => t.id == openTaskId).isCompleted,
          isFalse,
        );
        expect(
          todayTasks.firstWhere((t) => t.id == doneTaskId).isCompleted,
          isTrue,
        );
        final persistedSched = await reopenedSchedules.getSchedule(schedId);
        expect(persistedSched, isNotNull);
        expect(persistedSched!.title, 'SYNTH_REBOOT_SCHEDULE');
        expect(
          persistedSched.reminderAt!.isAtSameMomentAs(futureReminder),
          isTrue,
        );
      },
    );

    test(
      'UTC day-boundary queries and timezone shifts preserve exact UTC firing instant without duplicates',
      () async {
        final previousLocal = tz.local;
        addTearDown(() => tz.setLocalLocation(previousLocal));

        final plugin = _SpyNotificationsPlugin();
        final service = NotificationSyncService(
          reminderRepo,
          taskRepo,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
        );
        addTearDown(service.dispose);
        final scheduleRepo = ScheduleRepository(
          db,
          notificationSyncService: service,
        );

        final futureDay = DateTime.now().toUtc().add(const Duration(days: 2));
        final dayStart = DateTime.utc(
          futureDay.year,
          futureDay.month,
          futureDay.day,
        );
        final lateUtc = dayStart.add(const Duration(hours: 23, minutes: 59));
        final nextDayEarlyUtc = dayStart.add(
          const Duration(days: 1, minutes: 1),
        );

        final lateId = await scheduleRepo.upsertSchedule(
          title: 'SYNTH_LATE_UTC_EVENT',
          startAtUtc: lateUtc,
          reminderAtUtc: lateUtc,
        );
        final earlyId = await scheduleRepo.upsertSchedule(
          title: 'SYNTH_NEXT_DAY_UTC_EVENT',
          startAtUtc: nextDayEarlyUtc,
        );

        final dayWindow = await scheduleRepo.betweenUtc(
          dayStart,
          dayStart.add(const Duration(days: 1)),
        );
        expect(dayWindow.map((s) => s.id), contains(lateId));
        expect(dayWindow.map((s) => s.id), isNot(contains(earlyId)));

        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
        await service.reconcile();
        expect(plugin.pending, hasLength(1));
        expect(plugin.history.last.scheduledDate.toUtc(), equals(lateUtc));

        tz.setLocalLocation(tz.getLocation('America/New_York'));
        await service.reconcile();
        expect(plugin.pending, hasLength(1));
        expect(plugin.history.last.scheduledDate.toUtc(), equals(lateUtc));
      },
    );

    test(
      'OS notifications always redact private titles and never leak secret note/schedule/task text',
      () async {
        final plugin = _SpyNotificationsPlugin();
        final service = NotificationSyncService(
          reminderRepo,
          taskRepo,
          plugin: plugin,
          notificationsEnabled: () async => true,
          exactAlarmsEnabled: () async => true,
          noteExists: (_) async => true,
        );
        addTearDown(service.dispose);
        final scheduleRepo = ScheduleRepository(
          db,
          notificationSyncService: service,
        );

        final futureAt = truncateToSeconds(
          DateTime.now().toUtc().add(const Duration(hours: 2)),
        );
        await scheduleRepo.upsertSchedule(
          title: 'SYNTH_TOP_SECRET_SCHEDULE',
          startAtUtc: futureAt.add(const Duration(minutes: 10)),
          reminderAtUtc: futureAt,
          noteId: 77,
        );
        await taskRepo.saveTask(
          TasksCompanion(
            title: const Value('SYNTH_TOP_SECRET_TASK'),
            reminderAt: Value(futureAt.add(const Duration(minutes: 5))),
            noteId: const Value(77),
          ),
        );
        await reminderRepo.insert(
          ownerType: 'note',
          ownerId: 77,
          fireAtUtc: futureAt.add(const Duration(minutes: 10)),
        );

        await service.reconcile();

        expect(plugin.pending, hasLength(3));
        for (final req in plugin.pending.values) {
          expect(req.title, isNot(contains('SYNTH_TOP_SECRET')));
          expect(req.body, isNot(contains('SYNTH_TOP_SECRET')));
          expect(
            req.body,
            equals('A reminder is due. Open the app to view it.'),
          );
        }
      },
    );
  });

  group('Phase 04B: InAppReminderHost Redaction & Single-Fire Snooze', () {
    testWidgets(
      'snoozing a locked-note schedule creates exactly one reminder, preserves OS & UI redaction, and guards double-tap',
      (tester) async {
        final auth = NoteAuthorization();
        final lockedNote = NoteEntity(
          id: 42,
          title: 'SYNTH_LOCKED_PRIVATE_NOTE',
          category: 'Personal',
          contentJson: '[]',
          contentPlain: '',
          isLocked: true,
          isPinned: false,
          createdAt: DateTime.utc(2026, 12, 25),
          updatedAt: DateTime.utc(2026, 12, 25),
        );
        final noteRepo = _FakeNoteRepo({42: lockedNote});
        final navKey = GlobalKey<NavigatorState>();

        final startAt = truncateToSeconds(
          DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
        final initialSchedule = Schedule(
          id: 101,
          title: 'SYNTH_SECRET_LINKED_SCHEDULE',
          startAt: startAt,
          isAllDay: false,
          noteId: 42,
          createdAt: DateTime.utc(2026, 12, 25),
          updatedAt: DateTime.utc(2026, 12, 25),
        );

        final memReminderRepo = _InMemoryReminderRepo();
        final alertController = StreamController<ReminderAlert>.broadcast();
        final memSync = _InMemorySyncService(
          memReminderRepo,
          alertController.stream,
        );
        final memScheduleRepo = _InMemoryScheduleRepo(
          initialSchedule,
          memReminderRepo,
          memSync,
        );

        addTearDown(() async {
          await alertController.close();
          auth.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              noteAuthorizationProvider.overrideWithValue(auth),
              notificationSyncServiceProvider.overrideWithValue(memSync),
              scheduleRepoProvider.overrideWithValue(memScheduleRepo),
              reminderRepoProvider.overrideWithValue(memReminderRepo),
              noteRepoProvider.overrideWithValue(noteRepo),
            ],
            child: MaterialApp(
              navigatorKey: navKey,
              home: InAppReminderHost(
                navigatorKey: navKey,
                child: const Scaffold(body: Text('Home')),
              ),
            ),
          ),
        );
        await tester.pump();

        alertController.add(
          ReminderAlert(
            ownerType: 'schedule',
            ownerId: initialSchedule.id,
            fireAt: DateTime.now().toUtc(),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Banner must be redacted for locked linked note.
        expect(find.text('Event reminder starts now!'), findsOneWidget);
        expect(
          find.textContaining('SYNTH_SECRET_LINKED_SCHEDULE'),
          findsNothing,
        );

        // Tap Snooze twice rapidly to prove single-fire + re-entrancy guard.
        final snoozeButton = find.text('Snooze');
        expect(snoozeButton, findsOneWidget);
        await tester.tap(snoozeButton);
        await tester.tap(snoozeButton, warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Exactly ONE scheduled reminder row (regression guard against duplicate snooze bug).
        final activeReminders = memReminderRepo.rows
            .where((r) => r.status == kReminderScheduled)
            .toList();
        expect(activeReminders, hasLength(1));

        // Exactly ONE scheduled OS notification, and it must remain redacted.
        expect(memSync.pending, hasLength(1));
        final pendingReq = memSync.pending.values.single;
        expect(pendingReq.title, equals('Event reminder'));
        expect(
          pendingReq.body,
          equals('A reminder is due. Open the app to view it.'),
        );
        expect(pendingReq.title, isNot(contains('SYNTH_SECRET')));
        expect(pendingReq.body, isNot(contains('SYNTH_SECRET')));

        // Schedule row persists the snoozed reminder timestamp.
        final updatedSchedule = await memScheduleRepo.getSchedule(
          initialSchedule.id,
        );
        expect(updatedSchedule?.reminderAt, isNotNull);
        expect(
          updatedSchedule!.reminderAt!.isAtSameMomentAs(
            activeReminders.single.fireAt,
          ),
          isTrue,
        );

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
