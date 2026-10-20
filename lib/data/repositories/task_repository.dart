import '../../core/services/workspace_access.dart';
import 'package:drift/drift.dart';

import '../local/databases/app_drift_database.dart';

/// Repository for tasks and subtasks, converts UTC storage to UTC DateTime objects.
class TaskRepository {
  TaskRepository(this._db);

  final AppDriftDatabase _db;

  TasksDao get _dao => _db.tasksDao;

  Future<int> upsertTask({
    int? id,
    required String title,
    String? description,
    bool isCompleted = false,
    int priority = kPriorityMedium,
    int sortIndex = 0,
    DateTime? dueAtUtc,
    DateTime? reminderAtUtc,
    String? recurrenceRule,
    String? notificationId,
    int? noteId,
  }) {
    final companion = TasksCompanion(
      id: id == null ? const Value.absent() : Value(id),
      title: Value(title),
      description: Value(description),
      isCompleted: Value(isCompleted),
      priority: Value(priority),
      sortIndex: Value(sortIndex),
      dueAt: Value(dueAtUtc),
      reminderAt: Value(reminderAtUtc),
      recurrenceRule: Value(recurrenceRule),
      notificationId: Value(notificationId),
      noteId: Value(noteId),
      updatedAt: Value(DateTime.now().toUtc()),
    );
    return _dao.upsertTask(companion);
  }

  Future<List<Task>> allTasks() => _dao.allTasks();

  Future<Task?> getTask(int id) => WorkspaceAccess.run(() async {
    return (_db.select(
      _db.tasks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  });

  Future<void> reorderTasks(List<int> orderedIds) =>
      _dao.updateTasksOrder(orderedIds);

  Future<List<Task>> tasksForDayUtc(DateTime dayUtc) =>
      _dao.tasksForDay(dayUtc);

  Future<void> toggleComplete(int id, bool complete) =>
      _dao.toggleComplete(id, complete);

  Future<void> deleteTask(int id) => _dao.deleteTask(id);

  Future<int> addSubtask({required int taskId, required String title}) {
    return _dao.insertSubtask(
      TaskSubtasksCompanion(
        taskId: Value(taskId),
        title: Value(title),
        sortIndex: const Value(0),
      ),
    );
  }

  Future<void> reorderSubtasks(int taskId, List<int> orderedIds) =>
      _dao.updateSubtasksOrder(taskId, orderedIds);

  // Legacy seed helper: existing identities may only be resubmitted unchanged.
  Future<void> replaceSubtasks(int taskId, List<String> titles) =>
      WorkspaceAccess.run(() async {
        final current = await subtasksFor(taskId);
        if (current.isNotEmpty) {
          if (current.length == titles.length &&
              List.generate(
                current.length,
                (i) => current[i].title == titles[i],
              ).every((v) => v))
            return;
          throw StateError(
            'Existing subtasks require identity-preserving edits',
          );
        }
        await _db.transaction(() async {
          for (var i = 0; i < titles.length; i++) {
            await _dao.insertSubtask(
              TaskSubtasksCompanion(
                taskId: Value(taskId),
                title: Value(titles[i]),
                sortIndex: Value(i),
              ),
            );
          }
        });
      });

  /// Null edits leave children unchanged; an empty list explicitly deletes them.
  Future<int> saveTask(TasksCompanion data, {List<SubtaskEdit>? subtasks}) =>
      WorkspaceAccess.run(
        () => _db.transaction(() async {
          final int id;
          if (data.id.present) {
            id = data.id.value;
            if (await getTask(id) == null)
              throw StateError('Task no longer exists');
            await (_db.update(
              _db.tasks,
            )..where((t) => t.id.equals(id))).write(data);
          } else {
            id = await _dao.insertTask(data);
          }
          if (subtasks != null) await _saveSubtasks(id, subtasks);
          return id;
        }),
      );

  Future<void> _saveSubtasks(int taskId, List<SubtaskEdit> edits) async {
    final current = {for (final s in await subtasksFor(taskId)) s.id: s};
    final retained = <int>{};
    for (var i = 0; i < edits.length; i++) {
      final edit = edits[i];
      if (edit.title.trim().isEmpty)
        throw ArgumentError('Subtask title is required');
      final id = edit.id;
      if (id != null && (!current.containsKey(id) || !retained.add(id))) {
        throw StateError('Unknown, duplicate or foreign subtask identity');
      }
      final row = TaskSubtasksCompanion(
        taskId: Value(taskId),
        title: Value(edit.title.trim()),
        isCompleted: Value(edit.completed),
        sortIndex: Value(i),
        updatedAt: Value(DateTime.now().toUtc()),
      );
      if (id == null) {
        await _dao.insertSubtask(row);
      } else {
        await (_db.update(
          _db.taskSubtasks,
        )..where((s) => s.id.equals(id) & s.taskId.equals(taskId))).write(row);
      }
    }
    for (final id in current.keys.where((id) => !retained.contains(id))) {
      await (_db.delete(
        _db.taskSubtasks,
      )..where((s) => s.id.equals(id) & s.taskId.equals(taskId))).go();
    }
  }

  Future<List<TaskSubtask>> subtasksFor(int taskId) => _dao.subtasksFor(taskId);

  Future<void> toggleSubtask(int id, bool complete) =>
      _dao.toggleSubtask(id, complete);
}

class SubtaskEdit {
  const SubtaskEdit({this.id, required this.title, this.completed = false});
  final int? id;
  final String title;
  final bool completed;
}
