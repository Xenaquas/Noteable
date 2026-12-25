import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/widgets/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Task makeTask(
    int id,
    String title, {
    DateTime? dueLocal,
    bool completed = false,
    int priority = kPriorityMedium,
  }) => Task(
    id: id,
    title: title,
    isCompleted: completed,
    priority: priority,
    sortIndex: 0,
    dueAt: dueLocal?.toUtc(),
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 20),
  );

  NoteEntity makeNote(int id, {bool locked = false}) => NoteEntity(
    id: id,
    title: locked ? 'SYNTH_LOCKED_NOTE_$id' : 'SYNTH_PUBLIC_NOTE_$id',
    category: 'General',
    contentJson: '[]',
    contentPlain: locked ? 'SYNTH_SECRET_BODY' : 'Public note body',
    isLocked: locked,
    isPinned: false,
    createdAt: DateTime(2026, 12, 25),
    updatedAt: DateTime(2026, 12, 25),
  );

  Schedule makeAllDayUtc(
    int id,
    String title,
    int year,
    int month,
    int day, {
    DateTime? endUtc,
    int? noteId,
  }) => Schedule(
    id: id,
    title: title,
    startAt: DateTime.utc(year, month, day),
    endAt: endUtc,
    isAllDay: true,
    noteId: noteId,
    createdAt: DateTime.utc(2026, 12, 25),
    updatedAt: DateTime.utc(2026, 12, 25),
  );

  group('Phase 05A Slice (a): Local-Date Boundaries & Privacy', () {
    test(
      'filterFocusTodayTasks enforces exact local calendar boundaries without mutating tasks',
      () {
        final now = DateTime(2026, 12, 25, 19, 0);
        final todayStart = DateTime(2026, 12, 25, 0, 0);
        final todayLate = DateTime(2026, 12, 25, 23, 59);
        final tomorrowStart = DateTime(2026, 12, 26, 0, 0);
        final yesterdayLate = DateTime(2026, 12, 24, 23, 59);

        final input = [
          makeTask(1, 'Overdue active', dueLocal: yesterdayLate),
          makeTask(
            2,
            'Overdue completed (excluded)',
            dueLocal: yesterdayLate,
            completed: true,
          ),
          makeTask(3, 'Today midnight', dueLocal: todayStart),
          makeTask(4, 'Today 23:59', dueLocal: todayLate),
          makeTask(
            5,
            'Today completed (after active)',
            dueLocal: DateTime(2026, 12, 25, 10, 0),
            completed: true,
          ),
          makeTask(6, 'Tomorrow midnight (excluded)', dueLocal: tomorrowStart),
          makeTask(7, 'Undated task (excluded)'),
        ];

        final result = filterFocusTodayTasks(input, now);

        expect(result.map((t) => t.id).toList(), [1, 3, 4, 5]);
        // Negative control: never silently completes, reschedules, or deletes input tasks.
        expect(input.firstWhere((t) => t.id == 1).isCompleted, isFalse);
        expect(
          input.firstWhere((t) => t.id == 1).dueAt,
          equals(yesterdayLate.toUtc()),
        );
      },
    );

    test(
      'filterVisibleTodaySchedules keeps canonical UTC-midnight all-day events on their exact local calendar date and fails closed on locked links',
      () {
        final now = DateTime(2026, 12, 25, 9, 0);
        final auth = NoteAuthorization();
        addTearDown(auth.dispose);

        final notes = [makeNote(1), makeNote(2, locked: true)];
        final schedules = [
          makeAllDayUtc(10, 'Yesterday all-day', 2026, 12, 24),
          makeAllDayUtc(11, 'Today canonical UTC all-day', 2026, 12, 25),
          makeAllDayUtc(12, 'Tomorrow canonical UTC all-day', 2026, 12, 26),
          makeAllDayUtc(13, 'Two days out all-day', 2026, 12, 27),
          makeAllDayUtc(
            14,
            'SYNTH_LOCKED_ALLDAY_SECRET',
            2026,
            12,
            25,
            noteId: 2,
          ),
          makeAllDayUtc(
            15,
            'Multi-day ongoing all-day',
            2026,
            12,
            24,
            endUtc: DateTime.utc(2026, 12, 26),
            noteId: 1,
          ),
        ];

        final visible = filterVisibleTodaySchedules(
          schedules,
          notes,
          auth,
          now,
        );
        expect(visible.map((s) => s.id).toList(), [15, 11, 12]);
        expect(visible.any((s) => s.title.contains('SYNTH_LOCKED')), isFalse);
      },
    );
  });

  group(
    'Phase 05A Slice (a): Contextual Create, 48dp Targets & Responsive A11y',
    () {
      Widget buildHarness({
        required List<Schedule> schedules,
        VoidCallback? onCreateNote,
        VoidCallback? onCreateTask,
        VoidCallback? onCreateEvent,
        ThemeMode themeMode = ThemeMode.light,
        double textScale = 1.0,
        bool disableAnimations = false,
      }) {
        return ProviderScope(
          overrides: [
            homeTodaySchedulesProvider.overrideWith((_) async => schedules),
            tasksVmProvider.overrideWith(
              (ref) => TasksViewModel(
                ref.read(taskRepoProvider),
                ref.read(reminderRepoProvider),
                ref.read(notificationSyncServiceProvider),
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            darkTheme: ThemeData.dark(useMaterial3: true),
            themeMode: themeMode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: HomeDashboard(
                onOpenNote: (_) {},
                onOpenTaskEditor: ({task}) async {},
                onShowNotes: () {},
                onShowTasks: () {},
                onShowSchedule: () {},
                onCreateNote: onCreateNote ?? () {},
                onCreateTask: onCreateTask ?? () {},
                onCreateEvent: onCreateEvent,
                onOpenAttachments: () {},
                onOpenVault: () {},
                onRefresh: () async {},
              ),
            ),
          ),
        );
      }

      testWidgets(
        'empty Home/Today sections expose consistent 48dp contextual create actions and accurate Focus Today copy',
        (tester) async {
          var notesCreated = 0;
          var tasksCreated = 0;
          var eventsCreated = 0;

          await tester.pumpWidget(
            buildHarness(
              schedules: const [],
              onCreateNote: () => notesCreated++,
              onCreateTask: () => tasksCreated++,
              onCreateEvent: () => eventsCreated++,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Tasks due today or overdue appear here.'),
            findsOneWidget,
          );
          expect(
            find.text('No events scheduled for today or tomorrow.'),
            findsOneWidget,
          );

          final createNoteBtn = find.widgetWithText(
            FilledButton,
            'Create your first note',
          );
          final addTaskBtn = find.widgetWithText(TextButton, 'Add task');
          final addEventBtn = find.widgetWithText(TextButton, 'Add event');

          expect(
            tester.getSize(createNoteBtn).height,
            greaterThanOrEqualTo(48),
          );
          expect(tester.getSize(addTaskBtn).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(addEventBtn).height, greaterThanOrEqualTo(48));

          await tester.ensureVisible(createNoteBtn);
          await tester.tap(createNoteBtn);
          await tester.ensureVisible(addTaskBtn);
          await tester.tap(addTaskBtn);
          await tester.ensureVisible(addEventBtn);
          await tester.tap(addEventBtn);

          expect(notesCreated, 1);
          expect(tasksCreated, 1);
          expect(eventsCreated, 1);
        },
      );

      testWidgets(
        'Upcoming Schedule renders canonical UTC all-day label, screen-reader semantics, and clean responsive layouts (320dp 2x text + dark tablet)',
        (tester) async {
          final now = DateTime.now();
          final events = [
            makeAllDayUtc(
              1,
              'Quiet Journal Review',
              now.year,
              now.month,
              now.day,
            ),
            makeAllDayUtc(
              2,
              'Tomorrow Retreat',
              now.add(const Duration(days: 1)).year,
              now.add(const Duration(days: 1)).month,
              now.add(const Duration(days: 1)).day,
            ),
          ];

          // 1. Compact 320dp phone width + 2x text + reduced motion (Light).
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            buildHarness(
              schedules: events,
              onCreateEvent: () {},
              themeMode: ThemeMode.light,
              textScale: 2.0,
              disableAnimations: true,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Quiet Journal Review'), findsOneWidget);
          expect(find.text('All day'), findsOneWidget);
          expect(find.text('Tomorrow · All day'), findsOneWidget);
          expect(
            find.bySemanticsLabel('Quiet Journal Review, All day'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // 2. Landscape / tablet width (1024x768) in Dark theme.
          tester.view.physicalSize = const Size(1024, 768);
          await tester.pumpWidget(
            buildHarness(
              schedules: events,
              onCreateEvent: () {},
              themeMode: ThemeMode.dark,
              textScale: 1.0,
              disableAnimations: false,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Quiet Journal Review'), findsOneWidget);
          expect(find.text('Tomorrow · All day'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
