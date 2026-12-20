import 'dart:async';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/domain/repositories/note_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/widgets/in_app_reminder_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotificationSyncService implements NotificationSyncService {
  final StreamController<ReminderAlert> _alerts =
      StreamController<ReminderAlert>.broadcast();
  final StreamController<NotificationTap> _taps =
      StreamController<NotificationTap>.broadcast();

  @override
  Stream<ReminderAlert> get foregroundAlerts => _alerts.stream;

  @override
  Stream<NotificationTap> get tapEvents => _taps.stream;

  @override
  Future<void> enterForeground() async {}

  @override
  Future<void> enterBackground() async {}

  void emitAlert(ReminderAlert alert) => _alerts.add(alert);

  void closeStreams() {
    _alerts.close();
    _taps.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScheduleRepo implements ScheduleRepository {
  _FakeScheduleRepo(this._schedules);

  final Map<int, Schedule> _schedules;

  @override
  Future<Schedule?> getSchedule(int id) async => _schedules[id];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNoteRepo implements NoteRepository {
  _FakeNoteRepo(this._notes);

  final Map<int, NoteEntity> _notes;
  Object? summaryError;

  @override
  Future<NoteEntity?> getNoteSummary(int id) async {
    final err = summaryError;
    if (err != null) throw err;
    final note = _notes[id];
    if (note == null) return null;
    return note.isLocked
        ? note.copyWith(title: 'Locked note', contentJson: '[]', contentPlain: '')
        : note;
  }

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  void notifyWorkspaceChanged() {}
  @override
  Future<int> createEmptyNote({String category = 'Personal'}) =>
      throw UnimplementedError();
  @override
  Future<void> deleteNote(int id) => throw UnimplementedError();
  @override
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  ) => throw UnimplementedError();
  @override
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  }) => throw UnimplementedError();
  @override
  Future<int> insertNote(NoteEntity note) => throw UnimplementedError();
  @override
  Future<bool> isNoteLocked(int id) => throw UnimplementedError();
  @override
  Future<List<AttachmentEntity>> listAllAttachments() =>
      throw UnimplementedError();
  @override
  Future<List<AttachmentEntity>> listAttachments(int noteId) =>
      throw UnimplementedError();
  @override
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false}) =>
      throw UnimplementedError();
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
  Future<List<NoteEntity>> searchNotes(String query) =>
      throw UnimplementedError();
  @override
  Future<void> updateNote(NoteEntity note) => throw UnimplementedError();
  @override
  Future<int> upsert(NoteEntity note) => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Schedule makeSchedule(int id, String title, {int? noteId}) => Schedule(
    id: id,
    title: title,
    startAt: DateTime.utc(2026, 12, 20, 10),
    endAt: DateTime.utc(2026, 12, 20, 11),
    isAllDay: false,
    noteId: noteId,
    createdAt: DateTime.utc(2026, 12, 20),
    updatedAt: DateTime.utc(2026, 12, 20),
  );

  NoteEntity makeNote(int id, {required bool locked}) => NoteEntity(
    id: id,
    title: locked ? 'SYNTH_PRIVATE_NOTE' : 'Public Note',
    category: 'General',
    contentJson: '[]',
    contentPlain: '',
    isLocked: locked,
    isPinned: false,
    createdAt: DateTime(2026, 12, 20),
    updatedAt: DateTime(2026, 12, 20),
  );

  testWidgets('InAppReminderHost redacts locked, missing, and errored note-linked schedule titles', (tester) async {
    final auth = NoteAuthorization();
    final notifyService = _FakeNotificationSyncService();
    final scheduleRepo = _FakeScheduleRepo({
      1: makeSchedule(1, 'Public Event'),
      2: makeSchedule(2, 'SYNTH_LOCKED_ALERT_TITLE', noteId: 20),
      3: makeSchedule(3, 'SYNTH_MISSING_ALERT_TITLE', noteId: 999),
    });
    final noteRepo = _FakeNoteRepo({20: makeNote(20, locked: true)});
    final navKey = GlobalKey<NavigatorState>();
    final fireAt = DateTime.utc(2026, 12, 20, 10);

    addTearDown(() {
      notifyService.closeStreams();
      auth.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteAuthorizationProvider.overrideWithValue(auth),
          notificationSyncServiceProvider.overrideWithValue(notifyService),
          scheduleRepoProvider.overrideWithValue(scheduleRepo),
          noteRepoProvider.overrideWithValue(noteRepo),
        ],
        child: MaterialApp(
          navigatorKey: navKey,
          home: InAppReminderHost(
            navigatorKey: navKey,
            child: const Scaffold(body: Text('Home')),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Public unlinked schedule shows its title.
    notifyService.emitAlert(
      ReminderAlert(ownerType: 'schedule', ownerId: 1, fireAt: fireAt),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text("Schedule 'Public Event' starts now!"), findsOneWidget);

    // 2. Locked-note schedule is redacted when unauthorized.
    notifyService.emitAlert(
      ReminderAlert(ownerType: 'schedule', ownerId: 2, fireAt: fireAt),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Event reminder starts now!'), findsOneWidget);
    expect(find.textContaining('SYNTH_LOCKED_ALERT_TITLE'), findsNothing);

    // 3. Granting read access reveals it; relock redacts immediately.
    await auth.authorize(
      noteIds: [20],
      operation: NoteOperation.read,
      authenticate: () async => true,
    );
    await tester.pump();
    expect(
      find.text("Schedule 'SYNTH_LOCKED_ALERT_TITLE' starts now!"),
      findsOneWidget,
    );

    auth.relock();
    await tester.pump();
    expect(find.text('Event reminder starts now!'), findsOneWidget);
    expect(find.textContaining('SYNTH_LOCKED_ALERT_TITLE'), findsNothing);

    // 4. Missing-note schedule is redacted fail-closed.
    notifyService.emitAlert(
      ReminderAlert(ownerType: 'schedule', ownerId: 3, fireAt: fireAt),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Event reminder starts now!'), findsOneWidget);
    expect(find.textContaining('SYNTH_MISSING_ALERT_TITLE'), findsNothing);

    // 5. Note summary error fails closed.
    noteRepo.summaryError = StateError('boom');
    notifyService.emitAlert(
      ReminderAlert(ownerType: 'schedule', ownerId: 2, fireAt: fireAt),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Event reminder starts now!'), findsOneWidget);
    expect(find.textContaining('SYNTH_LOCKED_ALERT_TITLE'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
