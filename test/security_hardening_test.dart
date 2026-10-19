import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/views/settings/notification_center_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

/// Phase 2 hardening regressions for repository-level privacy boundaries that
/// were not covered by the Phase A suite: summary redaction, lock-transition
/// authorization, attachment scoping, relock/resume semantics, input hardening
/// and the notification-center display path.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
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
    await reminders.insert(
      ownerType: 'note',
      ownerId: 2,
      fireAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
    );
  });

  tearDownAll(() async {
    await drift.close();
    await fixture.close();
  });

  setUp(fixture.resetSession);

  test('locked summary is redacted and never throws; public summary is full',
      () async {
    final locked = await fixture.repo.getNoteSummary(2);
    expect(locked, isNotNull);
    expect(locked!.isLocked, isTrue);
    expect(locked.title, 'Locked note');
    expect(locked.contentPlain, isEmpty);
    expect(locked.contentJson, '[]');
    expect(locked.category, isEmpty);
    expect(locked.isPinned, isFalse);
    expect(locked.createdAt.millisecondsSinceEpoch, 0);
    expect(locked.updatedAt.millisecondsSinceEpoch, 0);

    final publicNote = await fixture.repo.getNoteSummary(1);
    expect(publicNote!.title, 'PUBLIC TITLE');
    expect(publicNote.contentPlain, 'PUBLIC BODY');
  });

  test('locking a public note requires changeLock authorization and fails closed',
      () async {
    final before = await fixture.repo.getNote(1);
    expect(before, isNotNull);
    expect(before!.isLocked, isFalse);

    await expectLater(
      fixture.repo.upsert(before.copyWith(isLocked: true)),
      throwsA(isA<NoteAccessDenied>()),
    );
    expect(await fixture.repo.isNoteLocked(1), isFalse);
  });

  test('attachment capability is scoped and does not grant the note body',
      () async {
    await fixture.authorization.authorize(
      noteIds: const [2],
      operation: NoteOperation.attachment,
      authenticate: () async => true,
    );

    final attachments = await fixture.repo.listAttachments(2);
    expect(attachments.single.name, 'PRIVATE FILE');
    expect(
      (await fixture.repo.getAttachmentsForNotes(const [1, 2]))[2],
      isNotNull,
    );
    await expectLater(
      fixture.repo.getNote(2),
      throwsA(isA<StateError>()),
    );
    expect(await fixture.repo.searchNotes('PRIVATE'), isEmpty);

    fixture.authorization.relock();
    expect(await fixture.repo.listAllAttachments(), isEmpty);
    await expectLater(
      fixture.repo.listAttachments(2),
      throwsA(isA<StateError>()),
    );
  });

  test('relock suspends access and resume only restores after authentication',
      () async {
    await fixture.authorization.authorize(
      noteIds: const [2],
      operation: NoteOperation.read,
      authenticate: () async => true,
    );
    expect(await fixture.repo.getNote(2), isNotNull);

    fixture.authorization.relock();
    await expectLater(
      fixture.repo.getNote(2),
      throwsA(isA<StateError>()),
    );

    final denied = await fixture.authorization.resume(() async => false);
    expect(denied, isFalse);
    await expectLater(
      fixture.repo.getNote(2),
      throwsA(isA<StateError>()),
    );

    final allowed = await fixture.authorization.resume(() async => true);
    expect(allowed, isTrue);
    expect(await fixture.repo.getNote(2), isNotNull);
  });

  test('empty and invalid note id sets never authorize', () async {
    final authorization = fixture.authorization;
    expect(
      await authorization.authorize(
        noteIds: const [],
        operation: NoteOperation.read,
        authenticate: () async => true,
      ),
      isFalse,
    );
    expect(
      await authorization.authorize(
        noteIds: const [-1],
        operation: NoteOperation.read,
        authenticate: () async => true,
      ),
      isFalse,
    );
  });

  test('malformed PIN input is rejected without throwing', () async {
    await fixture.lock.setPin('834729');
    expect(await fixture.lock.verifyPin('not-a-pin'), isFalse);
    expect(await fixture.lock.verifyPin(''), isFalse);
    expect(await fixture.lock.verifyPin('12345'), isFalse);
    expect(await fixture.lock.hasPin(), isTrue);
    expect(await fixture.lock.verifyPin('834729'), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('notification center redacts a locked-note reminder title',
      (tester) async {
    await tester.pumpWidget(
      fixture.app(
        const NotificationCenterScreen(),
        drift: drift,
        taskRepo: tasks,
        scheduleRepo: schedules,
        reminderRepo: reminders,
      ),
    );
    await pumpUntil(
      tester,
      () =>
          find.text('Locked note').evaluate().isNotEmpty ||
          find.text('No scheduled reminders.').evaluate().isNotEmpty,
    );
    expect(find.text('PRIVATE TITLE'), findsNothing);
    expect(find.textContaining('PRIVATE BODY'), findsNothing);
    expect(find.text('Locked note'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
