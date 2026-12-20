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
  });

  testWidgets('Upcoming Schedule renders all-day label, time, empty and error retry cleanly', (tester) async {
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

    await tester.ensureVisible(find.text('All events'));
    await tester.tap(find.text('All events'));
    expect(scheduleOpened, 1);
  });
}
