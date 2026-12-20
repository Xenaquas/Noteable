import '../../core/services/notification_sync_service.dart';
import '../../core/services/workspace_access.dart';
import 'package:drift/drift.dart';

import '../local/databases/app_drift_database.dart';

class ScheduleRepository {
  ScheduleRepository(
    this._db, {
    NotificationSyncService? notificationSyncService,
  }) : _notificationSyncService = notificationSyncService;

  final AppDriftDatabase _db;
  final NotificationSyncService? _notificationSyncService;
  SchedulesDao get _dao => _db.schedulesDao;

  String? synchronizationWarning;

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
    final savedId = await WorkspaceAccess.run(() => _db.transaction(() async {
      final companion = SchedulesCompanion(
        id: id == null ? const Value.absent() : Value(id),
        title: Value(title),
        description: Value(description),
        startAt: Value(startAtUtc),
        endAt: Value(endAtUtc),
        isAllDay: Value(isAllDay),
        recurrenceRule: Value(recurrenceRule),
        reminderAt: Value(reminderAtUtc),
        notificationId: Value(notificationId),
        noteId: Value(noteId),
        location: Value(location),
        updatedAt: Value(DateTime.now().toUtc()),
      );

      final int actualId;
      if (id != null) {
        await _dao.upsertSchedule(companion);
        actualId = id;
      } else {
        actualId = await _dao.insertSchedule(companion);
      }

      await _syncReminderIntent(actualId, reminderAtUtc);
      return actualId;
    }));

    if (_notificationSyncService != null) {
      try {
        await _notificationSyncService.reconcile();
        synchronizationWarning = _notificationSyncService.issue.value;
      } catch (_) {
        synchronizationWarning =
            'Saved on device; notification synchronization needs retry.';
      }
    }

    return savedId;
  }

  Future<void> _syncReminderIntent(int id, DateTime? reminderAtUtc) async {
    final rows = await (_db.select(
      _db.reminders,
    )..where((r) => r.ownerType.equals('schedule') & r.ownerId.equals(id))).get();

    final wanted = reminderAtUtc != null && reminderAtUtc.isAfter(DateTime.now().toUtc());
    Reminder? keep;
    if (wanted) {
      for (final row in rows) {
        if (row.fireAt.isAtSameMomentAs(reminderAtUtc)) {
          keep = row;
          if (row.status == kReminderScheduled) break;
        }
      }
    }

    for (final row in rows) {
      if (row.id == keep?.id) {
        if (row.status != kReminderScheduled) {
          await _db.remindersDao.markStatus(row.id, kReminderScheduled);
        }
      } else {
        if (row.status == kReminderScheduled) {
          await _db.remindersDao.markStatus(row.id, kReminderCanceled);
        }
      }
    }

    if (wanted && keep == null) {
      await _db.remindersDao.insertReminder(
        RemindersCompanion(
          ownerType: const Value('schedule'),
          ownerId: Value(id),
          fireAt: Value(reminderAtUtc),
        ),
      );
    }
  }

  Future<List<Schedule>> betweenUtc(DateTime startUtc, DateTime endUtc) =>
      _dao.schedulesBetween(startUtc, endUtc);

  Future<List<Schedule>> allSchedules() => _dao.allSchedules();

  Future<Schedule?> getSchedule(int id) => WorkspaceAccess.run(() async {
    return (_db.select(
      _db.schedules,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
  });

  Future<void> deleteSchedule(int id) async {
    await WorkspaceAccess.run(() => _db.transaction(() async {
      await (_db.delete(
        _db.reminders,
      )..where((r) => r.ownerType.equals('schedule') & r.ownerId.equals(id))).go();
      await _dao.deleteSchedule(id);
    }));

    if (_notificationSyncService != null) {
      try {
        await _notificationSyncService.reconcile();
      } catch (_) {}
    }
  }
}
