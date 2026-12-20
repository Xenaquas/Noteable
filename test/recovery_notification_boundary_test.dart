import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'notification lifecycle and reconciliation defer while recovery blocks the workspace',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'noteable-recovery-notification-',
      );
      final db = AppDriftDatabase.inDirectory(dir.path);
      final service = NotificationSyncService(
        ReminderRepository(db),
        TaskRepository(db),
      );
      try {
        WorkspaceAccess.recoveryRequired.value = true;
        await expectLater(
          service.reschedulePending(DateTime.utc(2030)),
          completes,
        );
        await expectLater(service.enterForeground(), completes);
        await expectLater(service.enterBackground(), completes);
        expect(
          await dir.list().toList(),
          isEmpty,
          reason:
              'A blocked lifecycle must not open databases or invoke native scheduling.',
        );
      } finally {
        WorkspaceAccess.recoveryRequired.value = false;
        await db.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
