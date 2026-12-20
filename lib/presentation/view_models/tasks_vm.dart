import '../../core/services/workspace_access.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/notification_sync_service.dart';
import '../../data/local/databases/app_drift_database.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/repositories/task_repository.dart';
import 'di.dart';

enum TaskFilter { all, active, done, priority }

enum FocusSort { priority, due, updated }

class TasksViewModel extends ChangeNotifier {
  TasksViewModel(
    this._repo,
    ReminderRepository reminderRepo,
    this._notificationSyncService,
  );

  final TaskRepository _repo;
  final NotificationSyncService _notificationSyncService;
  SharedPreferences? _prefs;
  static const _focusSortKey = 'focus_sort';

  bool _loading = false;
  bool get isLoading => _loading;

  Object? _error;
  Object? get error => _error;

  List<Task> _tasks = [];
  List<Task> get allTasks => _tasks;
  List<Task> get tasks => _applyFilter(_tasks);
  bool get hasSearch => _search.trim().isNotEmpty;
  final Map<int, List<TaskSubtask>> _subtasks = {};
  List<TaskSubtask> subtasksFor(int id) => _subtasks[id] ?? const [];

  TaskFilter _filter = TaskFilter.all;
  TaskFilter get filter => _filter;

  String _search = '';
  String get search => _search;
  FocusSort _focusSort = FocusSort.priority;
  FocusSort get focusSort => _focusSort;

  final Set<int> _toggling = {};

  Future<void> load() => _load(throwOnError: true);

  /// Loads without throwing so surfaces such as the Home dashboard can render
  /// an explicit error state instead of an unhandled provider error.
  Future<void> loadSafely() => _load(throwOnError: false);

  Future<void> _load({required bool throwOnError}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final savedSort = _prefs!.getString(_focusSortKey);
      if (savedSort != null) {
        _focusSort = FocusSort.values.firstWhere(
          (v) => v.name == savedSort,
          orElse: () => FocusSort.priority,
        );
      } else {
        _focusSort = FocusSort.priority;
      }
      final list = await _repo.allTasks();
      _tasks = list;
      _subtasks.clear();
      for (final t in list) {
        _subtasks[t.id] = await _repo.subtasksFor(t.id);
      }
    } catch (error, stack) {
      _error = error;
      debugPrint('Error loading tasks: $error\n$stack');
      if (throwOnError) rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void setFilter(TaskFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  void setSearch(String value) {
    _search = value;
    notifyListeners();
  }

  Future<void> setFocusSort(FocusSort sort) async {
    if (_focusSort == sort) return;
    _focusSort = sort;
    _prefs ??= await SharedPreferences.getInstance();
    await WorkspaceAccess.run(
      () => _prefs!.setString(_focusSortKey, sort.name),
    );
    notifyListeners();
  }

  List<Task> _applyFilter(List<Task> list) {
    Iterable<Task> view = list;
    if (_search.trim().isNotEmpty) {
      final q = _search.toLowerCase();
      view = view.where(
        (t) =>
            t.title.toLowerCase().contains(q) ||
            (t.description ?? '').toLowerCase().contains(q),
      );
    }
    switch (_filter) {
      case TaskFilter.active:
        view = view.where((t) => !t.isCompleted);
        break;
      case TaskFilter.done:
        view = view.where((t) => t.isCompleted);
        break;
      case TaskFilter.priority:
        view = view.where((t) => t.priority == kPriorityHigh);
        break;
      case TaskFilter.all:
        break;
    }
    final sorted = view.toList()
      ..sort((a, b) {
        if (_filter == TaskFilter.priority) {
          final aRank = _dueRank(a.dueAt);
          final bRank = _dueRank(b.dueAt);
          if (aRank != bRank) return aRank.compareTo(bRank);
          if (a.dueAt != null && b.dueAt != null) {
            final dueCompare = a.dueAt!.toLocal().compareTo(b.dueAt!.toLocal());
            if (dueCompare != 0) return dueCompare;
          }
          final pr = a.priority.compareTo(b.priority);
          if (pr != 0) return pr;
          return b.updatedAt.compareTo(a.updatedAt);
        }

        final sort = a.sortIndex.compareTo(b.sortIndex);
        if (sort != 0) return sort;
        final pr = a.priority.compareTo(b.priority);
        if (pr != 0) return pr;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return sorted;
  }

  int _dueRank(DateTime? dueAt) {
    if (dueAt == null) return 4;
    final local = dueAt.toLocal();
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final target = DateTime(local.year, local.month, local.day);
    final diff = target.difference(todayDate).inDays;
    if (diff < 0) return 0; // overdue
    if (diff == 0) return 1; // today
    if (diff == 1) return 2; // tomorrow
    return 3; // future custom date
  }

  Future<int> addQuickTask(String title) async {
    final sortIndex = _tasks.length;
    final id = await _repo.upsertTask(
      title: title.trim(),
      description: null,
      sortIndex: sortIndex,
    );
    await load();
    return id;
  }

  Future<void> toggleComplete(Task task) async {
    await setComplete(task.id, !task.isCompleted);
  }

  /// Writes the requested completion state, allowing Undo to restore a
  /// captured pre-toggle state without relying on a stale [Task] snapshot.
  Future<void> setComplete(int taskId, bool isCompleted) async {
    await _repo.toggleComplete(taskId, isCompleted);
    await _synchronize();
    await load();
  }

  Future<bool> toggleCompleteSafe(Task task) async {
    if (_toggling.contains(task.id)) return false;
    _toggling.add(task.id);
    try {
      await toggleComplete(task);
      return true;
    } catch (_) {
      return false;
    } finally {
      _toggling.remove(task.id);
    }
  }

  Future<void> delete(Task task) async {
    await _repo.deleteTask(task.id);
    await _synchronize();
    await load();
  }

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
    bool completionConflict = false;
    if (id != null) {
      final previous = await _repo.getTask(id);
      if (previous != null) {
        if (previous.isCompleted && !isCompleted && expectedCompleted != true) {
          completionConflict = true;
        }
        if (previous.dueAt != null &&
            dueAt != null &&
            previous.reminderAt != null &&
            reminderAt != null &&
            reminderAt.isAtSameMomentAs(previous.reminderAt!) &&
            !dueAt.isAtSameMomentAs(previous.dueAt!)) {
          reminderAt = dueAt.add(
            previous.reminderAt!.difference(previous.dueAt!),
          );
        }
      }
    }
    final savedId = await _repo.saveTask(
      TasksCompanion(
        id: id == null ? const Value.absent() : Value(id),
        title: Value(title.trim()),
        description: Value(description?.trim()),
        isCompleted: Value(isCompleted),
        dueAt: Value(dueAt?.toUtc()),
        reminderAt: Value(reminderAt?.toUtc()),
        priority: Value(priority),
        noteId: Value(noteId),
        sortIndex: sortIndex == null && id != null
            ? const Value.absent()
            : Value(sortIndex ?? _tasks.length),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
      subtasks: subtasks,
      expectedUpdatedAt: expectedUpdatedAt,
      expectedCompleted: expectedCompleted,
    );

    await _synchronize();

    try {
      await load();
      if (completionConflict) {
        synchronizationWarning =
            'Task was completed elsewhere. Your edits were saved and completion was preserved.';
        notifyListeners();
      }
    } catch (_) {
      _loading = false;
      synchronizationWarning =
          'Saved on device; task list refresh failed. Reopen the list to retry.';
      notifyListeners();
    }
    return savedId;
  }

  Future<void> reorderTasks(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final current = List<Task>.from(tasks);
    final item = current.removeAt(oldIndex);
    current.insert(newIndex, item);
    final orderedIds = current.map((t) => t.id).toList();
    await _repo.reorderTasks(orderedIds);
    await load();
  }

  Future<void> toggleSubtask(int subtaskId, bool value) async {
    await _repo.toggleSubtask(subtaskId, value);
    await load();
  }

  Future<void> markTasksComplete(List<Task> tasks) async {
    await _repo.completeTasks(
      tasks.where((t) => !t.isCompleted).map((t) => t.id).toList(),
    );
    await _synchronize();
    await load();
  }

  // Database commit is authoritative even if native work needs retry.
  String? synchronizationWarning;
  Future<void> _synchronize() async {
    try {
      await _notificationSyncService.reschedulePending(DateTime.utc(9999));
      final issueVal = _notificationSyncService.issue.value;
      // Keep this status so the reminder editor can explain inexact delivery
      // when a user has actually configured a reminder. Other UI should not
      // surface it as an unrelated startup warning.
      synchronizationWarning = issueVal;
    } catch (_) {
      synchronizationWarning =
          'Saved on device; notification synchronization needs retry.';
    }
  }
}

final tasksVmProvider = ChangeNotifierProvider<TasksViewModel>((ref) {
  return TasksViewModel(
    ref.read(taskRepoProvider),
    ref.read(reminderRepoProvider),
    ref.read(notificationSyncServiceProvider),
  )..loadSafely();
});
