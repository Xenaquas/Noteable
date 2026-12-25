import 'dart:async';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/views/home/widgets/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNoteRepository implements NoteRepository {
  _FakeNoteRepository(this._notes);

  final List<NoteEntity> _notes;
  final _changes = StreamController<void>.broadcast();
  Object? listError;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  void notifyWorkspaceChanged() => _changes.add(null);

  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) async {
    final err = listError;
    if (err != null) throw err;
    return List<NoteEntity>.of(_notes);
  }

  @override
  Future<NoteEntity?> getNoteSummary(int id) async {
    for (final note in _notes) {
      if (note.id == id) {
        return note.isLocked
            ? note.copyWith(title: 'Locked note', contentJson: '[]', contentPlain: '')
            : note;
      }
    }
    return null;
  }

  @override
  Future<bool> isNoteLocked(int id) async {
    for (final note in _notes) {
      if (note.id == id) return note.isLocked;
    }
    return false;
  }

  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  ) async => {for (final id in noteIds) id: const []};

  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) async => const [];

  @override
  Future<List<AttachmentEntity>> listAllAttachments() async => const [];

  @override
  Future<int> createEmptyNote({String category = 'Personal'}) =>
      throw UnimplementedError();

  @override
  Future<void> deleteNote(int id) => throw UnimplementedError();

  @override
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  }) => throw UnimplementedError();

  @override
  Future<int> insertNote(NoteEntity note) => throw UnimplementedError();

  @override
  Future<void> replaceAttachments({
    required int noteId,
    required List<AttachmentEntity> attachments,
  }) => throw UnimplementedError();

  @override
  Future<bool> restoreDeletedNote(int id) => throw UnimplementedError();

  @override
  Future<int> saveNoteWithAttachments(
    NoteEntity note,
    List<AttachmentEntity> attachments,
  ) => throw UnimplementedError();

  @override
  Future<List<NoteEntity>> searchNotes(String query) async => const [];

  @override
  Future<void> updateNote(NoteEntity note) => throw UnimplementedError();

  @override
  Future<int> upsert(NoteEntity note) => throw UnimplementedError();

  Future<void> dispose() => _changes.close();
}

class _PreloadedHomeViewModel extends HomeViewModel {
  _PreloadedHomeViewModel(
    super.repo,
    super.authorization,
    this._preloaded,
  );

  final List<NoteEntity> _preloaded;

  @override
  List<NoteEntity> get notes => _preloaded;

  @override
  List<AttachmentEntity> attachmentsFor(int? noteId) => const [];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  NoteEntity note(int id, {bool locked = false}) => NoteEntity(
    id: id,
    title: locked ? 'SYNTH_PRIVATE_NOTE_$id' : 'Public Note $id',
    category: 'General',
    contentJson: '[]',
    contentPlain: '',
    isLocked: locked,
    isPinned: false,
    createdAt: DateTime(2026, 12, 20),
    updatedAt: DateTime(2026, 12, 20),
  );

  Schedule event(
    int id,
    String title,
    DateTime start, {
    int? noteId,
  }) => Schedule(
    id: id,
    title: title,
    startAt: start.toUtc(),
    isAllDay: false,
    noteId: noteId,
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 20),
  );

  testWidgets(
    'HomeDashboard rebuilds on NoteAuthorization relock, reauthorize, background, and vault changes without unrelated rebuilds',
    (tester) async {
      final auth = NoteAuthorization();
      addTearDown(auth.dispose);
      final repo = _FakeNoteRepository([note(1), note(2, locked: true)]);
      addTearDown(repo.dispose);
      final homeVm = HomeViewModel(repo, auth);
      await homeVm.loadNotes();

      final today = DateTime.now();
      final eventBase = DateTime(today.year, today.month, today.day, 11);

      // Start with an active read grant on synthetic locked note 2.
      final granted = await auth.authorize(
        noteIds: [2],
        operation: NoteOperation.read,
        authenticate: () async => true,
      );
      expect(granted, isTrue);

      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            noteAuthorizationProvider.overrideWithValue(auth),
            homeVmProvider.overrideWith((_) => homeVm),
            homeTodaySchedulesProvider.overrideWith(
              (_) async => [
                event(1, 'Public Event', eventBase),
                event(2, 'Public Linked Event', eventBase, noteId: 1),
                event(3, 'SYNTH_LOCKED_EVENT', eventBase, noteId: 2),
                event(4, 'SYNTH_STALE_EVENT', eventBase, noteId: 999),
              ],
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HomeDashboard(
                onOpenNote: (_) {},
                onOpenTaskEditor: ({task}) async {},
                onShowNotes: () {},
                onShowTasks: () {},
                onShowSchedule: () {},
                onCreateNote: () {},
                onCreateTask: () {},
                onOpenAttachments: () {},
                onOpenVault: () {},
                onRefresh: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Under active grant: locked-linked event is visible; stale link stays hidden.
      expect(find.text('Public Event'), findsOneWidget);
      expect(find.text('Public Linked Event'), findsOneWidget);
      expect(find.text('SYNTH_LOCKED_EVENT'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('SYNTH_LOCKED_EVENT')), findsOneWidget);
      expect(find.text('SYNTH_STALE_EVENT'), findsNothing);
      expect(find.text('Authenticate to open'), findsOneWidget);

      // Relock with NO unrelated provider or parent widget rebuild.
      auth.relock();
      await tester.pump();
      expect(find.text('SYNTH_LOCKED_EVENT'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('SYNTH_LOCKED_EVENT')), findsNothing);
      expect(find.text('Public Event'), findsOneWidget);
      expect(find.text('Public Linked Event'), findsOneWidget);

      // Reauthorize read access via resume: locked-linked event returns.
      expect(await auth.resume(() async => true), isTrue);
      await tester.pump();
      expect(find.text('SYNTH_LOCKED_EVENT'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('SYNTH_LOCKED_EVENT')), findsOneWidget);

      // Vault grant updates Quick Access card without unrelated rebuild.
      expect(await auth.authorizeVault(() async => true), isTrue);
      await tester.pump();
      expect(find.text('1 locked note'), findsOneWidget);
      expect(find.text('Authenticate to open'), findsNothing);

      // Enter background: immediately revokes and hides sensitive content.
      auth.enterBackground();
      await tester.pump();
      expect(find.text('SYNTH_LOCKED_EVENT'), findsNothing);
      expect(find.text('Authenticate to open'), findsOneWidget);

      // Enter foreground: remains hidden until reauthorized.
      auth.enterForeground();
      await tester.pump();
      expect(find.text('SYNTH_LOCKED_EVENT'), findsNothing);
      expect(find.text('Public Event'), findsOneWidget);

      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'HomeDashboard hides linked events when timeout expires without unrelated rebuild',
    (tester) async {
      final auth = NoteAuthorization();
      auth.configureTimeout(const Duration(minutes: 1));
      addTearDown(auth.dispose);
      final repo = _FakeNoteRepository([note(1), note(2, locked: true)]);
      addTearDown(repo.dispose);
      final homeVm = _PreloadedHomeViewModel(repo, auth, [
        note(1),
        note(2, locked: true),
      ]);

      final today = DateTime.now();
      final eventBase = DateTime(today.year, today.month, today.day, 12);

      await auth.authorize(
        noteIds: [2],
        operation: NoteOperation.read,
        authenticate: () async => true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            noteAuthorizationProvider.overrideWithValue(auth),
            homeVmProvider.overrideWith((_) => homeVm),
            homeTodaySchedulesProvider.overrideWith(
              (_) async => [
                event(1, 'Public Event', eventBase),
                event(2, 'SYNTH_EXPIRING_EVENT', eventBase, noteId: 2),
              ],
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HomeDashboard(
                onOpenNote: (_) {},
                onOpenTaskEditor: ({task}) async {},
                onShowNotes: () {},
                onShowTasks: () {},
                onShowSchedule: () {},
                onCreateNote: () {},
                onCreateTask: () {},
                onOpenAttachments: () {},
                onOpenVault: () {},
                onRefresh: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('SYNTH_EXPIRING_EVENT'), findsOneWidget);

      await tester.pump(const Duration(minutes: 2));
      expect(find.text('SYNTH_EXPIRING_EVENT'), findsNothing);
      expect(find.text('Public Event'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
