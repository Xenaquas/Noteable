import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

/// Phase 2 regression: a reminder owned by a locked note must not break the
/// Schedule tab and must not disclose private note content. Display paths may
/// only use redacted note summaries; fail-closed readers throw and must not be
/// used for optional presentation data.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  final localDay = DateTime(2026, 10, 23, 10);
  late AppDriftDatabase drift;
  late TaskRepository tasks;
  late ScheduleRepository schedules;
  late ReminderRepository reminders;

  setUpAll(() async {
    await fixture.open();
    drift = AppDriftDatabase();
    tasks = TaskRepository(drift);
    schedules = ScheduleRepository(drift);
    reminders = ReminderRepository(drift);
    await reminders.insert(
      ownerType: 'note',
      ownerId: 2,
      fireAtUtc: localDay.toUtc(),
    );
  });

  tearDownAll(() async {
    await drift.close();
    await fixture.close();
  });

  testWidgets(
    'locked-note reminder loads the Schedule without private disclosure',
    (tester) async {
      tester.view.physicalSize = const Size(480, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        fixture.app(
          Scaffold(body: ScheduleTab(initialDay: localDay)),
          drift: drift,
          taskRepo: tasks,
          scheduleRepo: schedules,
          reminderRepo: reminders,
        ),
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }

      expect(find.text('PRIVATE TITLE'), findsNothing);
      expect(find.textContaining('PRIVATE BODY'), findsNothing);
      expect(find.text('PRIVATE FILE'), findsNothing);
      // The redacted placeholder is allowed to indicate a locked reminder.
      expect(find.text('Reminders (1)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
