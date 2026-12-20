import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:digital_memory/presentation/widgets/privacy_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _QuietSync extends NotificationSyncService {
  _QuietSync(super.reminders, super.tasks);
  @override
  Future<void> reschedulePending(DateTime untilUtc) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase drift;
  late TaskRepository taskRepo;
  late ReminderRepository reminderRepo;
  late _QuietSync quietSync;

  Widget buildApp(Widget home) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(f.prefs),
      noteAuthorizationProvider.overrideWithValue(f.authorization),
      noteRepoProvider.overrideWithValue(f.repo),
      lockServiceProvider.overrideWithValue(f.lock),
      driftDbProvider.overrideWithValue(drift),
      taskRepoProvider.overrideWithValue(taskRepo),
      reminderRepoProvider.overrideWithValue(reminderRepo),
      notificationSyncServiceProvider.overrideWithValue(quietSync),
    ],
    child: MaterialApp(
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      builder: (_, child) => PrivacyHost(child: child!),
      home: home,
    ),
  );

  setUp(() async {
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    await drift.customSelect('SELECT 1').get();
    taskRepo = TaskRepository(drift);
    reminderRepo = ReminderRepository(drift);
    quietSync = _QuietSync(reminderRepo, taskRepo);
  });

  tearDown(() async {
    await drift.close();
    await f.close();
  });

  testWidgets(
    'NoteEditorScreen sparse top bar, inline save status pill (Defect #5), and single AnimatedSwitcher bottom bar',
    (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
      await tester.pumpWidget(buildApp(const NoteEditorScreen(noteId: 1)));
      await pumpUntil(
        tester,
        () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => find.text('Loading attachments...').evaluate().isEmpty,
      );

      // Sparse top bar actions
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Pin note'), findsOneWidget);
      expect(find.byTooltip('Lock'), findsOneWidget);
      expect(find.byTooltip('Convert to task'), findsOneWidget);
      expect(find.byTooltip('Note options'), findsOneWidget);

      // Main mode bottom bar
      expect(find.byTooltip('Insert'), findsOneWidget);
      expect(find.byTooltip('Undo'), findsOneWidget);
      expect(find.byTooltip('Redo'), findsOneWidget);
      expect(find.byTooltip('Format'), findsOneWidget);
      expect(find.byTooltip('Dismiss keyboard'), findsOneWidget);
      expect(find.byTooltip('Bold'), findsNothing);

      // Edit title -> inline Save Status Pill shows Unsaved, then autosave -> Saved without SnackBar covering Add
      await tester.enterText(find.byType(TextField).first, 'UPDATED TITLE');
      await tester.pump();
      expect(find.text('Unsaved'), findsOneWidget);

      await tester.tap(find.byTooltip('Format'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Formatting mode active; main mode outgoing controls are excluded
      expect(find.byTooltip('Back to main toolbar'), findsOneWidget);
      expect(find.byTooltip('Bold'), findsOneWidget);
      expect(find.byTooltip('Italic'), findsOneWidget);
      expect(find.byTooltip('Underline'), findsOneWidget);
      expect(find.byTooltip('List'), findsOneWidget);
      expect(find.byTooltip('Checklist'), findsOneWidget);
      expect(find.byTooltip('Link'), findsOneWidget);
      expect(find.byTooltip('Insert'), findsNothing);

      await tester.tap(find.byTooltip('Back to main toolbar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byTooltip('Insert'), findsOneWidget);
      expect(find.byTooltip('Bold'), findsNothing);

      // Verify no 'Saved' SnackBar obstructs the attachment Add button
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Add'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      f.authorization.relock();
    },
  );

  testWidgets(
    'NoteEditorScreen tonal [+] and [More] sheets expose all expected actions',
    (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
      await tester.pumpWidget(buildApp(const NoteEditorScreen(noteId: 1)));
      await pumpUntil(
        tester,
        () => find.text('UPDATED TITLE').evaluate().isNotEmpty ||
            find.text('PUBLIC TITLE').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => find.text('Loading attachments...').evaluate().isEmpty,
      );

      await tester.tap(find.byTooltip('Insert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.widgetWithText(ListTile, 'Files'), findsOneWidget);
      expect(
        find.widgetWithText(ListTile, 'Photo from gallery'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ListTile, 'Video from gallery'),
        findsOneWidget,
      );
      expect(find.widgetWithText(ListTile, 'Capture photo'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Checklist'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Link'), findsOneWidget);
      await tester.tap(find.byTooltip('Close insert sheet'));
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.widgetWithText(ListTile, 'Change category'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Share'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Export PDF'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Reminder'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Delete'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Close note options'));
      await tester.tap(find.byTooltip('Close note options'));
      await tester.pump(const Duration(milliseconds: 350));

      await tester.pumpWidget(const SizedBox());
      f.authorization.relock();
    },
  );

  testWidgets(
    '1-Tap Convert to Task creates exactly one linked task on double-tap and opens TaskEditorScreen via Edit',
    (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
      await tester.pumpWidget(buildApp(const NoteEditorScreen(noteId: 1)));
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => find.text('Loading attachments...').evaluate().isEmpty,
      );

      await tester.enterText(find.byType(TextField).first, 'Plan Sprint Demo');
      await tester.pump();

      // Rapid double-tap guard
      final convertBtn = find.byTooltip('Convert to task');
      await tester.tap(convertBtn);
      await tester.tap(convertBtn);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byType(SnackBar).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Converted to task'), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      final tasks = await tester.runAsync(() => taskRepo.allTasks()) ?? [];
      final linked = tasks.where((t) => t.noteId == 1).toList();
      expect(linked.length, 1);
      expect(linked.first.title, 'Plan Sprint Demo');

      await tester.tap(find.text('Edit'));
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
      );
      expect(find.byType(TaskEditorScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'NotePreviewScreen has matching sparse top bar and tonal More sheet',
    (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
      await tester.pumpWidget(buildApp(const NotePreviewScreen(noteId: 1)));
      await pumpUntil(
        tester,
        () => find.byTooltip('Edit note').evaluate().isNotEmpty,
      );

      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Pin note'), findsOneWidget);
      expect(find.byTooltip('Lock'), findsOneWidget);
      expect(find.byTooltip('Convert to task'), findsOneWidget);
      expect(find.byTooltip('Note options'), findsOneWidget);

      await tester.tap(find.byTooltip('Note options'));
      await pumpUntil(
        tester,
        () => find.widgetWithText(ListTile, 'Edit').evaluate().isNotEmpty,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.widgetWithText(ListTile, 'Edit'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Share'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Export PDF'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Reminder'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Delete'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await pumpUntil(
        tester,
        () => find.widgetWithText(ListTile, 'Edit').evaluate().isEmpty,
      );

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Locked note disables 1-Tap Convert to Task and never leaks private content',
    (tester) async {
      for (final op in [
        NoteOperation.read,
        NoteOperation.edit,
        NoteOperation.attachment,
      ]) {
        await f.authorization.authorize(
          noteIds: [2],
          operation: op,
          authenticate: () async => true,
        );
      }
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
      await tester.pumpWidget(buildApp(const NoteEditorScreen(noteId: 2)));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('PRIVATE TITLE').evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(find.text('PRIVATE TITLE'), findsOneWidget);

      final btnFinder = find.ancestor(
        of: find.byIcon(Icons.add_task_outlined),
        matching: find.byType(IconButton),
      );
      expect(
        find.byTooltip('Locked notes cannot be converted to tasks'),
        findsOneWidget,
      );
      expect(btnFinder, findsOneWidget);
      final btn = tester.widget<IconButton>(btnFinder);
      expect(btn.onPressed, isNull);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NoteEditorScreen)),
      );
      expect(container.read(tasksVmProvider).tasks.where((t) => t.noteId == 2), isEmpty);

      await tester.pumpWidget(const SizedBox());
      f.authorization.relock();
    },
  );
}
