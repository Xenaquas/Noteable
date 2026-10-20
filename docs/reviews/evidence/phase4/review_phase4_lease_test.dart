import 'dart:async';
import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../test/phase4_notification_test.dart' show FakeNotifications;

/// Demonstrates the workspace lease held across native notification I/O.
class GatedFakeNotifications extends FakeNotifications {
  Completer<void>? pendingGate;
  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    if (pendingGate != null) await pendingGate!.future;
    return super.pendingNotificationRequests();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DEFECT P4-F08-3 (MEDIUM): reconciliation holds the global workspace '
      'lease while awaiting the notification plugin', () async {
    final dir = await Directory.systemTemp.createTemp('review-lease-');
    final db = AppDriftDatabase.inDirectory(dir.path);
    final tasks = TaskRepository(db);
    final reminders = ReminderRepository(db);
    final plugin = GatedFakeNotifications()..pendingGate = Completer<void>();
    final sync = NotificationSyncService(
      reminders,
      tasks,
      plugin: plugin,
      notificationsEnabled: () async => true,
      exactAlarmsEnabled: () async => false,
    );
    final id = await tasks.upsertTask(title: 'lease');
    unawaited(sync.reconcile());
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // All repository work is routed through WorkspaceAccess.
    // Platform I/O is now outside the lease, so getTask completes immediately without blocking.
    final taskWhileGated = await tasks.getTask(id).timeout(const Duration(milliseconds: 200));
    expect(taskWhileGated, isNotNull);

    plugin.pendingGate!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await tasks.getTask(id), isNotNull);
    sync.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });
}
