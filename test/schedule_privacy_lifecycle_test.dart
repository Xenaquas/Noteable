import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/schedule_privacy.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  Schedule event(int id, String title, DateTime start, {int? noteId}) =>
      Schedule(
        id: id,
        title: title,
        startAt: start.toUtc(),
        endAt: start.add(const Duration(hours: 1)).toUtc(),
        isAllDay: false,
        noteId: noteId,
        createdAt: DateTime.utc(2026, 12, 20),
        updatedAt: DateTime.utc(2026, 12, 20),
      );

  test('isScheduleVisible fails closed on loading, error, missing, and locked notes', () async {
    final auth = NoteAuthorization();
    addTearDown(auth.dispose);

    final notesById = {1: note(1), 2: note(2, locked: true)};
    final now = DateTime(2026, 12, 20, 9);
    final unlinked = event(1, 'Public unlinked', now);
    final publicLinked = event(2, 'Public linked', now, noteId: 1);
    final lockedLinked = event(3, 'SYNTH_LOCKED_EVENT', now, noteId: 2);
    final missingLinked = event(4, 'SYNTH_MISSING_EVENT', now, noteId: 999);

    expect(isScheduleVisible(unlinked, notesById, auth), isTrue);
    expect(isScheduleVisible(publicLinked, notesById, auth), isTrue);
    expect(isScheduleVisible(lockedLinked, notesById, auth), isFalse);
    expect(isScheduleVisible(missingLinked, notesById, auth), isFalse);

    // Loading & error fail closed for all linked schedules, keep unlinked visible.
    expect(
      isScheduleVisible(publicLinked, notesById, auth, notesLoading: true),
      isFalse,
    );
    expect(
      isScheduleVisible(unlinked, notesById, auth, notesLoading: true),
      isTrue,
    );
    expect(
      isScheduleVisible(
        publicLinked,
        notesById,
        auth,
        notesError: StateError('load failed'),
      ),
      isFalse,
    );
    expect(
      isScheduleVisible(
        unlinked,
        notesById,
        auth,
        notesError: StateError('load failed'),
      ),
      isTrue,
    );

    // Granting read access reveals the locked-linked event; relock hides it.
    await auth.authorize(
      noteIds: [2],
      operation: NoteOperation.read,
      authenticate: () async => true,
    );
    expect(isScheduleVisible(lockedLinked, notesById, auth), isTrue);

    auth.relock();
    expect(isScheduleVisible(lockedLinked, notesById, auth), isFalse);
  });

  group('ScheduleTab linked-schedule privacy lifecycle', () {
    final fixture = PrivacyFixture();
    final localDay = DateTime(2026, 12, 20, 10);
    late AppDriftDatabase drift;
    late TaskRepository tasks;
    late ScheduleRepository schedules;
    late ReminderRepository reminders;

    setUpAll(() async {
      await fixture.open();
      drift = AppDriftDatabase();
      tasks = TaskRepository(drift);
      schedules = ScheduleRepository(drift);
      reminders = ReminderRepository(drift);

      // Unlinked public event.
      await schedules.upsertSchedule(
        title: 'Public Dentist',
        startAtUtc: localDay.toUtc(),
        endAtUtc: localDay.add(const Duration(hours: 1)).toUtc(),
      );
      // Linked to public note 1.
      await schedules.upsertSchedule(
        title: 'Public Note Event',
        startAtUtc: localDay.add(const Duration(hours: 1)).toUtc(),
        endAtUtc: localDay.add(const Duration(hours: 2)).toUtc(),
        noteId: 1,
      );
      // Linked to locked note 2.
      await schedules.upsertSchedule(
        title: 'SYNTH_LOCKED_SCHEDULE',
        startAtUtc: localDay.add(const Duration(hours: 2)).toUtc(),
        endAtUtc: localDay.add(const Duration(hours: 3)).toUtc(),
        noteId: 2,
      );
      // Linked to missing/stale note 999.
      await schedules.upsertSchedule(
        title: 'SYNTH_MISSING_SCHEDULE',
        startAtUtc: localDay.add(const Duration(hours: 3)).toUtc(),
        endAtUtc: localDay.add(const Duration(hours: 4)).toUtc(),
        noteId: 999,
      );
    });

    tearDownAll(() async {
      await drift.close();
      await fixture.close();
    });

    testWidgets(
      'hides locked and missing-note schedules and updates synchronously on authorize/relock',
      (tester) async {
        tester.view.physicalSize = const Size(480, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Future<void> pumpLoad() async {
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
          }
        }

        await tester.pumpWidget(
          fixture.app(
            Scaffold(body: ScheduleTab(initialDay: localDay)),
            drift: drift,
            taskRepo: tasks,
            scheduleRepo: schedules,
            reminderRepo: reminders,
          ),
        );
        await pumpLoad();

        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .whereType<String>()
            .toList();
        expect(texts, isNotEmpty);
        expect(find.text('Schedules (2)'), findsOneWidget, reason: 'Rendered: $texts');
        expect(find.text('Public Dentist', skipOffstage: false), findsWidgets);
        expect(find.text('Public Note Event', skipOffstage: false), findsWidgets);
        expect(find.text('SYNTH_LOCKED_SCHEDULE', skipOffstage: false), findsNothing);
        expect(find.text('SYNTH_MISSING_SCHEDULE', skipOffstage: false), findsNothing);

        // Authorize read access on locked note 2 -> appears without reload.
        final granted = await fixture.authorization.authorize(
          noteIds: [2],
          operation: NoteOperation.read,
          authenticate: () async => true,
        );
        expect(granted, isTrue);
        await tester.pump();
        expect(find.text('Schedules (3)'), findsOneWidget);
        expect(find.text('SYNTH_LOCKED_SCHEDULE', skipOffstage: false), findsWidgets);
        expect(find.text('SYNTH_MISSING_SCHEDULE', skipOffstage: false), findsNothing);

        // Relock -> PrivacyHost shields the navigator AND ScheduleTab redacts
        // its filtered schedule map synchronously without reload.
        fixture.authorization.relock();
        await tester.pump();
        expect(find.text('NoteHaven is locked'), findsOneWidget);
        expect(find.text('SYNTH_LOCKED_SCHEDULE'), findsNothing);
        expect(find.text('Schedules (2)', skipOffstage: false), findsOneWidget);
        expect(
          find.text('SYNTH_LOCKED_SCHEDULE', skipOffstage: false),
          findsNothing,
        );
        expect(
          find.text('Public Dentist', skipOffstage: false),
          findsWidgets,
        );
        expect(
          find.text('Public Note Event', skipOffstage: false),
          findsWidgets,
        );

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
