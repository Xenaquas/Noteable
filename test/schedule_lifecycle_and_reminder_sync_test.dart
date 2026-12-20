import 'dart:io';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDriftDatabase driftDb;
  late ReminderRepository reminderRepo;
  late TaskRepository taskRepo;
  late ScheduleRepository scheduleRepo;
  late NotificationSyncService syncService;

  setUp(() async {
    WorkspaceAccess.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('dm_sched_lifecycle_test_');
    driftDb = AppDriftDatabase.inDirectory(tempDir.path);
    reminderRepo = ReminderRepository(driftDb);
    taskRepo = TaskRepository(driftDb);
    syncService = NotificationSyncService(reminderRepo, taskRepo);
    scheduleRepo = ScheduleRepository(
      driftDb,
      notificationSyncService: syncService,
    );
  });

  tearDown(() async {
    syncService.dispose();
    WorkspaceAccess.resetForTest();
    await driftDb.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  DateTime truncateToSeconds(DateTime dt) =>
      DateTime.fromMillisecondsSinceEpoch(
        (dt.millisecondsSinceEpoch ~/ 1000) * 1000,
        isUtc: dt.isUtc,
      );

  group('Schedule Lifecycle & Durable Reminder Synchronization', () {
    test('1. Create event with reminder creates schedule and reminder intent atomically', () async {
      final now = truncateToSeconds(DateTime.now().toUtc());
      final start = now.add(const Duration(hours: 2));
      final end = start.add(const Duration(hours: 1));
      final reminder = start.subtract(const Duration(minutes: 15));

      final id = await scheduleRepo.upsertSchedule(
        title: 'Project sync meeting',
        description: 'Discuss Q4 roadmap',
        location: 'Room 301',
        startAtUtc: start,
        endAtUtc: end,
        reminderAtUtc: reminder,
      );

      expect(id, isPositive);

      // Verify Schedule row
      final schedule = await scheduleRepo.getSchedule(id);
      expect(schedule, isNotNull);
      expect(schedule!.title, 'Project sync meeting');
      expect(schedule.description, 'Discuss Q4 roadmap');
      expect(schedule.location, 'Room 301');
      expect(schedule.reminderAt, isNotNull);
      expect(schedule.reminderAt!.isAtSameMomentAs(reminder), isTrue);

      // Verify Reminders table row
      final reminders = await reminderRepo.forOwner(
        ownerType: 'schedule',
        ownerId: id,
      );
      expect(reminders.length, 1);
      final r = reminders.first;
      expect(r.ownerType, 'schedule');
      expect(r.ownerId, id);
      expect(r.fireAt.isAtSameMomentAs(reminder), isTrue);
      expect(r.status, kReminderScheduled);
    });

    test('2. Reschedule event updates date and reschedules reminder without duplicates', () async {
      final now = truncateToSeconds(DateTime.now().toUtc());
      final initialStart = now.add(const Duration(hours: 2));
      final initialReminder = initialStart.subtract(const Duration(minutes: 10));

      final id = await scheduleRepo.upsertSchedule(
        title: 'Team standup',
        startAtUtc: initialStart,
        reminderAtUtc: initialReminder,
      );

      // Verify initial reminder
      var reminders = await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id);
      expect(reminders.length, 1);
      expect(reminders.first.fireAt.isAtSameMomentAs(initialReminder), isTrue);

      // Reschedule to tomorrow
      final newStart = initialStart.add(const Duration(days: 1));
      final newReminder = newStart.subtract(const Duration(minutes: 30));

      await scheduleRepo.upsertSchedule(
        id: id,
        title: 'Team standup (rescheduled)',
        startAtUtc: newStart,
        reminderAtUtc: newReminder,
      );

      // Verify schedule was updated
      final updatedSchedule = await scheduleRepo.getSchedule(id);
      expect(updatedSchedule!.title, 'Team standup (rescheduled)');
      expect(updatedSchedule.startAt.isAtSameMomentAs(newStart), isTrue);
      expect(updatedSchedule.reminderAt!.isAtSameMomentAs(newReminder), isTrue);

      // Verify reminder intent was updated: only 1 active scheduled reminder
      reminders = await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id);
      final scheduled = reminders.where((r) => r.status == kReminderScheduled).toList();
      expect(scheduled.length, 1);
      expect(scheduled.first.fireAt.isAtSameMomentAs(newReminder), isTrue);
    });

    test('3. Clearing reminder marks reminder canceled', () async {
      final now = truncateToSeconds(DateTime.now().toUtc());
      final start = now.add(const Duration(hours: 3));
      final reminder = start.subtract(const Duration(minutes: 15));

      final id = await scheduleRepo.upsertSchedule(
        title: 'Coffee chat',
        startAtUtc: start,
        reminderAtUtc: reminder,
      );

      // Verify initial scheduled reminder
      var reminders = await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id);
      expect(reminders.where((r) => r.status == kReminderScheduled).length, 1);

      // Edit event to clear reminder
      await scheduleRepo.upsertSchedule(
        id: id,
        title: 'Coffee chat',
        startAtUtc: start,
        reminderAtUtc: null,
      );

      // Verify no active scheduled reminders remain
      reminders = await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id);
      final active = reminders.where((r) => r.status == kReminderScheduled).toList();
      expect(active, isEmpty);
    });

    test('4. Delete event removes schedule and associated reminder intent', () async {
      final now = truncateToSeconds(DateTime.now().toUtc());
      final start = now.add(const Duration(hours: 4));
      final reminder = start.subtract(const Duration(minutes: 15));

      final id = await scheduleRepo.upsertSchedule(
        title: 'Review app designs',
        startAtUtc: start,
        reminderAtUtc: reminder,
      );

      expect(await scheduleRepo.getSchedule(id), isNotNull);
      expect((await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id)).isNotEmpty, isTrue);

      // Delete schedule
      await scheduleRepo.deleteSchedule(id);

      expect(await scheduleRepo.getSchedule(id), isNull);
      final remainingReminders = await reminderRepo.forOwner(ownerType: 'schedule', ownerId: id);
      expect(remainingReminders, isEmpty);
    });

    test('5. All-day event calendar semantics use calendar-component arithmetic', () async {
      // All-day event for 2026-11-20
      final startUtc = DateTime.utc(2026, 11, 20);
      final endUtc = DateTime.utc(2026, 11, 21);

      final id = await scheduleRepo.upsertSchedule(
        title: 'All-Day Workshop',
        startAtUtc: startUtc,
        endAtUtc: endUtc,
        isAllDay: true,
      );

      final schedule = await scheduleRepo.getSchedule(id);
      expect(schedule!.isAllDay, isTrue);
      expect(schedule.startAt.toUtc(), DateTime.utc(2026, 11, 20));
      expect(schedule.endAt!.toUtc(), DateTime.utc(2026, 11, 21));
    });

    test('6. Multi-day event preserves duration and span across days', () async {
      final startUtc = DateTime.utc(2026, 12, 1, 9, 0);
      final endUtc = DateTime.utc(2026, 12, 3, 17, 0);

      final id = await scheduleRepo.upsertSchedule(
        title: 'Offsite Planning',
        startAtUtc: startUtc,
        endAtUtc: endUtc,
      );

      final schedule = await scheduleRepo.getSchedule(id);
      expect(schedule!.startAt.toUtc(), startUtc);
      expect(schedule.endAt!.toUtc(), endUtc);
      expect(schedule.endAt!.toUtc().difference(schedule.startAt.toUtc()).inHours, 56);
    });

    test('7. Linked note association is preserved', () async {
      final startUtc = truncateToSeconds(DateTime.now().toUtc().add(const Duration(hours: 5)));
      const noteId = 42;

      final id = await scheduleRepo.upsertSchedule(
        title: 'Event with Note',
        startAtUtc: startUtc,
        noteId: noteId,
      );

      final schedule = await scheduleRepo.getSchedule(id);
      expect(schedule!.noteId, 42);
    });
  });
}
