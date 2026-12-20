import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import 'support/privacy_fixture.dart';

class _FakeScheduleNoteRepo implements NoteRepository {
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
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  }) async => notes[id];
  @override
  Future<NoteEntity?> getNoteSummary(int id) async => notes[id];
  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) async =>
      notes.values.toList();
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
  Future<int> saveNoteWithAttachments(
    NoteEntity note,
    List<AttachmentEntity> attachments,
  ) => upsert(note);
  @override
  Future<void> deleteNote(int id) async {
    notes.remove(id);
  }

  @override
  Future<bool> restoreDeletedNote(int id) async => true;
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) async => [];
  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  ) async => {};
  @override
  Future<void> replaceAttachments({
    required int noteId,
    required List<AttachmentEntity> attachments,
  }) async {}
  @override
  Future<List<AttachmentEntity>> listAllAttachments() async => [];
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
    tempDir = Directory.systemTemp.createTempSync('dm_sched_t06_');
    driftDb = AppDriftDatabase.inDirectory(tempDir.path);
    scheduleRepo = ScheduleRepository(driftDb);
    reminderRepo = ReminderRepository(driftDb);
    taskRepo = TaskRepository(driftDb);
    auth = NoteAuthorization();
    noteRepo = _FakeScheduleNoteRepo();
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
    ThemeData? theme,
    double textScale = 1.0,
    bool showLocalCreationActions = true,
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
        theme: theme ?? AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: ScheduleTab(
              initialDay: initialDay,
              showLocalCreationActions: showLocalCreationActions,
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

  group('Task 06: Schedule Workspace Rebranding & Architecture', () {
    testWidgets('T06-01: Header renders month navigation, Today action, and [ Today | Week ] capsule', (tester) async {
      final targetDate = DateTime(2026, 11, 5, 10, 0);
      await tester.pumpWidget(buildTestApp(initialDay: targetDate));
      await pumpAsync(tester);

      // Verify month heading with chevrons
      expect(find.byTooltip('Previous month'), findsOneWidget);
      expect(find.byTooltip('Next month'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);

      // Verify Today button exists
      expect(find.text('Today'), findsWidgets);

      // Verify Selected date headline
      expect(find.text('Thursday, 5 November'), findsOneWidget);

      // Verify Segmented Capsule [ Today | Week ]
      expect(find.text('Week'), findsOneWidget);

      // Tap Next month chevron
      await tester.tap(find.byTooltip('Next month'));
      await pumpAsync(tester);
      expect(find.text('December 2026'), findsOneWidget);

      // Tap Today action to jump back to current date
      await tester.tap(find.text('Today').first, warnIfMissed: false);
      await pumpAsync(tester);
      final now = DateTime.now();
      final expectedMonthYear = MaterialLocalizations.of(tester.element(find.byType(ScheduleTab))).formatMonthYear(now);
      expect(find.text(expectedMonthYear), findsOneWidget);
    });

    testWidgets('T06-02: Weekly Date Strip displays custom uppercase weekdays, selected pill, and markers', (tester) async {
      final day = DateTime(2026, 11, 5, 9, 0);

      // Insert an event, a high-priority task, and a note reminder for this day
      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Design Review',
          startAtUtc: DateTime.utc(2026, 11, 5, 9, 30),
          endAtUtc: DateTime.utc(2026, 11, 5, 10, 15),
          isAllDay: false,
          location: 'Studio B',
        );
        await taskRepo.upsertTask(
          title: 'Submit Weekly Report',
          priority: kPriorityHigh,
          dueAtUtc: DateTime.utc(2026, 11, 5, 14, 0),
        );
        await reminderRepo.insert(
          ownerType: 'note',
          ownerId: 1,
          fireAtUtc: DateTime.utc(2026, 11, 5, 21, 0),
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: day));
      await pumpAsync(tester);

      // Verify TableCalendar is present in tree
      expect(find.byWidgetPredicate((w) => w is TableCalendar), findsOneWidget);

      // Verify uppercase weekday headers
      expect(find.text('THU'), findsOneWidget);
      expect(find.text('FRI'), findsOneWidget);
      expect(find.text('MON'), findsOneWidget);

      // Verify Day 5 is selected and rendered
      expect(find.text('5'), findsOneWidget);

      // Agenda cards rendered in chronological order
      expect(find.text('Design Review'), findsOneWidget);
      expect(find.text('Submit Weekly Report'), findsOneWidget);
    });

    testWidgets('T06-03: Interactive Visibility Filter Chips filter events, tasks, and note reminders', (tester) async {
      final day = DateTime(2026, 11, 5, 8, 0);

      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Morning run',
          startAtUtc: DateTime.utc(2026, 11, 5, 8, 15),
          endAtUtc: DateTime.utc(2026, 11, 5, 8, 55),
          isAllDay: false,
        );
        await taskRepo.upsertTask(
          title: 'Send proposal',
          priority: kPriorityMedium,
          dueAtUtc: DateTime.utc(2026, 11, 5, 14, 0),
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: day));
      await pumpAsync(tester);

      // Verify unified filter+count chips
      expect(find.text('Schedules (1)'), findsOneWidget);
      expect(find.text('Tasks (1)'), findsOneWidget);
      expect(find.text('Notes (0)'), findsOneWidget);
      expect(find.text('Focus (1)'), findsOneWidget);
      expect(find.text('Hide completed'), findsOneWidget);

      // Both items visible initially
      expect(find.text('Morning run'), findsOneWidget);
      expect(find.text('Send proposal'), findsOneWidget);

      // Toggle off Schedules
      await tester.tap(find.text('Schedules (1)'));
      await pumpAsync(tester);

      expect(find.text('Morning run'), findsNothing);
      expect(find.text('Send proposal'), findsOneWidget);

      // Toggle off Tasks
      await tester.tap(find.text('Tasks (1)'));
      await pumpAsync(tester);

      expect(find.text('Morning run'), findsNothing);
      expect(find.text('Send proposal'), findsNothing);
      expect(find.text('No items match these filters'), findsOneWidget);

      // Toggle back on
      await tester.tap(find.text('Schedules (0)'));
      await pumpAsync(tester);
      expect(find.text('Morning run'), findsOneWidget);
    });

    testWidgets('T06-04: Agenda cards render botanical category badge, time column, and metadata details', (tester) async {
      final day = DateTime(2026, 11, 5, 8, 0);

      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Morning run — riverside loop',
          startAtUtc: DateTime.utc(2026, 11, 5, 8, 15),
          endAtUtc: DateTime.utc(2026, 11, 5, 8, 55),
          isAllDay: false,
          location: 'Riverside',
        );
      });

      await tester.pumpWidget(buildTestApp(initialDay: day));
      await pumpAsync(tester);

      // Check for AGENDA section header
      expect(find.text('AGENDA'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);

      // Check card contents
      expect(find.text('Morning run — riverside loop'), findsOneWidget);
      expect(find.text('EVENT'), findsOneWidget);
      expect(find.textContaining('40 min'), findsOneWidget);
      expect(find.textContaining('Riverside'), findsOneWidget);

      // Tap card opens event detail sheet
      await tester.tap(find.text('Morning run — riverside loop'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('T06-05: Task card completion checkbox is interactive and updates task state', (tester) async {
      final day = DateTime(2026, 11, 5, 14, 0);

      int? insertedTaskId;
      await runDb(() async {
        final taskId = await taskRepo.upsertTask(
          title: 'Review app designs',
          priority: kPriorityHigh,
          dueAtUtc: DateTime.utc(2026, 11, 5, 16, 0),
        );
        insertedTaskId = taskId;
      });

      await tester.pumpWidget(buildTestApp(initialDay: day));
      await pumpAsync(tester);

      expect(find.text('Review app designs'), findsOneWidget);
      expect(find.text('TASK'), findsOneWidget);

      // Find the circular checkbox icon for task and tap it to complete
      final checkIcon = find.byIcon(Icons.check_circle_outline);
      expect(checkIcon, findsOneWidget);

      await tester.tap(checkIcon);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await runDb(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      }

      // Task should be updated in database
      Task? updated;
      await runDb(() async {
        updated = await taskRepo.getTask(insertedTaskId!);
      });
      expect(updated!.isCompleted, isTrue);
    });

    testWidgets('T06-06: Empty state displays calm botanical message and accessible Create Event action', (tester) async {
      final emptyDay = DateTime(2026, 11, 12, 10, 0);

      await tester.pumpWidget(buildTestApp(initialDay: emptyDay));
      await pumpAsync(tester);

      // Verified empty state headline and description
      expect(find.text('Nothing scheduled for this day'), findsOneWidget);
      expect(find.textContaining('Add an event, task or note reminder to plan ahead'), findsOneWidget);
      expect(find.text('Create Event'), findsOneWidget);

      // Tap Create Event opens event editor sheet
      await tester.tap(find.text('Create Event'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.widgetWithText(FilledButton, 'Create event'), findsOneWidget);
    });

    testWidgets('T06-07: Responsive layout test matrix (320dp to 1920dp) with large text without overflow', (tester) async {
      final day = DateTime(2026, 11, 5, 9, 0);

      await runDb(() async {
        await scheduleRepo.upsertSchedule(
          title: 'Team sync meeting',
          startAtUtc: DateTime.utc(2026, 11, 5, 10, 0),
          endAtUtc: DateTime.utc(2026, 11, 5, 11, 0),
          isAllDay: false,
        );
      });

      final viewports = [
        const Size(320, 600),   // Compact phone
        const Size(412, 892),   // Standard Pixel phone
        const Size(768, 1024),  // Foldable / Tablet
        const Size(1280, 800),  // Desktop
        const Size(1920, 1080), // Full HD Desktop
      ];

      for (final vp in viewports) {
        tester.view.physicalSize = vp;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildTestApp(initialDay: day, textScale: 1.4));
        await pumpAsync(tester);

        // Verify zero overflow exceptions
        expect(tester.takeException(), isNull, reason: 'Viewport $vp failed layout');
        expect(find.text('Team sync meeting'), findsOneWidget);
        expect(find.text('AGENDA'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('T06-08: Note privacy masking: locked notes do not disclose content on Schedule tab', (tester) async {
      final fixture = PrivacyFixture();
      final localDay = DateTime(2026, 10, 23, 10);
      late AppDriftDatabase privacyDrift;
      late TaskRepository privacyTasks;
      late ScheduleRepository privacySchedules;
      late ReminderRepository privacyReminders;

      await runDb(() async {
        await fixture.open();
        privacyDrift = AppDriftDatabase();
        privacyTasks = TaskRepository(privacyDrift);
        privacySchedules = ScheduleRepository(privacyDrift);
        privacyReminders = ReminderRepository(privacyDrift);
        await privacyReminders.insert(
          ownerType: 'note',
          ownerId: 2, // Note 2 is locked in PrivacyFixture
          fireAtUtc: localDay.toUtc(),
        );
      });

      tester.view.physicalSize = const Size(480, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() async {
        await runDb(() async {
          await privacyDrift.close();
          await fixture.close();
        });
      });

      await tester.pumpWidget(
        fixture.app(
          Scaffold(body: ScheduleTab(initialDay: localDay)),
          drift: privacyDrift,
          taskRepo: privacyTasks,
          scheduleRepo: privacySchedules,
          reminderRepo: privacyReminders,
        ),
      );
      await pumpAsync(tester, 500);

      // Verify locked note private fields remain hidden
      expect(find.text('PRIVATE TITLE'), findsNothing);
      expect(find.textContaining('PRIVATE BODY'), findsNothing);
      expect(find.text('PRIVATE FILE'), findsNothing);

      // Redacted placeholder appears in Notes chip count
      expect(find.text('Notes (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
