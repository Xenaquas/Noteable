import 'dart:async';
import 'dart:io';

import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only explicitly selected editor hydration is delayed; save-internal reads
/// and all new-task reads use the real repository.
class _HydrationRepository extends TaskRepository {
  _HydrationRepository(super.db);
  int? hydrateTaskId;
  Completer<List<TaskSubtask>>? hydration;
  var reads = 0;

  @override
  Future<List<TaskSubtask>> subtasksFor(int taskId) {
    reads++;
    if (taskId == hydrateTaskId && hydration == null) {
      // Create the future where the editor awaits it, including its error zone.
      hydration = Completer<List<TaskSubtask>>();
      return hydration!.future;
    }
    return super.subtasksFor(taskId);
  }
}

/// Controls the editor's save boundary while retaining real SQLite writes.
/// Notification delivery is outside these widget tests.
class _EditorViewModel extends TasksViewModel {
  _EditorViewModel(this.repository, ReminderRepository reminders)
    : super(
        repository,
        reminders,
        NotificationSyncService(reminders, repository),
      );

  final TaskRepository repository;
  Completer<void>? saveGate;
  var failSave = false;
  var saves = 0;
  String? warningToReturn;

  @override
  Future<int> saveTask({
    int? id,
    required String title,
    String? description,
    DateTime? dueAt,
    DateTime? reminderAt,
    int priority = kPriorityMedium,
    int? noteId,
    List<SubtaskEdit>? subtasks,
    bool isCompleted = false,
    int? sortIndex,
    DateTime? expectedUpdatedAt,
    bool? expectedCompleted,
  }) async {
    saves++;
    if (saveGate != null) await saveGate!.future;
    if (failSave) throw StateError('Injected persistence failure');
    final savedId = await repository.saveTask(
      TasksCompanion(
        id: id == null ? const Value.absent() : Value(id),
        title: Value(title.trim()),
        description: Value(description),
        dueAt: Value(dueAt?.toUtc()),
        reminderAt: Value(reminderAt?.toUtc()),
        priority: Value(priority),
        noteId: Value(noteId),
        isCompleted: Value(isCompleted),
        sortIndex: sortIndex == null ? const Value.absent() : Value(sortIndex),
      ),
      subtasks: subtasks,
      expectedUpdatedAt: expectedUpdatedAt,
      expectedCompleted: expectedCompleted,
    );
    synchronizationWarning = warningToReturn;
    return savedId;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDriftDatabase database;
  late TaskRepository persisted;
  late _HydrationRepository repository;
  late _EditorViewModel viewModel;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('noteable-editor-test-');
    database = AppDriftDatabase.inDirectory(directory.path);
    persisted = TaskRepository(database);
    repository = _HydrationRepository(database);
    viewModel = _EditorViewModel(repository, ReminderRepository(database));
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  Future<(Task, List<TaskSubtask>)> existingTask() async {
    final id = await persisted.upsertTask(title: 'Original parent');
    final subId = await persisted.addSubtask(
      taskId: id,
      title: 'Original child',
    );
    await persisted.toggleSubtask(subId, true);
    return ((await persisted.getTask(id))!, await persisted.subtasksFor(id));
  }

  Future<void> openEditor(WidgetTester tester, {Task? task}) async {
    repository.hydrateTaskId = task?.id;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          taskRepoProvider.overrideWithValue(repository),
          tasksVmProvider.overrideWith((ref) => viewModel),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TaskEditorScreen(task: task),
                  ),
                ),
                child: const Text('Open editor'),
              ),
            ),
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    if (task != null) expect(repository.reads, 1);
  }

  Finder saveAction() => find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == 'Save task',
  );

  IconButton saveButton(WidgetTester tester) =>
      tester.widget<IconButton>(saveAction());

  Future<void> completeHydration(
    WidgetTester tester,
    List<TaskSubtask> children, {
    bool fail = false,
  }) async {
    // Hydration is pure fixture data. Keep its completion/error in the editor's
    // widget zone; SQLite saves below separately drain real isolate work.
    expect(repository.hydration, isNotNull);
    if (fail) {
      repository.hydration!.completeError(StateError('Injected read failure'));
    } else {
      repository.hydration!.complete(children);
    }
    await _pumpUntil(
      tester,
      () => fail
          ? find
                .text(
                  'Subtasks could not load. Reopen this task before saving.',
                )
                .evaluate()
                .isNotEmpty
          : saveButton(tester).onPressed != null,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Save waits for hydration and retains loaded child identity', (
    tester,
  ) async {
    final (task, children) = (await tester.runAsync(existingTask))!;
    await openEditor(tester, task: task);
    expect(saveButton(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'Edited during load');
    await tester.tap(saveAction());
    expect(viewModel.saves, 0);

    await completeHydration(tester, children);
    expect(saveButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Original child'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await tester.tap(saveAction());
    await _pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    final saved = (await tester.runAsync(
      () => persisted.subtasksFor(task.id),
    ))!;
    expect(saved.single.id, children.single.id);
    expect(saved.single.isCompleted, isTrue);
    expect(saved.single.createdAt, children.single.createdAt);
    expect(
      (await tester.runAsync(() => persisted.getTask(task.id)))!.title,
      'Edited during load',
    );
    expect(viewModel.saves, 1);
  });

  testWidgets('failed hydration prevents Save from erasing existing children', (
    tester,
  ) async {
    final (task, children) = (await tester.runAsync(existingTask))!;
    await openEditor(tester, task: task);
    await completeHydration(tester, children, fail: true);
    expect(
      find.text('Subtasks could not load. Reopen this task before saving.'),
      findsOneWidget,
    );
    expect(saveButton(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'Unsaved edit');
    await tester.tap(saveAction());
    await tester.pump();
    expect(viewModel.saves, 0);
    expect(
      await tester.runAsync(() => persisted.subtasksFor(task.id)),
      children,
    );
    expect(
      (await tester.runAsync(() => persisted.getTask(task.id)))!.title,
      'Original parent',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('repeated Save while pending inserts one new task', (
    tester,
  ) async {
    viewModel.saveGate = Completer<void>();
    await openEditor(tester);
    await tester.enterText(find.byType(TextField).first, 'Only one task');
    // No intervening frame: the second tap still sees the old callback.
    await tester.tap(saveAction());
    await tester.tap(saveAction());
    await tester.pump();
    expect(viewModel.saves, 1);
    expect(saveButton(tester).onPressed, isNull);
    viewModel.saveGate!.complete();
    await _pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    final tasks = (await tester.runAsync(persisted.allTasks))!;
    expect(tasks, hasLength(1));
    expect(tasks.single.title, 'Only one task');
  });

  testWidgets('failed persistence retains draft edits and retry saves once', (
    tester,
  ) async {
    final (task, children) = (await tester.runAsync(existingTask))!;
    await openEditor(tester, task: task);
    await completeHydration(tester, children);
    await tester.enterText(find.byType(TextField).first, 'Retained title');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Retained description',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    final childKey = tester.widget<Dismissible>(find.byType(Dismissible)).key;
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox).hitTestable(), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await tester.tap(find.byType(Checkbox).hitTestable());
    await tester.pumpAndSettle();
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox)).value,
      isFalse,
      reason:
          'Draft completion must change before testing failed-save retention',
    );
    expect(tester.widget<Dismissible>(find.byType(Dismissible)).key, childKey);
    viewModel.failSave = true;
    await tester.tap(saveAction());
    await tester.pumpAndSettle();
    expect(
      find.text('Task could not be saved. Your edits are retained.'),
      findsOneWidget,
    );
    expect(find.byType(TaskEditorScreen), findsOneWidget);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields[0].controller!.text, 'Retained title');
    expect(fields[1].controller!.text, 'Retained description');
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    expect(saveButton(tester).onPressed, isNotNull);
    expect(
      await tester.runAsync(() => persisted.subtasksFor(task.id)),
      children,
    );

    viewModel.failSave = false;
    await tester.tap(saveAction());
    await _pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    final saved = (await tester.runAsync(() => persisted.getTask(task.id)))!;
    expect(saved.title, 'Retained title');
    expect(saved.description, 'Retained description');
    final savedChildren = (await tester.runAsync(
      () => persisted.subtasksFor(task.id),
    ))!;
    expect(savedChildren.single.id, children.single.id);
    expect(savedChildren.single.isCompleted, isFalse);
    expect((await tester.runAsync(persisted.allTasks))!, hasLength(1));
    expect(viewModel.saves, 2);
  });

  testWidgets('inexact alarm notice appears only in a task reminder workflow', (
    tester,
  ) async {
    const warning =
        'Exact alarms are unavailable. Android may delay reminders using supported inexact scheduling.';

    await openEditor(tester);
    await tester.enterText(find.byType(TextField).first, 'Task without reminder');
    viewModel.warningToReturn = warning;
    await tester.tap(saveAction());
    await _pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    expect(find.text(warning), findsNothing);

    await openEditor(tester);
    await tester.enterText(find.byType(TextField).first, 'Task with reminder');
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    final reminderTomorrow =
        find.widgetWithText(ActionChip, 'Tomorrow').last;
    await tester.ensureVisible(reminderTomorrow);
    await tester.tap(reminderTomorrow);
    await tester.pump();
    await tester.tap(saveAction());
    await _pumpUntil(
      tester,
      () =>
          find.text(warning).evaluate().isNotEmpty &&
          find.byType(TaskEditorScreen).evaluate().isEmpty,
    );

    expect(find.byType(TaskEditorScreen), findsNothing);
    expect(find.text(warning), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (ready()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  fail('Editor did not reach the expected hydration/save state');
}
