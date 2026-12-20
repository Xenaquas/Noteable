import 'dart:ui' as ui;

import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/search_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/home/widgets/tasks_workspace_components.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PrivacyFixture f;
  late AppDriftDatabase drift;
  late TaskRepository taskRepo;
  late ScheduleRepository scheduleRepo;

  Future<T> runDb<T>(Future<T> Function() action) async {
    final result = await TestWidgetsFlutterBinding.instance.runAsync(action);
    return result as T;
  }

  Future<int> insertTask({
    required String title,
    String? description,
    bool isCompleted = false,
    int priority = kPriorityMedium,
    DateTime? dueAt,
    int? noteId,
    List<String> subtasks = const [],
    Set<int> completedSubtasks = const {},
  }) => runDb(() async {
    final taskId = await taskRepo.upsertTask(
      title: title,
      description: description,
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
  });

  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    taskRepo = TaskRepository(drift);
    scheduleRepo = ScheduleRepository(drift);
  });

  tearDown(() async {
    WorkspaceAccess.resetForTest();
    await drift.close();
    await f.close();
  });

  Future<void> openHomeScreen(
    WidgetTester tester, {
    int initialTabIndex = 2,
  }) async {
    tester.view.physicalSize = const ui.Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    await tester.pumpWidget(
      f.app(
        HomeScreen(initialTabIndex: initialTabIndex),
        drift: drift,
        taskRepo: taskRepo,
        scheduleRepo: scheduleRepo,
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

  group('Task 05: Tasks Functional Workflow & Regression QA', () {
    testWidgets('1. Create task from radial FAB, populate fields, save and verify', (tester) async {
      await openHomeScreen(tester, initialTabIndex: 2);

      // Verify Tasks header
      expect(find.text('Tasks'), findsOneWidget);

      // Tap radial FAB toggle button
      final toggleFinder = find.byKey(const ValueKey('quick-create-menu-toggle'));
      expect(toggleFinder, findsOneWidget);
      await tester.tap(toggleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Tap 'Create task' action inside radial FAB
      final createTaskActionFinder = find.byKey(const ValueKey('quick-create-task'));
      expect(createTaskActionFinder, findsOneWidget);
      await tester.tap(createTaskActionFinder);
      await tester.pumpAndSettle();

      // Verify TaskEditorScreen opened
      expect(find.byType(TaskEditorScreen), findsOneWidget);
      expect(find.text('New Task'), findsOneWidget);

      // Enter Title
      final titleField = find.widgetWithText(TextField, 'Title');
      expect(titleField, findsOneWidget);
      await tester.enterText(titleField, 'QA Test Task Alpha');

      // Enter Description
      final descField = find.widgetWithText(TextField, 'Description');
      expect(descField, findsOneWidget);
      await tester.enterText(descField, 'Comprehensive QA task description');

      // Set Due Date preset (Tomorrow)
      final tomorrowChip = find.widgetWithText(ActionChip, 'Tomorrow');
      expect(tomorrowChip, findsOneWidget);
      await tester.tap(tomorrowChip);
      await tester.pumpAndSettle();

      // Expand More section to access Priority
      await tester.ensureVisible(find.text('More'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      // Set Priority (High)
      final highChip = find.widgetWithText(ChoiceChip, 'High');
      await tester.ensureVisible(highChip);
      await tester.tap(highChip);
      await tester.pumpAndSettle();

      // Save task
      final saveButton = find.byTooltip('Save task');
      expect(saveButton, findsOneWidget);
      await tester.tap(saveButton);
      await pumpUntil(tester, () => find.byType(TaskEditorScreen).evaluate().isEmpty);
      await tester.pumpAndSettle();

      // Verify task appears in Tasks Workspace under PENDING
      expect(find.text('QA Test Task Alpha'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('HIGH'), findsOneWidget);
      expect(find.textContaining('Due tomorrow'), findsOneWidget);
    });

    testWidgets('2. Reopen and edit task, verify field hydration and subtask progress', (tester) async {
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 14, 0);

      await insertTask(
        title: 'Hydration Test Task',
        description: 'Initial description content',
        priority: kPriorityHigh,
        dueAt: tomorrow,
        noteId: 1, // links to public note
        subtasks: ['Subtask 1', 'Subtask 2', 'Subtask 3'],
        completedSubtasks: {0}, // 1 of 3 completed
      );

      await openHomeScreen(tester);

      // Verify task card rendering
      expect(find.text('Hydration Test Task'), findsOneWidget);
      expect(find.text('HIGH'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);

      // Tap card to open editor
      await tester.ensureVisible(find.text('Hydration Test Task'));
      await tester.tap(find.text('Hydration Test Task'));
      await pumpUntil(tester, () => find.byType(TaskEditorScreen).evaluate().isNotEmpty);
      await tester.pumpAndSettle();

      // Verify hydration
      expect(
        find.descendant(
          of: find.byType(TaskEditorScreen),
          matching: find.text('Hydration Test Task'),
        ),
        findsOneWidget,
      );
      expect(find.text('Initial description content'), findsOneWidget);

      // Expand More section to view hydrated subtasks
      await tester.ensureVisible(find.text('More'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      expect(find.text('Subtask 1'), findsOneWidget);
      expect(find.text('Subtask 2'), findsOneWidget);
      expect(find.text('Subtask 3'), findsOneWidget);

      // Edit title
      final titleField = find.descendant(
        of: find.byType(TaskEditorScreen),
        matching: find.byType(TextField),
      ).first;
      await tester.enterText(titleField, 'Hydration Task Updated');

      // Save edits
      await tester.tap(find.byTooltip('Save task'));
      await pumpUntil(tester, () => find.byType(TaskEditorScreen).evaluate().isEmpty);
      await tester.pumpAndSettle();

      // Verify updated title and progress in workspace
      expect(find.text('Hydration Task Updated'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
    });

    testWidgets('3. Circular checkbox toggles completion, updates section tallies and supports Undo', (tester) async {
      await insertTask(title: 'Toggleable Task 1');
      await insertTask(title: 'Toggleable Task 2');

      await openHomeScreen(tester);

      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('2 tasks'), findsWidgets); // Header & Section

      // Find the circular checkbox for Task 1
      final cardFinder = find.ancestor(
        of: find.text('Toggleable Task 1'),
        matching: find.byType(TaskCardItem),
      );
      final checkboxFinder = find.descendant(
        of: cardFinder,
        matching: find.byType(TaskCheckbox),
      );

      // Tap checkbox to complete
      await tester.tap(checkboxFinder);
      await pumpUntil(tester, () => find.text('Task completed').evaluate().isNotEmpty);

      // Verify SnackBar with Undo appears
      expect(find.text('Task completed'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Verify section counts updated
      expect(find.text('COMPLETED'), findsOneWidget);
      expect(find.text('1 task'), findsWidgets);

      // Tap Undo
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(find.text('Undo'));
      await tester.tap(find.text('Undo'));

      final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
      await pumpUntil(
        tester,
        () => container.read(tasksVmProvider).allTasks.any((t) => t.title == 'Toggleable Task 1' && !t.isCompleted),
      );

      ScaffoldMessenger.of(tester.element(find.byType(HomeScreen))).hideCurrentSnackBar();
      await pumpUntil(tester, () => find.text('Toggleable Task 1').evaluate().isNotEmpty);

      // Restored to pending
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('2 tasks'), findsWidgets);
    });

    testWidgets('4. Filter chips partition tasks across All, Pending, Done, Priority', (tester) async {
      await insertTask(title: 'Pending Normal', isCompleted: false, priority: kPriorityMedium);
      await insertTask(title: 'Pending Urgent', isCompleted: false, priority: kPriorityHigh);
      await insertTask(title: 'Done Routine', isCompleted: true, priority: kPriorityLow);

      await openHomeScreen(tester);

      // All filter: shows all 3
      expect(find.text('Pending Normal'), findsOneWidget);
      expect(find.text('Pending Urgent'), findsOneWidget);
      expect(find.text('Done Routine'), findsOneWidget);

      // Pending filter
      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();
      expect(find.text('Pending Normal'), findsOneWidget);
      expect(find.text('Pending Urgent'), findsOneWidget);
      expect(find.text('Done Routine'), findsNothing);

      // Done filter
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Pending Normal'), findsNothing);
      expect(find.text('Pending Urgent'), findsNothing);
      expect(find.text('Done Routine'), findsOneWidget);

      // Priority filter
      await tester.ensureVisible(find.text('Priority'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Priority'));
      await tester.pumpAndSettle();
      expect(find.text('Pending Urgent'), findsOneWidget);
      expect(find.text('Pending Normal'), findsNothing);
      expect(find.text('Done Routine'), findsNothing);

      // Switch back to All
      await tester.ensureVisible(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Pending Normal'), findsOneWidget);
      expect(find.text('Pending Urgent'), findsOneWidget);
      expect(find.text('Done Routine'), findsOneWidget);
    });

    testWidgets('5. Data persistence across ViewModel / application restart', (tester) async {
      final now = DateTime.now();
      final taskId = await insertTask(
        title: 'Persistent Task Specimen',
        description: 'Must survive restart',
        priority: kPriorityHigh,
        dueAt: now.add(const Duration(days: 2)),
        subtasks: ['Persistent Step 1', 'Persistent Step 2'],
        completedSubtasks: {0},
      );

      // Verify in database directly
      final taskFromDb = await runDb(() => taskRepo.getTask(taskId));
      expect(taskFromDb, isNotNull);
      expect(taskFromDb!.title, 'Persistent Task Specimen');
      expect(taskFromDb.priority, kPriorityHigh);

      final subtasksFromDb = await runDb(() => taskRepo.subtasksFor(taskId));
      expect(subtasksFromDb.length, 2);
      expect(subtasksFromDb[0].isCompleted, isTrue);
      expect(subtasksFromDb[1].isCompleted, isFalse);

      // Open UI to verify fresh application boot renders persisted data
      await openHomeScreen(tester);

      expect(find.text('Persistent Task Specimen'), findsOneWidget);
      expect(find.text('HIGH'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('6. Task deletion via repository and ViewModel removes task cleanly', (tester) async {
      await insertTask(title: 'Task To Delete');

      await openHomeScreen(tester);
      expect(find.text('Task To Delete'), findsOneWidget);

      final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
      final task = container.read(tasksVmProvider).allTasks.firstWhere((t) => t.title == 'Task To Delete');

      // Trigger deletion via repository and reload view model
      await runDb(() => taskRepo.deleteTask(task.id));
      await runDb(() => container.read(tasksVmProvider).load());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await pumpUntil(tester, () => find.text('Task To Delete').evaluate().isEmpty);

      expect(find.text('Task To Delete'), findsNothing);
      expect(await runDb(() => taskRepo.getTask(task.id)), isNull);
    });

    testWidgets('7. Home Dashboard (Focus Today) synchronization with Tasks Workspace', (tester) async {
      final now = DateTime.now();
      final todayDue = DateTime(now.year, now.month, now.day, 15, 0);

      final taskId = await insertTask(
        title: 'Focus Today Synchronization Task',
        dueAt: todayDue,
      );

      // Open Home tab (initialTabIndex: 0)
      await openHomeScreen(tester, initialTabIndex: 0);

      // Verify task appears in Focus Today
      expect(find.text('Focus Today'), findsOneWidget);
      expect(find.text('Focus Today Synchronization Task'), findsOneWidget);

      // Toggle complete inside Focus Today via its toggle key
      final toggleKey = ValueKey('focus-toggle-$taskId');
      if (find.byKey(toggleKey).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(toggleKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        ScaffoldMessenger.of(tester.element(find.byType(HomeScreen))).hideCurrentSnackBar();
        await tester.pump();
      }

      // Switch to Tasks Tab via bottom navigation key
      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Focus Today Synchronization Task'), findsOneWidget);
    });

    testWidgets('8. Unified Search indexes and displays task records', (tester) async {
      await insertTask(
        title: 'Apollo Quantum Task',
        description: 'Searchable unique keyword inside description',
      );

      final searchVm = SearchViewModel(f.repo, taskRepo, scheduleRepo: scheduleRepo);

      await tester.pumpWidget(
        f.app(
          const SearchScreen(),
          drift: drift,
          taskRepo: taskRepo,
          scheduleRepo: scheduleRepo,
          searchVm: searchVm,
        ),
      );
      await pumpUntil(
        tester,
        () => find.byType(SearchScreen).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      // Enter search query
      final searchInput = find.byType(TextField);
      expect(searchInput, findsOneWidget);
      await tester.enterText(searchInput, 'Apollo Quantum');
      await pumpUntil(tester, () => searchVm.results.any((r) => r.type == SearchResultType.task));
      await tester.pumpAndSettle();

      // Verify task result rendered
      expect(find.text('Apollo Quantum Task'), findsOneWidget);

      // Filter by Tasks chip
      await tester.tap(find.widgetWithText(ChoiceChip, 'Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Apollo Quantum Task'), findsOneWidget);

      // Filter by Notes chip
      await tester.tap(find.widgetWithText(ChoiceChip, 'Notes'));
      await tester.pumpAndSettle();
      expect(find.text('Apollo Quantum Task'), findsNothing);
    });

    testWidgets('9. Schedule Tab displays tasks with due dates in daily agenda', (tester) async {
      final now = DateTime.now();
      final todayDue = DateTime(now.year, now.month, now.day, 11, 0);

      await insertTask(
        title: 'Schedule Agenda Task Item',
        dueAt: todayDue,
      );

      // Open Schedule Tab (initialTabIndex: 3)
      await openHomeScreen(tester, initialTabIndex: 3);

      // Schedule tab renders
      expect(find.byType(ScheduleTab), findsOneWidget);

      await pumpUntil(tester, () => find.text('Schedule Agenda Task Item').evaluate().isNotEmpty);

      // Agenda lists the task item
      expect(find.text('Schedule Agenda Task Item'), findsOneWidget);
    });

    testWidgets('10. Edge cases: Empty title validation and linked note privacy protection', (tester) async {
      // 10A: Empty title validation
      await openHomeScreen(tester);

      final toggleFinder = find.byKey(const ValueKey('quick-create-menu-toggle'));
      await tester.tap(toggleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byKey(const ValueKey('quick-create-task')));
      await tester.pumpAndSettle();

      // Try saving without entering title
      await tester.tap(find.byTooltip('Save task'));
      await tester.pump(const Duration(milliseconds: 100));

      // SnackBar shows 'Title required'
      expect(find.text('Title required'), findsOneWidget);
      expect(find.byType(TaskEditorScreen), findsOneWidget); // still on screen

      // 10B: Linked Note Privacy Protection
      // Note 2 in PrivacyFixture is locked (`is_locked: 1`)
      final summary = await runDb(() => f.repo.getNoteSummary(2));
      expect(summary, isNotNull);
      expect(summary!.isLocked, isTrue);
      expect(summary.title, 'Locked note'); // Obfuscated
      expect(summary.contentPlain, isEmpty); // Content stripped
    });
  });
}
