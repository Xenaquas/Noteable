import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:digital_memory/presentation/views/settings/notification_center_screen.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase drift;
  setUpAll(() async {
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
  });
  tearDownAll(() async {
    await drift.close();
    await f.close();
  });
  for (final size in [
    const Size(320, 568), // Compact phone
    const Size(393, 852), // Modern standard phone
    const Size(568, 320), // Compact landscape
    const Size(800, 1280), // Tablet portrait
    const Size(1280, 800), // Tablet landscape
  ]) {
    for (final scale in [1.8, 2.0]) {
      for (final page in [
        'notes', 'tasks', 'schedule', 'editor', 'preview',
        'task editor expanded', 'notification center',
      ]) {
        testWidgets(
          '$page fits ${size.width}x${size.height} with ${scale}x enlarged text',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final errors = <String>[];
            final previous = FlutterError.onError;
            FlutterError.onError = (details) {
              errors.add(details.toString());
              previous?.call(details);
            };
            addTearDown(() => FlutterError.onError = previous);
            final notifications = page == 'notification center'
                ? (NotificationSyncService(
                    ReminderRepository(drift), TaskRepository(drift),
                  )..issue.value =
                    'System notifications are disabled. Enable them here or in Android Settings; '
                    'in-app reminders require the app to remain open. Exact alarms are unavailable, '
                    'so Android may delay reminders using supported inexact scheduling.')
                : null;
            if (notifications != null) addTearDown(notifications.dispose);
            final Widget child = switch (page) {
              'notes' => const HomeScreen(initialTabIndex: 1),
              'tasks' => const HomeScreen(initialTabIndex: 2),
              'schedule' => const HomeScreen(initialTabIndex: 3),
              'editor' => const NoteEditorScreen(noteId: 1),
              'task editor expanded' => const TaskEditorScreen(),
              'notification center' => const NotificationCenterScreen(),
              _ => const NotePreviewScreen(noteId: 1),
            };
            final content = Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                ),
                child: child,
              ),
            );
          await tester.pumpWidget(
            f.app(
              notifications == null
                  ? content
                  : ProviderScope(
                      overrides: [
                        notificationSyncServiceProvider.overrideWithValue(notifications),
                      ],
                      child: content,
                    ),
              drift: drift,
            ),
          );
          for (var i = 0; i < 15; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
          }
          if (page == 'task editor expanded') {
            FocusManager.instance.primaryFocus?.unfocus();
            tester.testTextInput.hide();
            await tester.ensureVisible(find.text('More'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('More'));
            await tester.pumpAndSettle();
            expect(find.text('Add subtask'), findsOneWidget);
            await tester.ensureVisible(find.text('Add subtask'));
            await tester.pumpAndSettle();
          }
          if (page == 'notification center') {
            for (var k = 0;
                k < 100 &&
                    find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
                k++) {
              await tester.pump(const Duration(milliseconds: 50));
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)),
              );
            }
            expect(find.byType(CircularProgressIndicator), findsNothing);
            expect(find.textContaining('System notifications are disabled.'),
                findsOneWidget);
            await tester.ensureVisible(find.text('Retry synchronization'));
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump();
            expect(find.text('Enable notifications'), findsOneWidget);
            expect(
              tester
                  .getSize(find.widgetWithText(TextButton, 'Enable notifications'))
                  .height,
              greaterThanOrEqualTo(48),
            );
            expect(
              tester
                  .getSize(find.widgetWithText(TextButton, 'Retry synchronization'))
                  .height,
              greaterThanOrEqualTo(48),
            );
            await tester.scrollUntilVisible(
              find.text('No scheduled reminders.'),
              160,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text('Upcoming reminders'), findsOneWidget);
            expect(find.text('No scheduled reminders.'), findsOneWidget);
          }
          expect(tester.takeException(), isNull, reason: errors.join('\n'));
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
}
