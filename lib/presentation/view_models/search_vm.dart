import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../data/local/databases/app_drift_database.dart';
import '../../data/repositories/schedule_repository.dart';
import '../../data/repositories/task_repository.dart';
import '../../domain/entities/note_entity.dart';
import '../../domain/repositories/note_repository.dart';

enum SearchFilter { all, notes, tasks, schedule }

enum SearchResultType { note, task, schedule }

class SearchResultItem {
  SearchResultItem.note(this.note)
    : type = SearchResultType.note,
      task = null,
      schedule = null;
  SearchResultItem.task(this.task)
    : type = SearchResultType.task,
      note = null,
      schedule = null;
  SearchResultItem.schedule(this.schedule)
    : type = SearchResultType.schedule,
      note = null,
      task = null;

  final SearchResultType type;
  final NoteEntity? note;
  final Task? task;
  final Schedule? schedule;

  DateTime? get updatedAt => switch (type) {
    SearchResultType.note => note?.updatedAt,
    SearchResultType.task => task?.updatedAt,
    SearchResultType.schedule => schedule?.updatedAt,
  };
}

class SearchViewModel extends ChangeNotifier {
  SearchViewModel(
    this._noteRepo,
    this._taskRepo, {
    ScheduleRepository? scheduleRepo,
  }) : _scheduleRepo = scheduleRepo;

  final NoteRepository _noteRepo;
  final TaskRepository _taskRepo;
  final ScheduleRepository? _scheduleRepo;

  bool loading = false;
  String query = '';
  List<SearchResultItem> results = [];
  SearchFilter filter = SearchFilter.all;
  Object? error;

  Timer? _debounce;
  int _generation = 0;

  int get noteCount =>
      results.where((r) => r.type == SearchResultType.note).length;
  int get taskCount =>
      results.where((r) => r.type == SearchResultType.task).length;
  int get scheduleCount =>
      results.where((r) => r.type == SearchResultType.schedule).length;

  void setFilter(SearchFilter f) {
    if (filter == f) return;
    filter = f;
    notifyListeners();
  }

  void onQueryChanged(String v) {
    if (query == v) return;
    query = v;
    _debounce?.cancel();
    if (v.trim().isEmpty) {
      clear();
      return;
    }
    // Invalidate at input time, including the window before debounce fires.
    _generation++;
    results = [];
    loading = false;
    error = null;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 320), () async {
      await searchNow();
    });
  }

  void clear() {
    _debounce?.cancel();
    _generation++;
    query = '';
    results = [];
    loading = false;
    error = null;
    notifyListeners();
  }

  List<SearchResultItem> get filtered {
    switch (filter) {
      case SearchFilter.notes:
        return results.where((r) => r.type == SearchResultType.note).toList();
      case SearchFilter.tasks:
        return results.where((r) => r.type == SearchResultType.task).toList();
      case SearchFilter.schedule:
        return results
            .where((r) => r.type == SearchResultType.schedule)
            .toList();
      case SearchFilter.all:
        return results;
    }
  }

  Future<void> searchNow() async {
    final currentGen = ++_generation;
    loading = true;
    error = null;
    notifyListeners();

    final q = query.trim();
    if (q.isEmpty) {
      if (currentGen == _generation) {
        results = [];
        loading = false;
        notifyListeners();
      }
      return;
    }

    try {
      final lower = q.toLowerCase();
      final notesRaw = await _noteRepo.searchNotes(q);
      final tasksRaw = await _taskRepo.allTasks();
      final schedulesRaw = _scheduleRepo == null
          ? const <Schedule>[]
          : await _scheduleRepo.allSchedules();

      if (currentGen != _generation) {
        // Discard stale out-of-order response
        return;
      }

      final notes = notesRaw.where((n) => !n.isLocked).toList();
      final tasks = tasksRaw
          .where(
            (t) =>
                t.title.toLowerCase().contains(lower) ||
                (t.description ?? '').toLowerCase().contains(lower),
          )
          .toList();
      final matchingSchedules = schedulesRaw
          .where(
            (s) =>
                s.title.toLowerCase().contains(lower) ||
                (s.description ?? '').toLowerCase().contains(lower) ||
                (s.location ?? '').toLowerCase().contains(lower),
          )
          .toList();
      final linkedNoteIds = matchingSchedules
          .map((s) => s.noteId)
          .whereType<int>()
          .toSet()
          .toList();
      final linkedNotesById = <int, NoteEntity>{};
      var linkedNotesFailed = false;
      if (linkedNoteIds.isNotEmpty) {
        try {
          final summaries = await Future.wait(
            linkedNoteIds.map(_noteRepo.getNoteSummary),
          );
          for (var i = 0; i < linkedNoteIds.length; i++) {
            final summary = summaries[i];
            if (summary != null && summary.id != null) {
              linkedNotesById[linkedNoteIds[i]] = summary;
            }
          }
        } catch (_) {
          // Fail-closed: hide note-linked schedules when metadata fails to load.
          linkedNotesFailed = true;
        }
        if (currentGen != _generation) {
          return;
        }
      }
      final schedules = matchingSchedules.where((s) {
        final noteId = s.noteId;
        if (noteId == null) return true;
        if (linkedNotesFailed) return false;
        final note = linkedNotesById[noteId];
        return note != null && !note.isLocked;
      }).toList();

      final combined = <SearchResultItem>[
        ...notes.map(SearchResultItem.note),
        ...tasks.map(SearchResultItem.task),
        ...schedules.map(SearchResultItem.schedule),
      ];

      combined.sort((a, b) {
        final aTime = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });

      results = combined;
      loading = false;
      notifyListeners();
    } catch (searchError) {
      if (currentGen == _generation) {
        loading = false;
        error = searchError;
        results = [];
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
