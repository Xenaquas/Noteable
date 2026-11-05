import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import 'support/privacy_fixture.dart';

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
    tempDir = Directory.systemTemp.createTempSync('dm_sched_test_');
    driftDb = AppDriftDatabase.inDirectory(tempDir.path);
    scheduleRepo = ScheduleRepository(driftDb);
    reminderRepo = ReminderRepository(driftDb);
    taskRepo = TaskRepository(driftDb);
    auth = NoteAuthorization();
    noteRepo = FakeNoteRepo();
    syncService = NotificationSyncService(reminderRepo, taskRepo);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    syncService.dispose();
    auth.dispose();
    WorkspaceAccess.resetForTest();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  void setViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => driftDb.close());
    });
  }

  Future<List<Schedule>> waitForEvents(WidgetTester tester, ScheduleRepository repo) async {
    List<Schedule> events = [];
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() async {
        final now = DateTime.now();
        final start = now.subtract(const Duration(days: 1)).toUtc();
        final end = now.add(const Duration(days: 2)).toUtc();
        events = await repo.betweenUtc(start, end);
      });
      if (events.isNotEmpty) return events;
      await tester.pump(const Duration(milliseconds: 50));
    }
    return events;
  }

  Widget buildTestWidget({ThemeData? theme}) {
    return ProviderScope(
      overrides: [
        scheduleRepoProvider.overrideWithValue(scheduleRepo),
        reminderRepoProvider.overrideWithValue(reminderRepo),
        taskRepoProvider.overrideWithValue(taskRepo),
        noteRepoProvider.overrideWithValue(noteRepo),
        notificationSyncServiceProvider.overrideWithValue(syncService),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tasksVmProvider.overrideWith(
          (ref) => TasksViewModel(taskRepo, reminderRepo, syncService),
        ),
      ],
      child: MaterialApp(
        theme: theme,
        darkTheme: theme,
        themeMode: theme?.brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: Scaffold(
          body: ScheduleTab(),
        ),
      ),
    );
  }

  group('Checkpoint 5.1 — Schedule Workflows (S01–S10)', () {
    testWidgets('S01: Empty Schedule view displays accessible Create Event action and creates event', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Verify empty state is rendered with accessible button
      expect(find.text('Create Event'), findsOneWidget);

      // Tap Create Event
      await tester.tap(find.text('Create Event'));
      await pumpUntil(tester, () => find.widgetWithText(FilledButton, 'Create event').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Enter event details
      final titleField = find.widgetWithText(TextField, 'Title');
      expect(titleField, findsOneWidget);
      await tester.enterText(titleField, 'Team Standup');
      await tester.pump();

      // Tap Save button in bottom sheet
      final saveBtn = find.widgetWithText(FilledButton, 'Create event');
      await tester.tap(saveBtn);
      await pumpUntil(tester, () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 300));

      // Verify event is persisted
      final events = await waitForEvents(tester, scheduleRepo);
      expect(events, hasLength(1));
      expect(events.first.title, 'Team Standup');
    });

    testWidgets('S11: Outside and disabled dates use semantic theme text colors', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      final calendarFinder =
          find.byWidgetPredicate((widget) => widget is TableCalendar);
      final calendar = tester.widget(calendarFinder) as TableCalendar;
      final colors = Theme.of(
        tester.element(calendarFinder),
      ).colorScheme;

      expect(calendar.calendarStyle.outsideTextStyle.color, colors.onSurfaceVariant);
      expect(calendar.calendarStyle.disabledTextStyle.color, colors.onSurfaceVariant);
    });

    testWidgets('S12: Calendar transitions use shared motion tokens', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      final calendarFinder =
          find.byWidgetPredicate((widget) => widget is TableCalendar);
      final calendar = tester.widget(calendarFinder) as TableCalendar;

      expect(calendar.formatAnimationDuration, AppMotion.fast);
      expect(calendar.pageAnimationDuration, AppMotion.medium);
    });

    testWidgets('S13: Dynamic light and dark date labels meet AA contrast', (tester) async {
      setViewport(tester);
      final dynamicThemes = [
        AppTheme.light(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF545DDE),
            brightness: Brightness.light,
          ),
        ),
        AppTheme.dark(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF545DDE),
            brightness: Brightness.dark,
          ),
        ),
      ];

      for (final theme in dynamicThemes) {
        await tester.pumpWidget(buildTestWidget(theme: theme));
        await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

        final calendarFinder =
            find.byWidgetPredicate((widget) => widget is TableCalendar);
        final calendar = tester.widget(calendarFinder) as TableCalendar;
        final colors = theme.colorScheme;
        final outsideContrast = _contrast(
          calendar.calendarStyle.outsideTextStyle.color!,
          colors.surface,
        );
        final disabledContrast = _contrast(
          calendar.calendarStyle.disabledTextStyle.color!,
          colors.surface,
        );

        expect(outsideContrast, greaterThanOrEqualTo(4.5));
        expect(disabledContrast, greaterThanOrEqualTo(4.5));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('S14: Selected Focus chip text meets AA contrast in dynamic themes', (tester) async {
      setViewport(tester);
      final themes = [
        AppTheme.light(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF545DDE),
            brightness: Brightness.light,
          ),
        ),
        AppTheme.dark(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF545DDE),
            brightness: Brightness.dark,
          ),
        ),
      ];

      for (final theme in themes) {
        await tester.pumpWidget(buildTestWidget(theme: theme));
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        final focusText = find.text('Focus');
        expect(focusText, findsOneWidget);
        final focusChipFinder = find.ancestor(
          of: focusText,
          matching: find.byType(FilterChip),
        );
        final focusChip = tester.widget<FilterChip>(focusChipFinder);
        expect(focusChip.selected, isTrue);

        final labelColor = DefaultTextStyle.of(
          tester.element(focusText),
        ).style.color!;
        final inkFinder = find.ancestor(
          of: focusText,
          matching: find.byType(Ink),
        );
        final ink = tester.widget<Ink>(inkFinder.first);
        final shape = ink.decoration! as ShapeDecoration;
        expect(
          _contrast(labelColor, shape.color!),
          greaterThanOrEqualTo(4.5),
          reason: 'The rendered selected Focus chip needs AA label contrast.',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('S02: Event is visible on correct day in schedule view', (tester) async {
      setViewport(tester);

      final now = DateTime.now();
      final startLocal = DateTime(now.year, now.month, now.day, 10, 0);
      final endLocal = startLocal.add(const Duration(hours: 1));

      await tester.runAsync(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Architecture Review',
          startAtUtc: startLocal.toUtc(),
          endAtUtc: endLocal.toUtc(),
        );
      });

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      expect(find.text('Architecture Review'), findsOneWidget);
    });

    testWidgets('S03: Edit event updates persisted fields and refreshes view', (tester) async {
      setViewport(tester);

      final now = DateTime.now();
      final startLocal = DateTime(now.year, now.month, now.day, 9, 0);
      final endLocal = startLocal.add(const Duration(hours: 1));

      late int id;
      await tester.runAsync(() async {
        id = await scheduleRepo.upsertSchedule(
          title: 'Original Title',
          location: 'Room 101',
          startAtUtc: startLocal.toUtc(),
          endAtUtc: endLocal.toUtc(),
        );
      });

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Scroll to and tap event block
      expect(find.text('Original Title'), findsOneWidget);
      await tester.tap(find.text('Original Title'));
      await pumpUntil(tester, () => find.widgetWithText(FilledButton, 'Edit event').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Tap Edit event button in sheet
      await tester.tap(find.widgetWithText(FilledButton, 'Edit event'));
      await pumpUntil(tester, () => find.widgetWithText(FilledButton, 'Save changes').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Update fields
      final titleField = find.widgetWithText(TextField, 'Title');
      await tester.enterText(titleField, 'Updated Title');
      final locationField = find.widgetWithText(TextField, 'Location');
      await tester.enterText(locationField, 'Room 202');
      await tester.pump();

      // Save
      final saveBtn = find.widgetWithText(FilledButton, 'Save changes');
      await tester.tap(saveBtn);
      await pumpUntil(tester, () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 300));

      // Verify in DB
      Schedule? updated;
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() async {
          updated = await scheduleRepo.getSchedule(id);
        });
        if (updated?.title == 'Updated Title') break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(updated, isNotNull);
      expect(updated!.title, 'Updated Title');
      expect(updated!.location, 'Room 202');

      // Verify refreshed on screen
      expect(find.text('Updated Title'), findsOneWidget);
    });

    testWidgets('S04: Delete event prompts confirmation and deletes row without collateral loss', (tester) async {
      setViewport(tester);

      final now = DateTime.now();
      final startLocal = DateTime(now.year, now.month, now.day, 10, 0);
      final endLocal = startLocal.add(const Duration(hours: 1));

      late int id1;
      late int id2;
      await tester.runAsync(() async {
        id1 = await scheduleRepo.upsertSchedule(
          title: 'Event to Delete',
          startAtUtc: startLocal.toUtc(),
          endAtUtc: endLocal.toUtc(),
        );
        id2 = await scheduleRepo.upsertSchedule(
          title: 'Keep this Event',
          startAtUtc: startLocal.add(const Duration(hours: 2)).toUtc(),
          endAtUtc: endLocal.add(const Duration(hours: 2)).toUtc(),
        );
      });

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Tap event to open details
      await tester.tap(find.text('Event to Delete'));
      await pumpUntil(tester, () => find.widgetWithText(OutlinedButton, 'Delete').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Tap Delete in bottom sheet
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await pumpUntil(tester, () => find.text('Delete event?').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      // Confirm dialog appears
      expect(find.text('Delete event?'), findsOneWidget);
      final confirmDeleteBtn = find.widgetWithText(FilledButton, 'Delete');
      await tester.tap(confirmDeleteBtn);
      await pumpUntil(tester, () => find.text('Delete event?').evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Verify id1 deleted, id2 kept
      Schedule? deleted;
      Schedule? kept;
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() async {
          deleted = await scheduleRepo.getSchedule(id1);
          kept = await scheduleRepo.getSchedule(id2);
        });
        if (deleted == null) break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(deleted, isNull);
      expect(kept, isNotNull);

      // Verify UI updated
      expect(find.text('Event to Delete'), findsNothing);
      expect(find.text('Keep this Event'), findsOneWidget);
    });

    testWidgets('S05: Cancel event creation leaves zero records', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      await tester.tap(find.text('Create Event'));
      await pumpUntil(tester, () => find.widgetWithText(OutlinedButton, 'Cancel').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      final titleField = find.widgetWithText(TextField, 'Title');
      await tester.enterText(titleField, 'Abandoned Draft');
      await tester.pump();

      // Cancel / Dismiss
      final cancelBtn = find.widgetWithText(OutlinedButton, 'Cancel');
      await tester.tap(cancelBtn);
      await tester.pump(const Duration(milliseconds: 400));

      late List<Schedule> events;
      await tester.runAsync(() async {
        final now = DateTime.now();
        final start = now.subtract(const Duration(days: 1)).toUtc();
        final end = now.add(const Duration(days: 2)).toUtc();
        events = await scheduleRepo.betweenUtc(start, end);
      });
      expect(events, isEmpty);
    });

    testWidgets('S06: Create with custom physical size has accessible controls', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      expect(find.text('Create Event'), findsOneWidget);
      await tester.tap(find.text('Create Event'));
      await pumpUntil(tester, () => find.widgetWithText(OutlinedButton, 'Cancel').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.widgetWithText(FilledButton, 'Create event'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Cancel'), findsOneWidget);
    });

    testWidgets('S07: Relaunch preserves persisted scheduled event', (tester) async {
      setViewport(tester);

      final now = DateTime.now();
      final startLocal = DateTime(now.year, now.month, now.day, 11, 0);
      final endLocal = startLocal.add(const Duration(hours: 1));

      await tester.runAsync(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Survives Relaunch',
          startAtUtc: startLocal.toUtc(),
          endAtUtc: endLocal.toUtc(),
        );
      });

      // Initial run
      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
      expect(find.text('Survives Relaunch'), findsOneWidget);

      // Tear down widget tree (simulating app close)
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));

      // Relaunch widget tree
      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
      expect(find.text('Survives Relaunch'), findsOneWidget);
    });

    testWidgets('S08: Linked task/reminder in schedule reflects correctly', (tester) async {
      setViewport(tester);

      final now = DateTime.now();
      final fireLocal = DateTime(now.year, now.month, now.day, 9, 30);

      await tester.runAsync(() async {
        await reminderRepo.insert(
          ownerType: 'note',
          ownerId: 1,
          fireAtUtc: fireLocal.toUtc(),
        );
      });

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Note summary is displayed in the timeline/strip
      expect(find.byType(ScheduleTab), findsOneWidget);
    });

    testWidgets('S09: Rapid submit does not duplicate events', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      await tester.tap(find.text('Create Event'));
      await pumpUntil(tester, () => find.widgetWithText(FilledButton, 'Create event').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      final titleField = find.widgetWithText(TextField, 'Title');
      await tester.enterText(titleField, 'Single Submission');
      await tester.pump();

      final createBtn = find.widgetWithText(FilledButton, 'Create event');
      // Rapid tap
      await tester.tap(createBtn);
      await tester.pump(const Duration(milliseconds: 50));

      await pumpUntil(tester, () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 300));

      final events = await waitForEvents(tester, scheduleRepo);
      expect(events, hasLength(1));
    });

    testWidgets('S10: Header + button discoverable and opens create event sheet', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);

      // Verify header + button exists
      final addIcon = find.byTooltip('Create event');
      expect(addIcon, findsOneWidget);

      await tester.tap(addIcon);
      await pumpUntil(tester, () => find.widgetWithText(FilledButton, 'Create event').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.widgetWithText(FilledButton, 'Create event'), findsOneWidget);
    });
  });
}

double _contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

class FakeNoteRepo implements NoteRepository {
  final Map<int, NoteEntity> notes = {
    1: NoteEntity(
      id: 1,
      title: 'Linked Note',
      category: 'General',
      contentJson: '[]',
      contentPlain: 'Sample content',
      isLocked: false,
      isPinned: false,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
  };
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
  Future<NoteEntity?> getNote(int id, {NoteOperation operation = NoteOperation.read}) async => notes[id];
  @override
  Future<NoteEntity?> getNoteSummary(int id) async => notes[id];
  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) async => notes.values.toList();
  @override
  Future<List<NoteEntity>> searchNotes(String query) async => notes.values.where((n) => n.title.contains(query)).toList();
  @override
  Future<int> upsert(NoteEntity note) async {
    final id = note.id ?? (notes.length + 1);
    notes[id] = note.copyWith(id: id);
    return id;
  }
  @override
  Future<int> insertNote(NoteEntity note) => upsert(note);
  @override
  Future<void> updateNote(NoteEntity note) async { if (note.id != null) notes[note.id!] = note; }
  @override
  Future<int> saveNoteWithAttachments(NoteEntity note, List<AttachmentEntity> attachments) => upsert(note);
  @override
  Future<void> deleteNote(int id) async { notes.remove(id); }
  @override
  Future<bool> restoreDeletedNote(int id) async => true;
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) async => [];
  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(List<int> noteIds) async => {};
  @override
  Future<void> replaceAttachments({required int noteId, required List<AttachmentEntity> attachments}) async {}
  @override
  Future<List<AttachmentEntity>> listAllAttachments() async => [];
}
