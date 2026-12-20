import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/views/home/widgets/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  NoteEntity note(int id, {bool locked = false}) => NoteEntity(
    id: id,
    title: locked ? 'Private $id' : 'Public $id',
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
    DateTime? end,
    bool allDay = false,
    int? noteId,
  }) => Schedule(
    id: id,
    title: title,
    startAt: start.toUtc(),
    endAt: end?.toUtc(),
    isAllDay: allDay,
    noteId: noteId,
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 20),
  );

  test('filterVisibleTodaySchedules enforces local boundaries, all-day order, and locked-note exclusion', () async {
    final now = DateTime(2026, 12, 20, 10, 0);
    final auth = NoteAuthorization();
    addTearDown(auth.dispose);

    final notes = [note(1), note(2, locked: true)];
    final schedules = [
      event(1, 'Yesterday', DateTime(2026, 12, 19, 9), end: DateTime(2026, 12, 19, 10)),
      event(2, 'Today timed', DateTime(2026, 12, 20, 14), end: DateTime(2026, 12, 20, 15)),
      event(3, 'Today all-day', DateTime(2026, 12, 20), allDay: true),
      event(4, 'Tomorrow timed', DateTime(2026, 12, 21, 9), end: DateTime(2026, 12, 21, 10)),
      event(5, 'Day after tomorrow', DateTime(2026, 12, 22, 9)),
      event(6, 'Locked note event', DateTime(2026, 12, 20, 11), noteId: 2),
      event(7, 'Public note event', DateTime(2026, 12, 20, 12), noteId: 1),
      event(8, 'Ongoing multi-day all-day', DateTime(2026, 12, 19), end: DateTime(2026, 12, 21), allDay: true),
    ];

    final hidden = filterVisibleTodaySchedules(schedules, notes, auth, now);
    expect(hidden.map((e) => e.id).toList(), [8, 3, 7, 2]);
    expect(hidden.any((e) => e.id == 6), isFalse);

    await auth.authorize(
      noteIds: [2],
      operation: NoteOperation.read,
      authenticate: () async => true,
    );
    final authorized = filterVisibleTodaySchedules(schedules, notes, auth, now);
    expect(authorized.any((e) => e.id == 6), isTrue);
    expect(authorized.length, 4);

    // Revoking authorization immediately hides the private-linked event again.
    auth.relock();
    final revoked = filterVisibleTodaySchedules(schedules, notes, auth, now);
    expect(revoked.any((e) => e.id == 6), isFalse);
  });

  test('filterVisibleTodaySchedules fails closed on loading, error, and unknown linked notes', () async {
    final now = DateTime(2026, 12, 20, 10, 0);
    final auth = NoteAuthorization();
    addTearDown(auth.dispose);

    final notes = [note(1), note(2, locked: true)];
    final schedules = [
      event(1, 'Unlinked event', DateTime(2026, 12, 20, 9)),
      event(2, 'Public linked event', DateTime(2026, 12, 20, 10), noteId: 1),
      event(3, 'Locked linked event', DateTime(2026, 12, 20, 11), noteId: 2),
      event(4, 'Unknown linked event', DateTime(2026, 12, 20, 12), noteId: 999),
    ];

    // Unresolved note ID (999) is hidden even when notes are loaded.
    final resolved = filterVisibleTodaySchedules(schedules, notes, auth, now);
    expect(resolved.map((e) => e.id).toList(), [1, 2]);

    // While notes are loading, all note-linked events are hidden; unlinked stays visible.
    final loading = filterVisibleTodaySchedules(
      schedules,
      notes,
      auth,
      now,
      notesLoading: true,
    );
    expect(loading.map((e) => e.id).toList(), [1]);

    // When notes failed to load, all note-linked events are hidden; unlinked stays visible.
    final errored = filterVisibleTodaySchedules(
      schedules,
      notes,
      auth,
      now,
      notesError: StateError('notes load failed'),
    );
    expect(errored.map((e) => e.id).toList(), [1]);
  });

  testWidgets('Upcoming Schedule renders populated events and All events action', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var scheduleOpened = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeTodaySchedulesProvider.overrideWith(
            (_) async => [
              event(1, 'Journal day', today, allDay: true),
              event(2, 'Dentist', today.add(const Duration(days: 1, hours: 9))),
              event(
                3,
                'Unresolved private title',
                today.add(const Duration(hours: 11)),
                noteId: 404,
              ),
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
              onShowSchedule: () => scheduleOpened++,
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

    expect(find.text('Upcoming Schedule'), findsOneWidget);
    expect(find.text('Journal day'), findsOneWidget);
    expect(find.text('All day'), findsOneWidget);
    expect(find.text('Dentist'), findsOneWidget);
    expect(find.textContaining('Tomorrow ·'), findsOneWidget);
    // Fail-closed: unresolved noteId 404 must never leak its title.
    expect(find.text('Unresolved private title'), findsNothing);

    await tester.ensureVisible(find.text('All events'));
    await tester.tap(find.text('All events'));
    expect(scheduleOpened, 1);
  });

  testWidgets('Upcoming Schedule renders empty state cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeTodaySchedulesProvider.overrideWith((_) async => const []),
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
    expect(
      find.text('No events scheduled for today or tomorrow.'),
      findsOneWidget,
    );
  });

  testWidgets('Upcoming Schedule renders error state and retries', (tester) async {
    var attempts = 0;
    final today = DateTime.now();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeTodaySchedulesProvider.overrideWith((_) async {
            attempts++;
            if (attempts == 1) {
              throw StateError('simulated schedule failure');
            }
            return [event(1, 'Recovered event', today)];
          }),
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
    expect(find.text('Schedule could not be loaded.'), findsOneWidget);
    final retryFinder = find.descendant(
      of: find.ancestor(
        of: find.text('Schedule could not be loaded.'),
        matching: find.byType(Row),
      ),
      matching: find.text('Retry'),
    );
    await tester.ensureVisible(retryFinder);
    await tester.tap(retryFinder);
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Recovered event'), findsOneWidget);
  });
}
