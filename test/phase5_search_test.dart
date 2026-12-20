import 'dart:async';

import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/search_vm.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNoteRepo implements NoteRepository {
  _FakeNoteRepo({this.notes = const []});

  List<NoteEntity> notes;
  Completer<List<NoteEntity>>? nextSearchCompleter;

  @override
  Future<List<NoteEntity>> searchNotes(String query) async {
    if (nextSearchCompleter != null) {
      return nextSearchCompleter!.future;
    }
    return notes
        .where((n) =>
            n.title.toLowerCase().contains(query.toLowerCase()) ||
            n.contentPlain.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTaskRepo implements TaskRepository {
  _FakeTaskRepo({this.tasks = const []});

  List<Task> tasks;
  Completer<List<Task>>? nextTasksCompleter;

  @override
  Future<List<Task>> allTasks() async {
    if (nextTasksCompleter != null) {
      return nextTasksCompleter!.future;
    }
    return tasks;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NoteEntity _createNote({
  required int id,
  required String title,
  required String content,
  bool isLocked = false,
  DateTime? updatedAt,
}) {
  return NoteEntity(
    id: id,
    title: title,
    category: 'General',
    contentJson: '[{"insert":"$content\\n"}]',
    contentPlain: content,
    isLocked: isLocked,
    isPinned: false,
    createdAt: DateTime.now(),
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

Task _createTask({
  required int id,
  required String title,
  String? description,
  DateTime? updatedAt,
}) {
  return Task(
    id: id,
    title: title,
    description: description,
    priority: 1,
    isCompleted: false,
    sortIndex: 0,
    createdAt: DateTime.now(),
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Checkpoint 5.2 — Search ViewModel & Races (F14)', () {
    testWidgets(
      'replacement invalidates old response before debounce executes',
      (tester) async {
        final pending = Completer<List<NoteEntity>>();
        final notes = _FakeNoteRepo()..nextSearchCompleter = pending;
        final vm = SearchViewModel(notes, _FakeTaskRepo());
        addTearDown(vm.dispose);
        vm.query = 'old';
        final oldSearch = vm.searchNow();
        vm.onQueryChanged('new');
        notes.nextSearchCompleter = null;
        notes.notes = [
          _createNote(id: 2, title: 'new result', content: 'current'),
        ];
        pending.complete([
          _createNote(id: 1, title: 'old result', content: 'stale'),
        ]);
        await oldSearch;
        expect(vm.query, 'new');
        expect(vm.results, isEmpty);
        await tester.pump(const Duration(milliseconds: 320));
        expect(vm.results.single.note!.title, 'new result');
      },
    );

    testWidgets(
      'replacement hides previous results and clear rejects in-flight completion',
      (tester) async {
        final notes = _FakeNoteRepo(
          notes: [_createNote(id: 1, title: 'old', content: 'old')],
        );
        final vm = SearchViewModel(notes, _FakeTaskRepo());
        addTearDown(vm.dispose);
        vm.query = 'old';
        await vm.searchNow();
        vm.onQueryChanged('replacement');
        expect(vm.filtered, isEmpty);
        final pending = Completer<List<NoteEntity>>();
        notes.nextSearchCompleter = pending;
        final search = vm.searchNow();
        vm.clear();
        pending.complete([
          _createNote(id: 2, title: 'replacement', content: 'late'),
        ]);
        await search;
        await tester.pump(const Duration(milliseconds: 320));
        expect(vm.results, isEmpty);
        expect(vm.query, isEmpty);
        expect(vm.loading, isFalse);
      },
    );

    test('Debounced search fires after 320ms and combines notes and tasks', () async {
      final note = _createNote(id: 1, title: 'Flutter Architecture', content: 'Clean code');
      final task = _createTask(id: 10, title: 'Fix Flutter tests');
      final noteRepo = _FakeNoteRepo(notes: [note]);
      final taskRepo = _FakeTaskRepo(tasks: [task]);

      final vm = SearchViewModel(noteRepo, taskRepo);

      vm.onQueryChanged('Flutter');
      expect(vm.loading, isFalse);
      expect(vm.results, isEmpty);

      // Advance debounce timer (320ms)
      await Future<void>.delayed(const Duration(milliseconds: 350));
      // Give async search time to finish
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(vm.loading, isFalse);
      expect(vm.results.length, 2);
      expect(vm.results.any((r) => r.type == SearchResultType.note), isTrue);
      expect(vm.results.any((r) => r.type == SearchResultType.task), isTrue);

      vm.dispose();
    });

    test('Stale out-of-order responses are discarded by generation token', () async {
      final noteRepo = _FakeNoteRepo();
      final taskRepo = _FakeTaskRepo();
      final vm = SearchViewModel(noteRepo, taskRepo);

      // Slow query 1: "slow"
      final completer1 = Completer<List<NoteEntity>>();
      noteRepo.nextSearchCompleter = completer1;
      vm.query = 'slow';
      final search1 = vm.searchNow();

      expect(vm.loading, isTrue);

      // Fast query 2: "fast"
      noteRepo.nextSearchCompleter = null;
      noteRepo.notes = [_createNote(id: 2, title: 'Fast Note', content: 'Fast response')];
      vm.query = 'fast';
      await vm.searchNow();

      // Verify query 2 won
      expect(vm.loading, isFalse);
      expect(vm.results.length, 1);
      expect(vm.results.first.note?.title, 'Fast Note');

      // Now query 1 finally arrives with stale data
      completer1.complete([_createNote(id: 1, title: 'Slow Stale Note', content: 'Old')]);
      await search1;

      // Stale response must be discarded! Query 2 results must remain intact.
      expect(vm.loading, isFalse);
      expect(vm.results.length, 1);
      expect(vm.results.first.note?.title, 'Fast Note');

      vm.dispose();
    });

    test('Locked notes are strictly excluded from search results', () async {
      final publicNote = _createNote(id: 1, title: 'Public Note', content: 'Secret keyword');
      final secretNote = _createNote(
        id: 2,
        title: 'Private Note',
        content: 'Secret keyword',
        isLocked: true,
      );
      final noteRepo = _FakeNoteRepo(notes: [publicNote, secretNote]);
      final taskRepo = _FakeTaskRepo();

      final vm = SearchViewModel(noteRepo, taskRepo);
      vm.query = 'Secret';
      await vm.searchNow();

      expect(vm.results.length, 1);
      expect(vm.results.first.note?.title, 'Public Note');

      vm.dispose();
    });

    test('Filter correctly filters notes, tasks and all', () async {
      final note = _createNote(id: 1, title: 'Alpha Note', content: 'Alpha');
      final task = _createTask(id: 2, title: 'Alpha Task');
      final noteRepo = _FakeNoteRepo(notes: [note]);
      final taskRepo = _FakeTaskRepo(tasks: [task]);

      final vm = SearchViewModel(noteRepo, taskRepo);
      vm.query = 'Alpha';
      await vm.searchNow();

      expect(vm.results.length, 2);

      // All
      vm.setFilter(SearchFilter.all);
      expect(vm.filtered.length, 2);

      // Notes only
      vm.setFilter(SearchFilter.notes);
      expect(vm.filtered.length, 1);
      expect(vm.filtered.first.type, SearchResultType.note);

      // Tasks only
      vm.setFilter(SearchFilter.tasks);
      expect(vm.filtered.length, 1);
      expect(vm.filtered.first.type, SearchResultType.task);

      vm.dispose();
    });

    test('Clear resets query, results, loading and invalidates generation', () async {
      final note = _createNote(id: 1, title: 'Test Note', content: 'Content');
      final noteRepo = _FakeNoteRepo(notes: [note]);
      final taskRepo = _FakeTaskRepo();

      final vm = SearchViewModel(noteRepo, taskRepo);
      vm.query = 'Test';
      await vm.searchNow();

      expect(vm.results.isNotEmpty, isTrue);

      vm.clear();
      expect(vm.query, '');
      expect(vm.results, isEmpty);
      expect(vm.loading, isFalse);

      vm.dispose();
    });
  });

  group('Checkpoint 5.2 — Search Screen Widget Lifecycle', () {
    testWidgets('TextField controller syncs, clear button clears text and viewmodel', (tester) async {
      final note = _createNote(id: 1, title: 'Design System', content: 'M3 tokens');
      final noteRepo = _FakeNoteRepo(notes: [note]);
      final taskRepo = _FakeTaskRepo();
      final vm = SearchViewModel(noteRepo, taskRepo);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            searchVmProvider.overrideWith((ref) => vm),
          ],
          child: const MaterialApp(
            home: SearchScreen(),
          ),
        ),
      );

      // Initially no clear button
      expect(find.byTooltip('Clear search'), findsNothing);

      // Type text
      await tester.enterText(find.byType(TextField), 'Design');
      await tester.pump();

      // Clear button is now visible
      expect(find.byTooltip('Clear search'), findsOneWidget);
      expect(find.text('Design'), findsOneWidget);

      // Tap clear button
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();

      // Both TextField and ViewModel are cleared
      expect(find.text('Design'), findsNothing);
      expect(vm.query, '');
      expect(find.byTooltip('Clear search'), findsNothing);
    });

    testWidgets('Filter chips switch view model filter state', (tester) async {
      final noteRepo = _FakeNoteRepo();
      final taskRepo = _FakeTaskRepo();
      final vm = SearchViewModel(noteRepo, taskRepo);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            searchVmProvider.overrideWith((ref) => vm),
          ],
          child: const MaterialApp(
            home: SearchScreen(),
          ),
        ),
      );

      expect(vm.filter, SearchFilter.all);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Notes'));
      await tester.pump();
      expect(vm.filter, SearchFilter.notes);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Tasks'));
      await tester.pump();
      expect(vm.filter, SearchFilter.tasks);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pump();
      expect(vm.filter, SearchFilter.all);
    });
  });
}
