import 'dart:async';
import 'dart:io';

// unused import removed
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
// unused import removed
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/widgets/schedule_workspace_components.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNoteRepo implements NoteRepository {
  final Map<int, NoteEntity> notes = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;
  @override
  void notifyWorkspaceChanged() => _changes.add(null);
  @override
  Future<int> createEmptyNote({String category = 'Personal'}) async => 1;
  @override
  Future<bool> isNoteLocked(int id) async => notes[id]?.isLocked ?? false;
  @override
  Future<NoteEntity?> getNote(int id, {NoteOperation operation = NoteOperation.read}) async =>
      notes[id];
  @override
  Future<NoteEntity?> getNoteSummary(int id) async => notes[id];
  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) async => notes.values.toList();
  @override
  Future<List<NoteEntity>> searchNotes(String query) async =>
      notes.values.where((n) => n.title.contains(query)).toList();
  @override
  Future<int> upsert(NoteEntity note) async {
    final id = note.id ?? (notes.length + 1);
    notes[id] = note.copyWith(id: id);
    return id;
  }

  @override
  Future<int> insertNote(NoteEntity note) => upsert(note);
  @override
  Future<void> updateNote(NoteEntity note) async {
    if (note.id != null) notes[note.id!] = note;
  }

  @override
  Future<int> saveNoteWithAttachments(NoteEntity note, List<AttachmentEntity> attachments) =>
      upsert(note);
  @override
  Future<void> deleteNote(int id) async => notes.remove(id);
  @override
  Future<bool> restoreDeletedNote(int id) async => true;
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) async => [];
  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(List<int> noteIds) async => {};
  @override
  Future<void> replaceAttachments(
          {required int noteId, required List<AttachmentEntity> attachments}) async =>
      {};
  @override
  Future<List<AttachmentEntity>> listAllAttachments() async => [];
  @override
  Future<void> recoverUnusedMedia() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDriftDatabase driftDb;
  late ScheduleRepository scheduleRepo;
  late ReminderRepository reminderRepo;
  late TaskRepository taskRepo;
  late NoteRepository noteRepo;
  late NoteAuthorization auth;
  late NotificationSyncService syncService;
  late SharedPreferences prefs;

  setUp(() async {
    WorkspaceAccess.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('dm_sched_views_');
    driftDb = AppDriftDatabase.inDirectory(tempDir.path);
    scheduleRepo = ScheduleRepository(driftDb);
    reminderRepo = ReminderRepository(driftDb);
    taskRepo = TaskRepository(driftDb);
    auth = NoteAuthorization();
    noteRepo = _FakeNoteRepo();
    syncService = NotificationSyncService(reminderRepo, taskRepo);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    syncService.dispose();
    auth.dispose();
    WorkspaceAccess.resetForTest();
    try {
      await driftDb.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> runDb(Future<void> Function() action) async {
    await TestWidgetsFlutterBinding.instance.runAsync(action);
  }

  Widget buildTestApp({
    DateTime? initialDay,
    double textScale = 1.0,
    Size? surfaceSize,
  }) {
    return ProviderScope(
      overrides: [
        scheduleRepoProvider.overrideWithValue(scheduleRepo),
        reminderRepoProvider.overrideWithValue(reminderRepo),
        taskRepoProvider.overrideWithValue(taskRepo),
        noteRepoProvider.overrideWithValue(noteRepo),
        noteAuthorizationProvider.overrideWithValue(auth),
        notificationSyncServiceProvider.overrideWithValue(syncService),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tasksVmProvider.overrideWith(
          (ref) => TasksViewModel(taskRepo, reminderRepo, syncService)..loadSafely(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: surfaceSize ?? const Size(400, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: ScheduleTab(
              initialDay: initialDay,
              showLocalCreationActions: true,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> pumpAsync(WidgetTester tester, [int milliseconds = 300]) async {
    await tester.pump(Duration(milliseconds: milliseconds));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await runDb(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('Schedule Workspace: Month Agenda & Schedule List View Modes', () {
    testWidgets('1. Switch between Day/Week and Month Agenda/List view modes', (tester) async {
      final initialDate = DateTime(2025, 1, 23, 10, 0);
      await tester.pumpWidget(buildTestApp(initialDay: initialDate));
      await pumpAsync(tester);

      // Initially in Today mode: [ Today | Week ] capsule is visible
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Week'), findsOneWidget);

      // Tap Mode switcher icon in header to switch to Month Agenda
      final modeSwitcher = find.byTooltip('Switch to month agenda');
      expect(modeSwitcher, findsOneWidget);
      await tester.tap(modeSwitcher);
      await pumpAsync(tester);

      // Verify that [ Agenda | List ] capsule is now displayed
      expect(find.text('Agenda'), findsOneWidget);
      expect(find.text('List'), findsOneWidget);

      // Tap Mode switcher icon again to return to daily view
      final returnSwitcher = find.byTooltip('Switch to daily schedule');
      expect(returnSwitcher, findsOneWidget);
      await tester.tap(returnSwitcher);
      await pumpAsync(tester);

      // Back in Today/Week view
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Week'), findsOneWidget);
    });

    testWidgets('2. Month Agenda groups items by date with headers, count badges, and cards', (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final targetDate = DateTime(2025, 1, 23, 10, 0);

      // Populate events and tasks matching GPT Image specifications
      await runDb(() async {
        // Thu, Jan 23: Event + High-Priority Task
        await scheduleRepo.upsertSchedule(
          title: 'Project sync meeting',
          startAtUtc: DateTime.utc(2025, 1, 23, 10, 0),
          endAtUtc: DateTime.utc(2025, 1, 23, 11, 0),
          isAllDay: false,
        );
        await taskRepo.upsertTask(
          title: 'Review app designs',
          dueAtUtc: DateTime.utc(2025, 1, 23, 15, 0),
          priority: kPriorityHigh,
        );

        // Fri, Jan 24: Team standup
        await scheduleRepo.upsertSchedule(
          title: 'Team standup',
          startAtUtc: DateTime.utc(2025, 1, 24, 10, 0),
          endAtUtc: DateTime.utc(2025, 1, 24, 10, 30),
          isAllDay: false,
        );

        // Mon, Jan 27: Sprint planning
        await scheduleRepo.upsertSchedule(
          title: 'Sprint planning',
          startAtUtc: DateTime.utc(2025, 1, 27, 11, 0),
          endAtUtc: DateTime.utc(2025, 1, 27, 12, 0),
          isAllDay: false,
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: targetDate));
      await pumpAsync(tester);

      // Switch to Month Agenda
      await tester.tap(find.byTooltip('Switch to month agenda'));
      await pumpAsync(tester);

      // Verify date section headers and badges
      expect(find.text('Thu, Jan 23'), findsOneWidget);
      expect(find.text('Fri, Jan 24'), findsOneWidget);
      expect(find.text('Mon, Jan 27'), findsOneWidget);

      // Verify event and task cards
      expect(find.text('Project sync meeting'), findsOneWidget);
      expect(find.text('Review app designs'), findsOneWidget);
      expect(find.text('Team standup'), findsOneWidget);
      expect(find.text('Sprint planning'), findsOneWidget);

      // Verify High priority badge on 'Review app designs'
      expect(find.text('High'), findsOneWidget);
    });

    testWidgets('3. Schedule List renders continuous chronological list with date prefixes', (tester) async {
      final targetDate = DateTime(2025, 1, 23, 10, 0);

      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Project sync meeting',
          startAtUtc: DateTime.utc(2025, 1, 23, 11, 0),
          endAtUtc: DateTime.utc(2025, 1, 23, 12, 0),
          isAllDay: false,
        );
        await scheduleRepo.upsertSchedule(
          title: 'Team standup',
          startAtUtc: DateTime.utc(2025, 1, 24, 10, 0),
          endAtUtc: DateTime.utc(2025, 1, 24, 10, 30),
          isAllDay: false,
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: targetDate));
      await pumpAsync(tester);

      // Switch to Month Agenda then List pill
      await tester.tap(find.byTooltip('Switch to month agenda'));
      await pumpAsync(tester);
      await tester.tap(find.text('List'));
      await pumpAsync(tester);

      // Verify continuous cards with date prefixes
      expect(find.text('Project sync meeting'), findsOneWidget);
      expect(find.text('Team standup'), findsOneWidget);
      expect(find.textContaining('Thu, Jan 23'), findsWidgets);
      expect(find.textContaining('Fri, Jan 24'), findsWidgets);
    });

    testWidgets('4. Empty Month Agenda & Schedule List show calm botanical empty state', (tester) async {
      // Month with no events
      final targetDate = DateTime(2025, 5, 1);
      await tester.pumpWidget(buildTestApp(initialDay: targetDate));
      await pumpAsync(tester);

      // Switch to Month Agenda
      await tester.tap(find.byTooltip('Switch to month agenda'));
      await pumpAsync(tester);

      // Verify empty state is rendered
      expect(find.byType(ScheduleEmptyStateView), findsOneWidget);

      // Switch to List mode
      await tester.tap(find.text('List'));
      await pumpAsync(tester);

      expect(find.byType(ScheduleEmptyStateView), findsOneWidget);
    });

    testWidgets('5. Responsive layout test at 320dp width without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final targetDate = DateTime(2025, 1, 23, 10, 0);
      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Long Responsive Project sync meeting title',
          startAtUtc: DateTime.utc(2025, 1, 23, 10, 0),
          endAtUtc: DateTime.utc(2025, 1, 23, 11, 0),
          isAllDay: false,
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: targetDate, surfaceSize: const Size(320, 640)));
      await pumpAsync(tester);

      // Switch to Month Agenda
      await tester.tap(find.byTooltip('Switch to month agenda'));
      await pumpAsync(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Long Responsive Project sync meeting title'), findsOneWidget);

      // Switch to List
      await tester.tap(find.text('List'));
      await pumpAsync(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Long Responsive Project sync meeting title'), findsOneWidget);
    });
  });
}
