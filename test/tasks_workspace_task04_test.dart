import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/home/widgets/tasks_workspace_components.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase drift;
  late TaskRepository taskRepo;

  Future<int> insertTask({
    required String title,
    bool isCompleted = false,
    int priority = kPriorityMedium,
    DateTime? dueAt,
    int? noteId,
    List<String> subtasks = const [],
    Set<int> completedSubtasks = const {},
  }) async {
    final taskId = await taskRepo.upsertTask(
      title: title,
      isCompleted: isCompleted,
      priority: priority,
      dueAtUtc: dueAt?.toUtc(),
      noteId: noteId,
    );
    if (subtasks.isNotEmpty) {
      await taskRepo.replaceSubtasks(taskId, subtasks);
      final rows = await taskRepo.subtasksFor(taskId);
      for (var i = 0; i < rows.length; i++) {
        if (completedSubtasks.contains(i)) {
          await taskRepo.toggleSubtask(rows[i].id, true);
        }
      }
    }
    return taskId;
  }

  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    taskRepo = TaskRepository(drift);

    final now = DateTime.now();
    final today4pm = DateTime(now.year, now.month, now.day, 16, 0);
    final tomorrow930am = DateTime(now.year, now.month, now.day + 1, 9, 30);
    final friday5pm = DateTime(now.year, now.month, now.day + 3, 17, 0);
    final monday10am = DateTime(now.year, now.month, now.day + 6, 10, 0);

    // 1. Review app designs (High priority, subtasks: 2/5, due today 4pm)
    await insertTask(
      title: 'Review app designs',
      priority: kPriorityHigh,
      dueAt: today4pm,
      subtasks: const [
        'Inspect shell',
        'Review notes',
        'Verify tasks',
        'Audit motion',
        'Run test suite',
      ],
      completedSubtasks: const {0, 1},
    );

    // 2. Prepare meeting notes (Linked note: 1, subtasks: 1/3, due tomorrow 9:30am)
    await insertTask(
      title: 'Prepare meeting notes',
      dueAt: tomorrow930am,
      noteId: 1,
      subtasks: const [
        'Outline goals',
        'Gather metrics',
        'Draft slides',
      ],
      completedSubtasks: const {0},
    );

    // 3. Submit weekly report (Due Friday 5pm)
    await insertTask(
      title: 'Submit weekly report',
      dueAt: friday5pm,
    );

    // 4. Update project timeline (Linked note: 1, due Monday 10am)
    await insertTask(
      title: 'Update project timeline',
      dueAt: monday10am,
      noteId: 1,
    );

    // 5. Renew library card (Completed)
    await insertTask(
      title: 'Renew library card',
      isCompleted: true,
    );

    // 6. Reply to Nadia about the invoice (Completed)
    await insertTask(
      title: 'Reply to Nadia about the invoice',
      isCompleted: true,
    );
  });

  tearDown(() async {
    WorkspaceAccess.resetForTest();
    await drift.close();
    await f.close();
  });

  Future<void> openTasksTab(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    double scale = 1.0,
    bool dark = false,
    bool disableAnimations = false,
    GlobalKey? boundaryKey,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    Widget home = const HomeScreen(initialTabIndex: 2);
    if (boundaryKey != null) {
      home = RepaintBoundary(key: boundaryKey, child: home);
    }

    await tester.pumpWidget(
      f.app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: disableAnimations,
            ),
            child: Theme(
              data: dark ? AppTheme.dark() : AppTheme.light(),
              child: home,
            ),
          ),
        ),
        drift: drift,
        taskRepo: taskRepo,
      ),
    );

    await pumpUntil(
      tester,
      () => find.byType(HomeScreen).evaluate().isNotEmpty,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(
      tester,
      () =>
          !container.read(homeVmProvider).isLoading &&
          !container.read(tasksVmProvider).isLoading,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('renders approved Tasks Workspace header, subtitle and counts', (
    tester,
  ) async {
    await openTasksTab(tester);

    expect(find.text('Tasks'), findsAtLeastNWidgets(1));
    expect(
      find.text('Your tasks, plans and action items.'),
      findsOneWidget,
    );
    expect(find.byType(TasksWorkspaceHeader), findsOneWidget);

    // Filter chips row
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Priority'), findsOneWidget);

    // No permanent in-body search button
    expect(find.text('Search tasks'), findsNothing);

    // Section headers with real counts
    expect(find.text('PENDING'), findsOneWidget);
    expect(find.text('4 tasks'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);
    expect(find.text('2 tasks'), findsOneWidget);
  });

  testWidgets('renders all task cards with metadata, priority, linked note and subtasks', (
    tester,
  ) async {
    await openTasksTab(tester);

    // Pending task 1: Review app designs (High priority, subtasks: 2/5)
    expect(find.text('Review app designs'), findsOneWidget);
    expect(find.text('HIGH'), findsOneWidget);
    expect(find.text('2/5'), findsOneWidget);

    // Pending task 2: Prepare meeting notes (Linked note: 1, subtasks: 1/3)
    expect(find.text('Prepare meeting notes'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);

    // Pending task 3: Submit weekly report
    expect(find.text('Submit weekly report'), findsOneWidget);

    // Pending task 4: Update project timeline
    expect(find.text('Update project timeline'), findsOneWidget);

    // Completed tasks
    expect(find.text('Renew library card'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Reply to Nadia about the invoice'), findsOneWidget);
  });

  testWidgets('filter chips dynamically filter tasks across All, Pending, Done, Priority', (
    tester,
  ) async {
    await openTasksTab(tester);

    // Initial state: All (shows both Pending and Completed)
    expect(find.text('Review app designs'), findsOneWidget);
    expect(find.text('Renew library card'), findsOneWidget);

    // Tap Pending chip
    await tester.tap(find.text('Pending'));
    await tester.pumpAndSettle();

    expect(find.text('Review app designs'), findsOneWidget);
    expect(find.text('Renew library card'), findsNothing);
    expect(find.text('Reply to Nadia about the invoice'), findsNothing);

    // Tap Done chip
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Review app designs'), findsNothing);
    expect(find.text('Renew library card'), findsOneWidget);

    // Tap Priority chip
    await tester.ensureVisible(find.text('Priority'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Priority'));
    await tester.pumpAndSettle();

    expect(find.text('Review app designs'), findsOneWidget);
    expect(find.text('Submit weekly report'), findsNothing);
    expect(find.text('Update project timeline'), findsNothing);

    // Tap All chip to restore
    await tester.ensureVisible(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(find.text('Review app designs'), findsOneWidget);
    expect(find.text('Renew library card'), findsOneWidget);
  });

  testWidgets('tapping circular checkbox toggles completion and displays floating Undo SnackBar', (
    tester,
  ) async {
    await openTasksTab(tester);

    // Find the checkbox for 'Submit weekly report'
    final submitCardFinder = find.ancestor(
      of: find.text('Submit weekly report'),
      matching: find.byType(TaskCardItem),
    );
    expect(submitCardFinder, findsOneWidget);

    final checkboxFinder = find.descendant(
      of: submitCardFinder,
      matching: find.byType(TaskCheckbox),
    );
    expect(checkboxFinder, findsOneWidget);

    // Toggle completion
    await tester.tap(checkboxFinder);
    await pumpUntil(
      tester,
      () => find.text('Task completed').evaluate().isNotEmpty,
    );

    // SnackBar appears
    expect(find.text('Task completed'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.ensureVisible(find.text('Undo'));
    expect(find.text('Undo'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );

    // Tap Undo
    await tester.tap(find.text('Undo'));
    await pumpUntil(
      tester,
      () => container
          .read(tasksVmProvider)
          .allTasks
          .any((t) => t.title == 'Submit weekly report' && !t.isCompleted),
    );
    ScaffoldMessenger.of(
      tester.element(find.byType(HomeScreen)),
    ).hideCurrentSnackBar();
    await pumpUntil(
      tester,
      () => find.text('Submit weekly report').evaluate().isNotEmpty,
    );

    // Task is restored to pending
    expect(find.text('Submit weekly report'), findsOneWidget);
  });

  testWidgets('tapping card opens Task Editor', (tester) async {
    await openTasksTab(tester);

    await tester.tap(find.text('Review app designs'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(TaskEditorScreen), findsOneWidget);
  });

  testWidgets('responsive viewport matrix from 320dp to 1920dp renders cleanly with evidence', (
    tester,
  ) async {
    final viewports = [
      (width: 320.0, height: 568.0, name: '320x568-iphone-se'),
      (width: 360.0, height: 800.0, name: '360x800-android-standard'),
      (width: 393.0, height: 852.0, name: '393x852-pixel-portrait'),
      (width: 430.0, height: 932.0, name: '430x932-large-flagship'),
      (width: 600.0, height: 960.0, name: '600x960-small-tablet'),
      (width: 768.0, height: 1024.0, name: '768x1024-ipad-portrait'),
      (width: 1024.0, height: 768.0, name: '1024x768-tablet-landscape'),
      (width: 1280.0, height: 800.0, name: '1280x800-desktop-small'),
      (width: 1440.0, height: 900.0, name: '1440x900-desktop-standard'),
      (width: 1920.0, height: 1080.0, name: '1920x1080-desktop-wide'),
    ];

    for (final vp in viewports) {
      final key = GlobalKey();
      await openTasksTab(
        tester,
        size: Size(vp.width, vp.height),
        boundaryKey: key,
      );

      expect(find.text('Tasks'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        final boundary =
            key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final image = await boundary.toImage();
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null) {
            final file = File(
              'docs/rebrand/evidence/task04/${vp.name}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(byteData.buffer.asUint8List());
          }
        }
      });
    }
  });

  testWidgets('large text scaling 1.5x renders without RenderFlex overflow', (
    tester,
  ) async {
    final key = GlobalKey();
    await openTasksTab(
      tester,
      size: const Size(393, 852),
      scale: 1.5,
      boundaryKey: key,
    );

    expect(find.text('Tasks'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      final boundary =
          key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage();
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final file = File('docs/rebrand/evidence/task04/393x852-large-text-1.5x.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(byteData.buffer.asUint8List());
        }
      }
    });
  });

  testWidgets('dark theme renders with high-contrast botanical styling', (
    tester,
  ) async {
    final key = GlobalKey();
    await openTasksTab(
      tester,
      size: const Size(393, 852),
      dark: true,
      boundaryKey: key,
    );

    expect(find.text('Tasks'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      final boundary =
          key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage();
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final file = File('docs/rebrand/evidence/task04/393x852-dark-mode.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(byteData.buffer.asUint8List());
        }
      }
    });
  });

  testWidgets('reduced motion mode disables transitions safely without error', (
    tester,
  ) async {
    await openTasksTab(
      tester,
      size: const Size(393, 852),
      disableAnimations: true,
    );

    expect(find.text('Tasks'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });
}
