import 'package:flutter_test/flutter_test.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:drift/drift.dart' show Value;
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'support/phase1_fixtures.dart';

class _RefreshFailureRepo extends TaskRepository {
  _RefreshFailureRepo(super.db);
  @override
  Future<List<Task>> allTasks() =>
      Future.error(StateError('injected refresh error'));
}

class _QuietSync extends NotificationSyncService {
  _QuietSync(super.reminders, super.tasks);
  @override
  Future<void> reschedulePending(DateTime untilUtc) async {}
}

class _InexactAlarmSync extends NotificationSyncService {
  _InexactAlarmSync(super.reminders, super.tasks);
  @override
  Future<void> reschedulePending(DateTime untilUtc) async {
    issue.value =
        'Exact alarms are unavailable. Android may delay reminders using supported inexact scheduling.';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Phase1Fixture f;
  setUp(() async {
    f = Phase1Fixture();
    await f.open();
  });
  tearDown(() async {
    await f.close();
  });
  test(
    'parent subtask resubmission preserves identity and completion',
    () async {
      final id = await f.addTask(subtasks: ['A', 'B'], completedSubtasks: {0});
      final before = await f.tasks.subtasksFor(id);
      await f.tasks.replaceSubtasks(id, ['A', 'B']);
      final after = await f.tasks.subtasksFor(id);
      expect(after.map((s) => s.id), before.map((s) => s.id));
      expect(after.first.isCompleted, isTrue);
    },
  );
  test('completion atomically deactivates all task reminders', () async {
    final id = await f.addTask(reminderAt: DateTime.utc(2030));
    await f.reminders.insert(
      ownerType: 'task',
      ownerId: id,
      fireAtUtc: DateTime.utc(2031),
    );
    await f.tasks.toggleComplete(id, true);
    expect(
      (await f.reminders.forOwner(
        ownerType: 'task',
        ownerId: id,
      )).every((r) => r.status == kReminderCanceled),
      isTrue,
    );
  });
  test('completion undo restores the captured pre-toggle state', () async {
    final id = await f.addTask(title: 'undo target');
    final viewModel = TasksViewModel(
      f.tasks,
      f.reminders,
      _QuietSync(f.reminders, f.tasks),
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    final task = viewModel.allTasks.single;
    final wasCompleted = task.isCompleted;

    await viewModel.toggleComplete(task);
    expect((await f.tasks.getTask(id))!.isCompleted, isTrue);

    await viewModel.setComplete(task.id, wasCompleted);
    expect((await f.tasks.getTask(id))!.isCompleted, isFalse);
  });
  test(
    'rename reorder add and explicit empty preserve persisted fields',
    () async {
      final id = await f.addTask(subtasks: ['A', 'B'], completedSubtasks: {0});
      final before = await f.tasks.subtasksFor(id);
      await f.tasks.saveTask(
        TasksCompanion(id: Value(id), title: const Value('parent edit')),
        subtasks: [
          SubtaskEdit(id: before[1].id, title: 'renamed B'),
          SubtaskEdit(id: before[0].id, title: 'A', completed: true),
          const SubtaskEdit(title: 'new C'),
        ],
      );
      final after = await f.tasks.subtasksFor(id);
      expect(after.map((s) => s.id).take(2), [before[1].id, before[0].id]);
      expect(after.map((s) => s.sortIndex), [0, 1, 2]);
      expect(after[1].isCompleted, isTrue);
      expect(after[1].createdAt, before[0].createdAt);
      await f.tasks.saveTask(
        TasksCompanion(id: Value(id), title: const Value('unchanged children')),
      );
      expect(await f.tasks.subtasksFor(id), after);
      await f.tasks.saveTask(TasksCompanion(id: Value(id)), subtasks: []);
      expect(await f.tasks.subtasksFor(id), isEmpty);
    },
  );
  test(
    'foreign duplicate and failed multi-record updates roll back; retry does not duplicate',
    () async {
      final id = await f.addTask(title: 'original', subtasks: ['A']);
      final other = await f.addTask(subtasks: ['foreign']);
      final a = (await f.tasks.subtasksFor(id)).single;
      final foreign = (await f.tasks.subtasksFor(other)).single;
      final parent = TasksCompanion(
        id: Value(id),
        title: const Value('edited'),
      );
      for (final edits in [
        [
          const SubtaskEdit(title: 'new'),
          SubtaskEdit(id: foreign.id, title: 'foreign'),
        ],
        [
          SubtaskEdit(id: a.id, title: 'A'),
          SubtaskEdit(id: a.id, title: 'duplicate'),
        ],
        [SubtaskEdit(id: a.id, title: 'changed'), const SubtaskEdit(title: '')],
      ]) {
        await expectLater(
          f.tasks.saveTask(parent, subtasks: edits),
          throwsA(anything),
        );
        expect((await f.tasks.getTask(id))!.title, 'original');
        expect(await f.tasks.subtasksFor(id), [a]);
      }
      await f.tasks.saveTask(
        parent,
        subtasks: [SubtaskEdit(id: a.id, title: 'A', completed: true)],
      );
      await f.tasks.saveTask(
        parent,
        subtasks: [SubtaskEdit(id: a.id, title: 'A', completed: true)],
      );
      expect((await f.tasks.subtasksFor(id)).single.id, a.id);
      expect((await f.tasks.subtasksFor(id)).single.isCompleted, isTrue);
    },
  );
  test('SQL failure after parent write rolls the whole edit back', () async {
    final id = await f.addTask(title: 'original', subtasks: ['A']);
    final a = (await f.tasks.subtasksFor(id)).single;
    await f.drift.customStatement(
      "CREATE TRIGGER phase4_fail BEFORE UPDATE ON task_subtasks BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(
      f.tasks.saveTask(
        TasksCompanion(id: Value(id), title: const Value('edited')),
        subtasks: [SubtaskEdit(id: a.id, title: 'changed')],
      ),
      throwsA(anything),
    );
    expect((await f.tasks.getTask(id))!.title, 'original');
    expect((await f.tasks.subtasksFor(id)).single, a);
    await f.drift.customStatement('DROP TRIGGER phase4_fail');
    await f.tasks.saveTask(
      TasksCompanion(id: Value(id)),
      subtasks: [SubtaskEdit(id: a.id, title: 'retry')],
    );
    expect((await f.tasks.subtasksFor(id)).single.id, a.id);
  });
  test(
    'future-only reopen, changed/removed reminder and task deletion have durable intent',
    () async {
      final at = DateTime.now().toUtc().add(const Duration(days: 10));
      final id = await f.addTask(reminderAt: at, subtasks: ['A']);
      final original = (await f.reminders.forOwner(
        ownerType: 'task',
        ownerId: id,
      )).single;
      await f.tasks.toggleComplete(id, true);
      expect(
        (await f.reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).single.status,
        kReminderCanceled,
      );
      await f.tasks.toggleComplete(id, false);
      expect(
        (await f.reminders.forOwner(ownerType: 'task', ownerId: id)).single.id,
        original.id,
      );
      expect(
        (await f.reminders.forOwner(
          ownerType: 'task',
          ownerId: id,
        )).single.status,
        kReminderScheduled,
      );
      await f.tasks.saveTask(
        TasksCompanion(
          id: Value(id),
          reminderAt: Value(at.add(const Duration(days: 1))),
        ),
      );
      var rows = await f.reminders.forOwner(ownerType: 'task', ownerId: id);
      expect(rows.where((r) => r.status == kReminderScheduled).length, 1);
      expect(
        rows.firstWhere((r) => r.id == original.id).status,
        kReminderCanceled,
      );
      await f.tasks.saveTask(
        TasksCompanion(id: Value(id), reminderAt: const Value(null)),
      );
      rows = await f.reminders.forOwner(ownerType: 'task', ownerId: id);
      expect(rows.every((r) => r.status == kReminderCanceled), isTrue);
      await f.tasks.deleteTask(id);
      expect(await f.tasks.getTask(id), isNull);
      expect(await f.tasks.subtasksFor(id), isEmpty);
      expect(
        await f.reminders.forOwner(ownerType: 'task', ownerId: id),
        isEmpty,
      );
    },
  );
  test('overdue reopened tasks never recreate overdue alerts', () async {
    final id = await f.addTask(reminderAt: DateTime.utc(2020));
    await f.tasks.toggleComplete(id, true);
    await f.tasks.toggleComplete(id, false);
    expect(
      (await f.reminders.forOwner(
        ownerType: 'task',
        ownerId: id,
      )).every((r) => r.status == kReminderCanceled),
      isTrue,
    );
  });

  test('bulk completion failure rolls back every task and reminder', () async {
    final at = DateTime.now().toUtc().add(const Duration(days: 2));
    final one = await f.addTask(reminderAt: at),
        two = await f.addTask(reminderAt: at);
    await f.drift.customStatement(
      "CREATE TRIGGER fail_bulk BEFORE UPDATE ON tasks WHEN NEW.id=$two BEGIN SELECT RAISE(ABORT,'injected bulk failure'); END",
    );
    final service = NotificationSyncService(f.reminders, f.tasks);
    final vm = TasksViewModel(f.tasks, f.reminders, service);
    await expectLater(
      vm.markTasksComplete([
        (await f.tasks.getTask(one))!,
        (await f.tasks.getTask(two))!,
      ]),
      throwsA(anything),
    );
    expect((await f.tasks.getTask(one))!.isCompleted, isFalse);
    expect(
      (await f.reminders.all()).every((r) => r.status == kReminderScheduled),
      isTrue,
    );
    vm.dispose();
    service.dispose();
  });

  test(
    'post-commit refresh failure returns saved identity without duplicate retry',
    () async {
      final repo = _RefreshFailureRepo(f.drift),
          sync = _QuietSync(f.reminders, f.tasks);
      final vm = TasksViewModel(repo, f.reminders, sync);
      final id = await vm.saveTask(title: 'committed once');
      expect((await f.tasks.getTask(id))!.title, 'committed once');
      expect(await f.tasks.allTasks(), hasLength(1));
      expect(vm.synchronizationWarning, contains('Saved'));
      expect(vm.isLoading, isFalse);
      vm.dispose();
      sync.dispose();
    },
  );

  test(
    'inexact alarm limitation remains available to the reminder workflow',
    () async {
      final sync = _InexactAlarmSync(f.reminders, f.tasks);
      final vm = TasksViewModel(f.tasks, f.reminders, sync);
      await vm.saveTask(
        title: 'Reminder follow-up',
        reminderAt: DateTime.now().add(const Duration(days: 1)),
      );

      expect(
        vm.synchronizationWarning,
        contains('Exact alarms are unavailable'),
      );
      expect(
        vm.synchronizationWarning,
        contains('Android may delay reminders'),
      );

      vm.dispose();
      sync.dispose();
    },
  );
}
