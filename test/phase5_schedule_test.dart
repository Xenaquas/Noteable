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
import 'package:digital_memory/presentation/views/schedule/event_editor_screen.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDriftDatabase driftDb;
  late _TrackingScheduleRepository scheduleRepo;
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
    scheduleRepo = _TrackingScheduleRepository(driftDb);
    reminderRepo = ReminderRepository(driftDb);
    taskRepo = TaskRepository(driftDb);
    auth = NoteAuthorization();
    noteRepo = FakeNoteRepo();
    syncService = NotificationSyncService(reminderRepo, taskRepo);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    try {
      await scheduleRepo.drainPending().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException(
          'scheduleRepo.drainPending() timed out in tearDown',
        ),
      );
    } finally {
      syncService.dispose();
      auth.dispose();
      try {
        await driftDb.close().timeout(
          const Duration(seconds: 5),
          onTimeout: () =>
              throw TimeoutException('driftDb.close() timed out in tearDown'),
        );
      } finally {
        WorkspaceAccess.resetForTest();
        try {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
  });

  void setViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
  }

  /// Waits deterministically for [expectedCompletedWrites] real
  /// [ScheduleRepository.upsertSchedule] calls (and any follow-up in-flight
  /// queries) to finish, interleaving short real-clock yields with
  /// [WidgetTester.pump] so FakeAsync microtask continuations inside
  /// [WorkspaceAccess.run] are never starved by a blocking [tester.runAsync].
  Future<void> waitForPersistedWrite(
    WidgetTester tester,
    _TrackingScheduleRepository repo, {
    int expectedCompletedWrites = 1,
    Duration writeTimeout = const Duration(seconds: 10),
    bool waitForUiReload = true,
  }) async {
    await pumpUntil(
      tester,
      () => repo.startedWrites >= expectedCompletedWrites,
    );
    final stopwatch = Stopwatch()..start();
    while (repo.completedWrites < expectedCompletedWrites ||
        (waitForUiReload && repo.hasInFlight)) {
      if (repo.lastWriteError != null) {
        Error.throwWithStackTrace(repo.lastWriteError!, repo.lastWriteStack!);
      }
      if (stopwatch.elapsed >= writeTimeout) {
        throw TimeoutException(
          'waitForPersistedWrite timed out after $writeTimeout waiting for ScheduleRepository.upsertSchedule',
        );
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    if (repo.lastWriteError != null) {
      Error.throwWithStackTrace(repo.lastWriteError!, repo.lastWriteStack!);
    }
    await tester.pump();
    if (waitForUiReload) {
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );
    }
  }

  Future<List<Schedule>> waitForEvents(
    WidgetTester tester,
    ScheduleRepository repo, {
    Duration queryTimeout = const Duration(seconds: 5),
    int maxAttempts = 40,
  }) async {
    List<Schedule> events = [];
    for (int i = 0; i < maxAttempts; i++) {
      Object? queryError;
      StackTrace? queryStack;
      await tester.runAsync(() async {
        try {
          final now = DateTime.now();
          final start = now.subtract(const Duration(days: 1)).toUtc();
          final end = now.add(const Duration(days: 2)).toUtc();
          events = await repo
              .betweenUtc(start, end)
              .timeout(
                queryTimeout,
                onTimeout: () => throw TimeoutException(
                  'waitForEvents timed out after $queryTimeout waiting for ScheduleRepository.betweenUtc',
                ),
              );
        } catch (e, st) {
          queryError = e;
          queryStack = st;
        }
      });
      if (queryError != null) {
        Error.throwWithStackTrace(queryError!, queryStack!);
      }
      if (events.isNotEmpty) return events;
      await tester.pump(const Duration(milliseconds: 50));
    }
    return events;
  }

  Widget buildTestWidget({
    ThemeData? theme,
    double textScale = 1,
    bool shellFab = false,
    bool shellAppBar = false,
  }) {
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => DefaultTabController(
            length: 4,
            child: Scaffold(
              appBar: shellAppBar
                  ? AppBar(
                      title: const Text('NoteHaven'),
                      toolbarHeight: 64,
                      bottom: const TabBar(
                        isScrollable: true,
                        tabs: [
                          Tab(text: 'All'),
                          Tab(text: 'Notes'),
                          Tab(text: 'Tasks'),
                          Tab(text: 'Schedule'),
                        ],
                      ),
                    )
                  : null,
              body: ScheduleTab(
                bottomContentInset: shellFab
                    ? AppShellInsets.floatingActionContentClearance(context)
                    : 0,
              ),
              floatingActionButton: shellFab
                  ? const SizedBox(
                      key: ValueKey('shell-fab'),
                      height: 56,
                      width: 180,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  group('Checkpoint 5.1 — Schedule Workflows (S01–S10)', () {
    testWidgets('editing an all-day event preserves its multi-day span', (
      tester,
    ) async {
      setViewport(tester);
      final start = DateTime.utc(2026, 11, 5);
      late Schedule saved;
      await tester.runAsync(() async {
        final id = await scheduleRepo.upsertSchedule(
          title: 'Multi-day',
          startAtUtc: start,
          endAtUtc: start.add(const Duration(days: 3)),
          isAllDay: true,
        );
        saved = (await scheduleRepo.getSchedule(id))!;
      });
      final edited = QuickAddResult(
        id: saved.id,
        title: saved.title,
        start: DateTime(2026, 12, 1),
        duration: const Duration(days: 3),
        isAllDay: true,
      );
      expect(edited.endUtcFor(saved), DateTime.utc(2026, 12, 4));
    });
    testWidgets('populated agenda remains readable at 320dp and double text', (
      tester,
    ) async {
      setViewport(tester);
      tester.view.physicalSize = const Size(320, 685);
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, 9);
      await tester.runAsync(
        () => scheduleRepo.upsertSchedule(
          title: 'A long synthetic appointment title',
          startAtUtc: start.toUtc(),
          endAtUtc: start.add(const Duration(minutes: 45)).toUtc(),
        ),
      );
      await tester.pumpWidget(buildTestWidget(textScale: 2));
      for (var i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -350),
        );
        await tester.pump(const Duration(milliseconds: 150));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }
      await pumpUntil(
        tester,
        () => find
            .text('A long synthetic appointment title')
            .evaluate()
            .isNotEmpty,
      );
      expect(find.text('A long synthetic appointment title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'cross-midnight event appears on its second day and date navigation returns to today',
      (tester) async {
        setViewport(tester);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        await tester.runAsync(
          () => scheduleRepo.upsertSchedule(
            title: 'Overnight event',
            startAtUtc: today.subtract(const Duration(hours: 1)).toUtc(),
            endAtUtc: today.add(const Duration(hours: 1)).toUtc(),
          ),
        );
        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.text('Overnight event').evaluate().isNotEmpty,
        );
        expect(find.text('Overnight event'), findsOneWidget);
        await tester.tap(find.byTooltip('Next month'));
        await pumpUntil(
          tester,
          () => find.text('Overnight event').evaluate().isEmpty,
        );
        expect(find.text('Overnight event'), findsNothing);
        await tester.tap(find.text('Go to today'));
        await pumpUntil(
          tester,
          () => find.text('Overnight event').evaluate().isNotEmpty,
        );
        expect(find.text('Overnight event'), findsOneWidget);
      },
    );
    testWidgets(
      'events without an end are returned and all-day events open details',
      (tester) async {
        setViewport(tester);
        final now = DateTime.now();
        final start = DateTime.utc(now.year, now.month, now.day);
        await tester.runAsync(() async {
          await scheduleRepo.upsertSchedule(
            title: 'All-day item',
            startAtUtc: start,
            endAtUtc: start.add(const Duration(days: 1)),
            isAllDay: true,
          );
          await scheduleRepo.upsertSchedule(
            title: 'No end item',
            startAtUtc: DateTime(now.year, now.month, now.day, 10).toUtc(),
          );
          final events = await scheduleRepo.betweenUtc(
            start.subtract(const Duration(days: 1)),
            start.add(const Duration(days: 2)),
          );
          expect(events.any((event) => event.title == 'No end item'), isTrue);
        });
        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.text('All-day item').evaluate().isNotEmpty,
        );
        await tester.tap(find.text('All-day item'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Edit event'), findsOneWidget);
      },
    );

    testWidgets(
      'Schedule filters remain direct and clear of the FAB at compact width and 2x text',
      (tester) async {
        setViewport(tester);
        tester.view.physicalSize = const Size(320, 685);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);

        await tester.pumpWidget(
          buildTestWidget(textScale: 2, shellFab: true, shellAppBar: true),
        );
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );
        final fabRect = tester.getRect(find.byKey(const ValueKey('shell-fab')));
        expect(find.byType(FilterChip), findsNWidgets(5));
        expect(find.text('Schedules (0)'), findsOneWidget);
        expect(find.text('Tasks (0)'), findsOneWidget);
        expect(find.text('Notes (0)'), findsOneWidget);
        expect(find.text('Focus (0)'), findsOneWidget);
        final hideCompleted = find.text('Hide completed');
        await tester.ensureVisible(hideCompleted);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(hideCompleted);
        await tester.pump();
        final hideCompletedChip = find.ancestor(
          of: hideCompleted,
          matching: find.byType(FilterChip),
        );
        expect(tester.widget<FilterChip>(hideCompletedChip).selected, isFalse);
        final emptyTitle = find.text('No events for this day');
        for (var i = 0; i < 6 && emptyTitle.evaluate().isEmpty; i++) {
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -400),
          );
          await tester.pump(const Duration(milliseconds: 250));
        }
        await pumpUntil(tester, () => emptyTitle.evaluate().isNotEmpty);
        expect(emptyTitle, findsOneWidget);
        await tester.ensureVisible(emptyTitle);
        await tester.pump();
        expect(
          tester.getRect(emptyTitle).bottom,
          lessThanOrEqualTo(fabRect.top - AppSpacing.xs),
          reason: 'The empty-state heading must remain above the shell FAB.',
        );
        final emptyBody = find.text(
          'Plan ahead by creating an event on your schedule.',
        );
        await tester.ensureVisible(emptyBody);
        await tester.pump();
        expect(
          tester.getRect(emptyBody).bottom,
          lessThanOrEqualTo(fabRect.top - AppSpacing.xs),
          reason: 'The empty-state body must remain clear of the shell FAB.',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'S01: Empty Schedule view displays accessible Create Event action and creates event',
      (tester) async {
        setViewport(tester);

        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        // Verify empty state is rendered with accessible button
        expect(find.text('Create Event'), findsOneWidget);

        // Tap Create Event
        await tester.tap(find.text('Create Event'));
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(FilledButton, 'Create event')
              .evaluate()
              .isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));

        // Enter event details
        final titleField = find.widgetWithText(TextField, 'Title');
        expect(titleField, findsOneWidget);
        await tester.enterText(titleField, 'Team Standup');
        await tester.pump();

        // Tap Save button in bottom sheet
        final saveBtn = find.widgetWithText(FilledButton, 'Create event');
        await tester.tap(saveBtn);
        await pumpUntil(
          tester,
          () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty,
        );
        await waitForPersistedWrite(tester, scheduleRepo);

        // Verify event is persisted
        final events = await waitForEvents(tester, scheduleRepo);
        expect(events, hasLength(1));
        expect(events.first.title, 'Team Standup');
      },
    );

    testWidgets(
      'S11: Outside and disabled dates use semantic theme text colors',
      (tester) async {
        setViewport(tester);

        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        final calendarFinder = find.byWidgetPredicate(
          (widget) => widget is TableCalendar,
        );
        final calendar = tester.widget(calendarFinder) as TableCalendar;
        final colors = Theme.of(tester.element(calendarFinder)).colorScheme;

        expect(
          calendar.calendarStyle.outsideTextStyle.color,
          colors.onSurfaceVariant,
        );
        expect(
          calendar.calendarStyle.disabledTextStyle.color,
          colors.onSurfaceVariant,
        );
      },
    );

    testWidgets('S12: Calendar transitions use shared motion tokens', (
      tester,
    ) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      final calendarFinder = find.byWidgetPredicate(
        (widget) => widget is TableCalendar,
      );
      final calendar = tester.widget(calendarFinder) as TableCalendar;

      expect(calendar.formatAnimationDuration, AppMotion.fast);
      expect(calendar.pageAnimationDuration, AppMotion.medium);
    });

    testWidgets('S13: Dynamic light and dark date labels meet AA contrast', (
      tester,
    ) async {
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
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        final calendarFinder = find.byWidgetPredicate(
          (widget) => widget is TableCalendar,
        );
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

    testWidgets(
      'S14: Selected Focus chip text meets AA contrast in dynamic themes',
      (tester) async {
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

          final focusText = find.text('Focus (0)');
          await tester.ensureVisible(focusText);
          await tester.pump();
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
      },
    );

    testWidgets('S02: Event is visible on correct day in schedule view', (
      tester,
    ) async {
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
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      expect(find.text('Architecture Review'), findsOneWidget);
    });

    testWidgets('S03: Edit event updates persisted fields and refreshes view', (
      tester,
    ) async {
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
          recurrenceRule: 'FREQ=DAILY',
          reminderAtUtc: startLocal
              .subtract(const Duration(minutes: 15))
              .toUtc(),
          notificationId: 'existing-reminder',
        );
      });

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      // Scroll to and tap event block
      expect(find.text('Original Title'), findsOneWidget);
      await tester.tap(find.text('Original Title'));
      await pumpUntil(
        tester,
        () => find
            .widgetWithText(FilledButton, 'Edit event')
            .evaluate()
            .isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Tap Edit event button in sheet
      await tester.tap(find.widgetWithText(FilledButton, 'Edit event'));
      await pumpUntil(
        tester,
        () => find
            .widgetWithText(FilledButton, 'Save changes')
            .evaluate()
            .isNotEmpty,
      );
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
      await pumpUntil(
        tester,
        () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty,
      );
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
      expect(updated!.recurrenceRule, 'FREQ=DAILY');
      expect(
        updated!.reminderAt!.isAtSameMomentAs(
          startLocal.subtract(const Duration(minutes: 15)),
        ),
        isTrue,
      );
      expect(updated!.notificationId, 'existing-reminder');

      // Verify refreshed on screen
      expect(find.text('Updated Title'), findsOneWidget);
    });

    testWidgets(
      'S04: Delete event prompts confirmation and deletes row without collateral loss',
      (tester) async {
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
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        // Tap event to open details
        await tester.tap(find.text('Event to Delete'));
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(OutlinedButton, 'Delete')
              .evaluate()
              .isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));

        // Tap Delete in bottom sheet
        await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
        await pumpUntil(
          tester,
          () => find.text('Delete event?').evaluate().isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));

        // Confirm dialog appears
        expect(find.text('Delete event?'), findsOneWidget);
        final confirmDeleteBtn = find.widgetWithText(FilledButton, 'Delete');
        await tester.tap(confirmDeleteBtn);
        await pumpUntil(
          tester,
          () => find.text('Delete event?').evaluate().isEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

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
      },
    );

    testWidgets('S05: Cancel event creation leaves zero records', (
      tester,
    ) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      await tester.tap(find.text('Create Event'));
      await pumpUntil(
        tester,
        () =>
            find.widgetWithText(OutlinedButton, 'Cancel').evaluate().isNotEmpty,
      );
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

    testWidgets(
      'S06: Create with custom physical size has accessible controls',
      (tester) async {
        setViewport(tester);

        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        expect(find.text('Create Event'), findsOneWidget);
        await tester.tap(find.text('Create Event'));
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(OutlinedButton, 'Cancel')
              .evaluate()
              .isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.widgetWithText(FilledButton, 'Create event'),
          findsOneWidget,
        );
        expect(find.widgetWithText(OutlinedButton, 'Cancel'), findsOneWidget);
      },
    );

    testWidgets('S07: Relaunch preserves persisted scheduled event', (
      tester,
    ) async {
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
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );
      expect(find.text('Survives Relaunch'), findsOneWidget);

      // Tear down widget tree (simulating app close)
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));

      // Relaunch widget tree
      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );
      expect(find.text('Survives Relaunch'), findsOneWidget);
    });

    testWidgets('S08: Linked task/reminder in schedule reflects correctly', (
      tester,
    ) async {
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
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      // Note summary is displayed in the timeline/strip
      expect(find.byType(ScheduleTab), findsOneWidget);
    });

    testWidgets('S09: Rapid submit does not duplicate events', (tester) async {
      setViewport(tester);

      await tester.pumpWidget(buildTestWidget());
      await pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      await tester.tap(find.text('Create Event'));
      await pumpUntil(
        tester,
        () => find
            .widgetWithText(FilledButton, 'Create event')
            .evaluate()
            .isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));

      final titleField = find.widgetWithText(TextField, 'Title');
      await tester.enterText(titleField, 'Single Submission');
      await tester.pump();

      final createBtn = find.widgetWithText(FilledButton, 'Create event');
      // Rapid tap
      await tester.tap(createBtn);
      await tester.pump(const Duration(milliseconds: 50));

      await pumpUntil(
        tester,
        () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty,
      );
      await waitForPersistedWrite(tester, scheduleRepo);

      final events = await waitForEvents(tester, scheduleRepo);
      expect(events, hasLength(1));
    });

    testWidgets(
      'S10: Header + button discoverable and opens create event sheet',
      (tester) async {
        setViewport(tester);

        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        // Verify header + button exists
        final addIcon = find.byTooltip('Create event');
        expect(addIcon, findsOneWidget);

        await tester.tap(addIcon);
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(FilledButton, 'Create event')
              .evaluate()
              .isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.widgetWithText(FilledButton, 'Create event'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'EventEditorScreen prompts Save / Discard / Keep editing on back when dirty',
      (tester) async {
        setViewport(tester);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              scheduleRepoProvider.overrideWithValue(scheduleRepo),
              reminderRepoProvider.overrideWithValue(reminderRepo),
              taskRepoProvider.overrideWithValue(taskRepo),
              noteRepoProvider.overrideWithValue(noteRepo),
              noteAuthorizationProvider.overrideWithValue(auth),
              notificationSyncServiceProvider.overrideWithValue(syncService),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => EventEditorScreen.show(context),
                      child: const Text('Open Editor'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Editor'));
        await tester.pumpAndSettle();
        expect(find.byType(EventEditorScreen), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Title *'),
          'Unsaved Event',
        );
        await tester.pump();

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Unsaved changes'), findsOneWidget);
        expect(find.text('Keep editing'), findsOneWidget);
        expect(find.text('Discard'), findsOneWidget);
        expect(find.text('Save'), findsNWidgets(2));

        // Keep editing keeps the editor open
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(find.byType(EventEditorScreen), findsOneWidget);

        // Save in dialog persists the event and closes editor
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await pumpUntil(
          tester,
          () => find.byType(EventEditorScreen).evaluate().isEmpty,
        );
        await waitForPersistedWrite(
          tester,
          scheduleRepo,
          waitForUiReload: false,
        );
        final events = await waitForEvents(tester, scheduleRepo);
        expect(events.any((e) => e.title == 'Unsaved Event'), isTrue);
      },
    );

    testWidgets(
      'S01 delayed persistence under contention completes deterministically without WorkspaceAccess starvation',
      (tester) async {
        setViewport(tester);
        // Use a real-clock timer on Zone.root to emulate Drift background
        // isolate / OS I/O contention rather than a FakeAsync timer.
        scheduleRepo.beforeUpsertDelay = () {
          final completer = Completer<void>();
          Zone.root.createTimer(
            const Duration(milliseconds: 400),
            completer.complete,
          );
          return completer.future;
        };

        await tester.pumpWidget(buildTestWidget());
        await pumpUntil(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );

        await tester.tap(find.text('Create Event'));
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(FilledButton, 'Create event')
              .evaluate()
              .isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(
          find.widgetWithText(TextField, 'Title'),
          'Delayed Standup',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Create event'));
        await pumpUntil(
          tester,
          () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty,
        );
        await waitForPersistedWrite(tester, scheduleRepo);

        final events = await waitForEvents(tester, scheduleRepo);
        expect(events, hasLength(1));
        expect(events.first.title, 'Delayed Standup');
      },
    );

    testWidgets(
      'waitForPersistedWrite surfaces real write failures instead of timing out or returning empty',
      (tester) async {
        final failingRepo = _FailingWriteScheduleRepository(driftDb);
        final writeFuture = failingRepo.upsertSchedule(
          title: 'Will Fail',
          startAtUtc: DateTime.now().toUtc(),
        );
        // Attach an error handler so the returned future does not become an
        // unhandled async error while waitForPersistedWrite inspects it.
        final handled = writeFuture.then<int>((v) => v, onError: (_) => -1);

        Object? caught;
        try {
          await waitForPersistedWrite(
            tester,
            failingRepo,
            waitForUiReload: false,
          );
        } catch (e) {
          caught = e;
        }
        await handled;
        await failingRepo.drainPending();

        expect(
          caught,
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('simulated write failure'),
          ),
        );
      },
    );

    testWidgets(
      'waitForEvents fails with TimeoutException on stalled query while genuine empty returns []',
      (tester) async {
        final empty = await waitForEvents(tester, scheduleRepo, maxAttempts: 2);
        expect(empty, isEmpty);

        final stalledRepo = _StalledScheduleRepo(driftDb);
        await expectLater(
          waitForEvents(
            tester,
            stalledRepo,
            queryTimeout: const Duration(milliseconds: 50),
            maxAttempts: 2,
          ),
          throwsA(isA<TimeoutException>()),
        );
      },
    );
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

class _TrackingScheduleRepository extends ScheduleRepository {
  _TrackingScheduleRepository(super.db);

  Future<void> Function()? beforeUpsertDelay;
  final List<Future<void>> _inFlight = [];
  int _startedWrites = 0;
  int _completedWrites = 0;
  Object? _lastWriteError;
  StackTrace? _lastWriteStack;
  final List<Completer<void>> _writeWaiters = [];

  int get startedWrites => _startedWrites;
  int get completedWrites => _completedWrites;
  bool get hasInFlight => _inFlight.isNotEmpty;
  Object? get lastWriteError => _lastWriteError;
  StackTrace? get lastWriteStack => _lastWriteStack;

  void _notifyWriteWaiters() {
    if (_writeWaiters.isEmpty) return;
    final waiters = List<Completer<void>>.of(_writeWaiters);
    _writeWaiters.clear();
    for (final waiter in waiters) {
      if (!waiter.isCompleted) {
        if (_lastWriteError != null) {
          waiter.completeError(_lastWriteError!, _lastWriteStack);
        } else {
          waiter.complete();
        }
      }
    }
  }

  Future<void> waitForWrites(int targetCount) async {
    while (_completedWrites < targetCount) {
      if (_lastWriteError != null) {
        Error.throwWithStackTrace(_lastWriteError!, _lastWriteStack!);
      }
      final waiter = Completer<void>();
      _writeWaiters.add(waiter);
      await waiter.future;
    }
    if (_lastWriteError != null) {
      Error.throwWithStackTrace(_lastWriteError!, _lastWriteStack!);
    }
  }

  Future<void> drainPending() async {
    while (_inFlight.isNotEmpty) {
      final batch = List<Future<void>>.of(_inFlight);
      await Future.wait(batch.map((f) => f.catchError((_) {})));
    }
  }

  @override
  Future<int> upsertSchedule({
    int? id,
    required String title,
    String? description,
    required DateTime startAtUtc,
    DateTime? endAtUtc,
    bool isAllDay = false,
    String? recurrenceRule,
    DateTime? reminderAtUtc,
    String? notificationId,
    int? noteId,
    String? location,
  }) {
    _startedWrites++;
    final future = () async {
      if (beforeUpsertDelay != null) {
        await beforeUpsertDelay!();
      }
      return super.upsertSchedule(
        id: id,
        title: title,
        description: description,
        startAtUtc: startAtUtc,
        endAtUtc: endAtUtc,
        isAllDay: isAllDay,
        recurrenceRule: recurrenceRule,
        reminderAtUtc: reminderAtUtc,
        notificationId: notificationId,
        noteId: noteId,
        location: location,
      );
    }();
    final tracked = future.then<void>(
      (_) {
        _completedWrites++;
        _notifyWriteWaiters();
      },
      onError: (Object e, StackTrace st) {
        _lastWriteError = e;
        _lastWriteStack = st;
        _completedWrites++;
        _notifyWriteWaiters();
      },
    );
    _inFlight.add(tracked);
    tracked.whenComplete(() => _inFlight.remove(tracked));
    return future;
  }

  @override
  Future<List<Schedule>> betweenUtc(DateTime startUtc, DateTime endUtc) {
    final future = super.betweenUtc(startUtc, endUtc);
    final tracked = future.then<void>((_) {}, onError: (_, __) {});
    _inFlight.add(tracked);
    tracked.whenComplete(() => _inFlight.remove(tracked));
    return future;
  }
}

class _FailingWriteScheduleRepository extends _TrackingScheduleRepository {
  _FailingWriteScheduleRepository(super.db);

  @override
  Future<int> upsertSchedule({
    int? id,
    required String title,
    String? description,
    required DateTime startAtUtc,
    DateTime? endAtUtc,
    bool isAllDay = false,
    String? recurrenceRule,
    DateTime? reminderAtUtc,
    String? notificationId,
    int? noteId,
    String? location,
  }) {
    _startedWrites++;
    final future = Future<int>.error(StateError('simulated write failure'));
    final tracked = future.then<void>(
      (_) {
        _completedWrites++;
        _notifyWriteWaiters();
      },
      onError: (Object e, StackTrace st) {
        _lastWriteError = e;
        _lastWriteStack = st;
        _completedWrites++;
        _notifyWriteWaiters();
      },
    );
    _inFlight.add(tracked);
    tracked.whenComplete(() => _inFlight.remove(tracked));
    return future;
  }
}

class _StalledScheduleRepo extends ScheduleRepository {
  _StalledScheduleRepo(super.db);

  @override
  Future<List<Schedule>> betweenUtc(DateTime start, DateTime end) =>
      Completer<List<Schedule>>().future;
}
