import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../data/local/databases/app_database.dart';
import '../../data/local/databases/app_drift_database.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/repositories/task_repository.dart';
import 'workspace_access.dart';

/// Persisted reminder intent is authoritative; Android convergence is retryable.
class NotificationSyncService {
  NotificationSyncService(
    this._remindersRepo,
    this._taskRepo, {
    FlutterLocalNotificationsPlugin? plugin,
    Future<bool> Function()? notificationsEnabled,
    Future<bool> Function()? exactAlarmsEnabled,
    Future<bool> Function(int)? noteExists,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _notificationsEnabled = notificationsEnabled,
       _exactAlarmsEnabled = exactAlarmsEnabled,
       _noteExists = noteExists;

  static const _criticalChannelId = 'reminders_critical';
  static const _standardChannelId = 'reminders_standard';
  final ReminderRepository _remindersRepo;
  final TaskRepository _taskRepo;
  final FlutterLocalNotificationsPlugin _plugin;
  final Future<bool> Function()? _notificationsEnabled;
  final Future<bool> Function()? _exactAlarmsEnabled;
  final Future<bool> Function(int)? _noteExists;
  final issue = ValueNotifier<String?>(null);
  final _foregroundAlerts = StreamController<ReminderAlert>.broadcast();
  final _tapEvents = StreamController<NotificationTap>.broadcast();
  Future<void>? _initializing;
  Future<void> _tail = Future.value();
  bool _ready = false,
      _foregroundActive = false,
      _allowed = true,
      _disposed = false;
  DateTime? _foregroundSince;
  Timer? _foregroundTimer;
  bool get ready => _ready;
  Stream<ReminderAlert> get foregroundAlerts => _foregroundAlerts.stream;
  Stream<NotificationTap> get tapEvents => _tapEvents.stream;

  Future<void> init() {
    if (_ready) return Future.value();
    return _initializing ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      tzdata.initializeTimeZones();
      final initialized = await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      if (initialized == false) {
        throw StateError('Notification initialization unavailable');
      }
      await _ensureAndroidChannels();
      final details = await _plugin.getNotificationAppLaunchDetails();
      _ready = true;
      issue.value = null;
      if (details?.didNotificationLaunchApp == true &&
          details?.notificationResponse != null) {
        // Deliver after the host has subscribed and its navigator has mounted.
        Timer.run(() {
          if (!_disposed) {
            _handleNotificationResponse(details!.notificationResponse!);
          }
        });
      }
    } catch (_) {
      issue.value =
          'Notifications could not initialize. Retry in Notification Center.';
      rethrow;
    } finally {
      _initializing = null;
    }
  }

  Future<T> _serialized<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  /// Compatibility entry point; honors untilUtc if passed, otherwise reconciles all future intent.
  Future<void> reschedulePending(DateTime untilUtc) =>
      reconcile(untilUtc: untilUtc);

  Future<void> reconcile({DateTime? untilUtc}) => _serialized(() async {
    if (WorkspaceAccess.recoveryRequired.value || _disposed) return;
    try {
      await init();
      await _reconcile(untilUtc: untilUtc);
    } on WorkspaceRecoveryRequired {
      // Startup recovery owns the workspace; normal lifecycle retries afterwards.
    } catch (_) {
      issue.value =
          'Notification synchronization failed. Saved reminders will retry on resume.';
      rethrow;
    }
  });

  Future<bool> _isEligible(Reminder r) async {
    if (r.ownerType == 'task') {
      final task = await _taskRepo.getTask(r.ownerId);
      return task != null && !task.isCompleted;
    }
    if (r.ownerType == 'schedule') {
      return _remindersRepo.scheduleExists(r.ownerId);
    }
    if (r.ownerType == 'note') {
      if (_noteExists != null) return _noteExists(r.ownerId);
      final db = await AppDatabase.instance.db;
      return (await db.query(
        'notes',
        columns: ['id'],
        where: 'id = ? AND is_deleted = 0',
        whereArgs: [r.ownerId],
        limit: 1,
      )).isNotEmpty;
    }
    return false;
  }

  Future<void> _reconcile({DateTime? untilUtc}) async {
    // 1. Platform checks and pending list queried OUTSIDE global workspace lease (Fix P4-02).
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    _allowed =
        await (_notificationsEnabled?.call() ??
            android?.areNotificationsEnabled() ??
            Future.value(true)) ??
        false;
    final exact =
        await (_exactAlarmsEnabled?.call() ??
            android?.canScheduleExactNotifications() ??
            Future.value(false)) ??
        false;
    final pending = await _plugin.pendingNotificationRequests();

    // 2. Authoritative database snapshot & durable IDs under a SHORT workspace lease.
    final _IntentSnapshot snapshot = await WorkspaceAccess.run(() async {
      final rows = await _remindersRepo.all();
      final expected = <int, (Reminder, ReminderTone, String)>{};
      final reserved = <int>{...pending.map((p) => p.id)};
      final existingMappings = <int, int>{};
      for (final r in rows) {
        final n = int.tryParse(r.notificationId ?? '');
        if (n != null &&
            n > 0 &&
            n <= 2147483647 &&
            !existingMappings.containsKey(n) &&
            !pending.any(
              (request) =>
                  request.id == n && _parsePayload(request.payload) == null,
            )) {
          existingMappings[n] = r.id;
          reserved.add(n);
        }
      }
      final now = DateTime.now().toUtc();
      for (final r in rows) {
        if (r.status != kReminderScheduled) continue;
        if (!await _isEligible(r)) {
          await _remindersRepo.markStatus(r.id, kReminderCanceled);
          continue;
        }
        if (!r.fireAt.isAfter(now)) {
          // Past intent is consumed, not proof of Android delivery. No catch-up alerts.
          final foregroundDue =
              !_allowed &&
              _foregroundActive &&
              _foregroundSince != null &&
              !r.fireAt.isBefore(_foregroundSince!);
          if (!foregroundDue) {
            await _remindersRepo.markStatus(r.id, kReminderFired);
          }
          continue;
        }
        if (untilUtc != null && r.fireAt.isAfter(untilUtc)) {
          // P4-09: honor horizon contract if requested
          continue;
        }
        if (!_allowed) continue;
        int id = int.tryParse(r.notificationId ?? '') ?? 0;
        if (id <= 0 || existingMappings[id] != r.id) {
          id = r.id > 0 && r.id <= 2147483647 && !reserved.contains(r.id)
              ? r.id
              : 1;
          while (reserved.contains(id)) {
            id++;
          }
          if (id > 2147483647) {
            throw StateError('Notification identifiers exhausted');
          }
          reserved.add(id);
          existingMappings[id] = r.id;
          // Mapping is durable before the OS call; null/missing native registration retries.
          await _remindersRepo.setNotificationId(r.id, id.toString());
        }
        final task = r.ownerType == 'task'
            ? await _taskRepo.getTask(r.ownerId)
            : null;
        final tone = task?.priority == kPriorityHigh
            ? ReminderTone.critical
            : ReminderTone.standard;
        final payload =
            'v2:${r.id}:${r.ownerType}:${r.ownerId}:${r.fireAt.millisecondsSinceEpoch}:${exact ? 1 : 0}:${tone.name}';
        expected[id] = (r, tone, payload);
      }
      return _IntentSnapshot(expected: expected, rows: rows);
    });

    // 3. Platform I/O executed OUTSIDE global workspace lease (Fix P4-02).
    for (final request in pending) {
      if (_parsePayload(request.payload) == null) continue;
      if (snapshot.expected[request.id]?.$3 != request.payload) {
        await _plugin.cancel(request.id);
      }
    }
    for (final entry in snapshot.expected.entries) {
      final (r, tone, payload) = entry.value;
      if (pending.any((p) => p.id == entry.key && p.payload == payload)) {
        continue;
      }
      await _plugin.zonedSchedule(
        entry.key,
        r.ownerType == 'note'
            ? 'Note reminder'
            : (r.ownerType == 'schedule' ? 'Event reminder' : 'Reminder'),
        'A reminder is due. Open the app to view it.',
        tz.TZDateTime.from(r.fireAt, tz.UTC),
        _notificationDetails(tone),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
    final active = await _plugin.getActiveNotifications();

    // 4. Reacquire workspace lease briefly to verify current intent and clean up.
    final List<int> toCancel = await WorkspaceAccess.run(() async {
      final cancellations = <int>[];
      final currentRows = await _remindersRepo.all();
      final currentMap = {for (final r in currentRows) r.id: r};

      // If a task/reminder was canceled or completed while native I/O ran, cancel native registration:
      for (final entry in snapshot.expected.entries) {
        final current = currentMap[entry.value.$1.id];
        if (current == null ||
            current.status != kReminderScheduled ||
            current.ownerType != entry.value.$1.ownerType ||
            current.ownerId != entry.value.$1.ownerId ||
            !current.fireAt.isAtSameMomentAs(entry.value.$1.fireAt) ||
            current.notificationId != entry.key.toString() ||
            !await _isEligible(current)) {
          cancellations.add(entry.key);
        }
      }

      final retainedActiveIds = <int>{};
      for (final row in currentRows) {
        final id = int.tryParse(row.notificationId ?? '');
        if (id != null &&
            row.status != kReminderCanceled &&
            await _isEligible(row) &&
            active.any((a) => a.id == id)) {
          retainedActiveIds.add(id);
        }
      }
      for (final notification in active) {
        final id = notification.id;
        final owned =
            {
              _criticalChannelId,
              _standardChannelId,
            }.contains(notification.channelId) ||
            _parsePayload(notification.payload) != null;
        if (id != null &&
            owned &&
            !retainedActiveIds.contains(id) &&
            !snapshot.expected.containsKey(id)) {
          cancellations.add(id);
        }
      }
      final expectedReminderIds = snapshot.expected.values
          .map((entry) => entry.$1.id)
          .toSet();
      for (final r in currentRows) {
        if (expectedReminderIds.contains(r.id)) continue;
        final id = int.tryParse(r.notificationId ?? '');
        if (id == null || retainedActiveIds.contains(id)) continue;
        final unrelated = pending.any(
          (request) =>
              request.id == id && _parsePayload(request.payload) == null,
        );
        if (!snapshot.expected.containsKey(id) && !unrelated) {
          cancellations.add(id);
        }
        await _remindersRepo.setNotificationId(r.id, '');
      }
      return cancellations;
    });

    for (final id in toCancel) {
      await _plugin.cancel(id);
    }

    issue.value = !_allowed
        ? 'System notifications are disabled. Enable them here or in Android Settings; in-app reminders require the app to remain open.'
        : !exact
        ? 'Exact alarms are unavailable. Android may delay reminders using supported inexact scheduling.'
        : null;
  }

  Future<int> scheduleReminder(
    Reminder reminder, {
    String? title,
    String? body,
    ReminderTone tone = ReminderTone.standard,
  }) async {
    await reconcile();
    final row = (await _remindersRepo.all())
        .where((r) => r.id == reminder.id)
        .firstOrNull;
    return int.tryParse(row?.notificationId ?? '') ?? 0;
  }

  Future<void> cancelReminder(int notificationId) =>
      _serialized(() => _plugin.cancel(notificationId));

  /// Called only by an explicit reminder/Notification Center action, never startup.
  Future<void> requestNotificationPermission() async {
    await init();
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await reconcile();
  }

  Future<void> enterForeground() async {
    if (WorkspaceAccess.recoveryRequired.value || _disposed) return;
    _foregroundSince ??= DateTime.now().toUtc();
    _foregroundActive = true;
    try {
      await reconcile();
    } catch (_) {
      /* issue is displayed by the host */
    }
    if (_disposed || !_foregroundActive) return;
    _foregroundTimer ??= Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(checkDueReminders());
    });
  }

  Future<void> enterBackground() async {
    _foregroundActive = false;
    _foregroundSince = null;
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
    if (WorkspaceAccess.recoveryRequired.value || _disposed) return;
    try {
      await reconcile();
    } catch (_) {
      /* retry is driven by the next lifecycle entry */
    }
  }

  Future<void> checkDueReminders() async {
    if (!_foregroundActive ||
        _allowed ||
        WorkspaceAccess.recoveryRequired.value ||
        _disposed) {
      return;
    }
    try {
      await _serialized(
        () => WorkspaceAccess.run(() async {
          for (final r in await _remindersRepo.dueUntilUtc(
            DateTime.now().toUtc(),
          )) {
            final eligible = await _isEligible(r);
            await _remindersRepo.markStatus(
              r.id,
              eligible ? kReminderFired : kReminderCanceled,
            );
            if (eligible &&
                _foregroundActive &&
                !r.fireAt.isBefore(_foregroundSince!)) {
              _foregroundAlerts.add(
                ReminderAlert(
                  ownerType: r.ownerType,
                  ownerId: r.ownerId,
                  fireAt: r.fireAt,
                ),
              );
            }
          }
        }),
      );
    } catch (_) {
      issue.value = 'In-app reminders need retry. Reopen Notification Center.';
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final tap = _parsePayload(response.payload);
    if (tap != null && !_disposed) _tapEvents.add(tap);
  }

  NotificationTap? _parsePayload(String? payload) {
    final parts = payload?.split(':');
    if (parts == null) return null;
    final String type;
    final int? id;
    if (parts.length == 7 && parts[0] == 'v2') {
      type = parts[2];
      id = int.tryParse(parts[3]);
    } else if (parts.length == 2) {
      type = parts[0];
      id = int.tryParse(parts[1]);
    } else {
      return null;
    }
    if (!{'task', 'note', 'schedule'}.contains(type) || id == null || id <= 0) {
      return null;
    }
    return NotificationTap(ownerType: type, ownerId: id);
  }

  Future<bool> supportsNotificationSettingsDeepLinks() async =>
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >() !=
      null;
  void dispose() {
    _disposed = true;
    _foregroundTimer?.cancel();
    unawaited(
      Future.wait<void>([
        _tail,
        if (_initializing != null) _initializing!.catchError((Object _) {}),
      ]).then((_) async {
        await _foregroundAlerts.close();
        await _tapEvents.close();
        issue.dispose();
      }),
    );
  }

  NotificationDetails _notificationDetails(ReminderTone tone) {
    final isCritical = tone == ReminderTone.critical;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isCritical ? _criticalChannelId : _standardChannelId,
        isCritical ? 'Critical Reminders' : 'Standard Reminders',
        icon: 'ic_notification',
        importance: isCritical ? Importance.max : Importance.high,
        priority: Priority.high,
        playSound: isCritical,
        enableVibration: isCritical,
        category: isCritical ? AndroidNotificationCategory.alarm : null,
      ),
      iOS: DarwinNotificationDetails(presentSound: isCritical),
    );
  }

  Future<void> _ensureAndroidChannels() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _criticalChannelId,
        'Critical Reminders',
        description: 'Urgent reminders that need full attention.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _standardChannelId,
        'Standard Reminders',
        description: 'Silent reminders for standard tasks and notes.',
        importance: Importance.high,
        playSound: false,
        enableVibration: false,
      ),
    );
  }
}

class ReminderAlert {
  const ReminderAlert({
    required this.ownerType,
    required this.ownerId,
    required this.fireAt,
  });

  final String ownerType;
  final int ownerId;
  final DateTime fireAt;
}

class NotificationTap {
  const NotificationTap({required this.ownerType, required this.ownerId});

  final String ownerType;
  final int ownerId;
}

enum ReminderTone { critical, standard }

class _IntentSnapshot {
  const _IntentSnapshot({required this.expected, required this.rows});
  final Map<int, (Reminder, ReminderTone, String)> expected;
  final List<Reminder> rows;
}
