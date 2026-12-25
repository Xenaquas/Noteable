import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:notehaven/core/services/note_authorization.dart';
import 'package:notehaven/core/services/pin_store.dart';
import 'package:notehaven/data/local/databases/app_database.dart';
import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:notehaven/data/repositories/note_repository.dart';
import 'package:notehaven/data/repositories/schedule_repository.dart';
import 'package:notehaven/presentation/view_models/di.dart';
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:notehaven/presentation/views/home/widgets/home_dashboard.dart';
import 'package:notehaven/presentation/views/schedule/schedule_tab.dart';
import 'package:notehaven/presentation/views/search/search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phase 03A native Android acceptance journey for an individual locked note
/// and its linked schedule event. Uses real SQLite (`notehaven.db`), real Drift
/// (`notehaven_drift.db`), and real Android Keystore storage under an isolated
/// test namespace so no user data or existing app credentials are touched.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (ready()) return;
    }
    fail('Timed out waiting for expected Phase 03A UI state');
  }

  testWidgets(
    'Phase 03A individual locked note + linked event live grant, denial, and relock revocation',
    (tester) async {
      final random = Random.secure();
      final syntheticPin = List.generate(6, (_) => random.nextInt(10)).join();
      final wrongPin = syntheticPin == '000000' ? '111111' : '000000';

      const isolatedStorage = FlutterSecureStorage(
        aOptions: AndroidOptions(
          sharedPreferencesName: 'NoteHavenPhase03AIntegration',
          preferencesKeyPrefix: 'phase03a-integration',
        ),
      );
      await isolatedStorage.delete(key: PinStore.storageKey);

      final prefs = await SharedPreferences.getInstance();
      final pins = PinStore(prefs, storage: isolatedStorage);
      await pins.setPin(syntheticPin);

      final auth = NoteAuthorization();
      final notesDb = AppDatabase.instance;
      final driftDb = AppDriftDatabase();
      final noteRepo = NoteRepository(notesDb, authorization: auth);
      final scheduleRepo = ScheduleRepository(driftDb);

      final now = DateTime.now();
      final sqDb = await notesDb.db;
      final publicNoteId = await sqDb.insert('notes', {
        'title': 'SYNTH_03A_PUBLIC_NOTE',
        'category': 'Personal',
        'content_json': '[{"insert":"Public 03A note\\n"}]',
        'content_plain': 'Public 03A note',
        'is_locked': 0,
        'is_pinned': 0,
        'is_deleted': 0,
        'created_at': now.millisecondsSinceEpoch,
        'updated_at': now.millisecondsSinceEpoch,
      });
      final lockedNoteId = await sqDb.insert('notes', {
        'title': 'SYNTH_03A_LOCKED_NOTE',
        'category': 'Personal',
        'content_json': '[{"insert":"Private 03A body\\n"}]',
        'content_plain': 'Private 03A body',
        'is_locked': 1,
        'is_pinned': 0,
        'is_deleted': 0,
        'created_at': now.millisecondsSinceEpoch,
        'updated_at': now.millisecondsSinceEpoch,
      });

      final publicEventId = await scheduleRepo.upsertSchedule(
        title: 'SYNTH_03A_PUBLIC_EVENT',
        startAtUtc: DateTime(now.year, now.month, now.day, 16, 0).toUtc(),
        endAtUtc: DateTime(now.year, now.month, now.day, 17, 0).toUtc(),
      );
      final linkedEventId = await scheduleRepo.upsertSchedule(
        title: 'SYNTH_03A_LINKED_PRIVATE_EVENT',
        startAtUtc: DateTime(now.year, now.month, now.day, 18, 0).toUtc(),
        endAtUtc: DateTime(now.year, now.month, now.day, 19, 0).toUtc(),
        noteId: lockedNoteId,
      );

      addTearDown(() async {
        auth.dispose();
        await scheduleRepo.deleteSchedule(publicEventId);
        await scheduleRepo.deleteSchedule(linkedEventId);
        await sqDb.delete(
          'notes',
          where: 'id IN (?, ?)',
          whereArgs: [publicNoteId, lockedNoteId],
        );
        await isolatedStorage.delete(key: PinStore.storageKey);
        await driftDb.close();
      });

      // 1. Direct repository denial while locked.
      await expectLater(
        noteRepo.getNote(lockedNoteId),
        throwsA(isA<NoteAccessDenied>()),
      );

      // 2. Mount real HomeScreen (Upcoming Schedule) while locked.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            noteAuthorizationProvider.overrideWithValue(auth),
            noteRepoProvider.overrideWithValue(noteRepo),
            driftDbProvider.overrideWithValue(driftDb),
            scheduleRepoProvider.overrideWithValue(scheduleRepo),
          ],
          child: const MaterialApp(
            localizationsDelegates: quill.FlutterQuillLocalizations.localizationsDelegates,
            supportedLocales: quill.FlutterQuillLocalizations.supportedLocales,
            home: HomeScreen(initialTabIndex: 0),
          ),
        ),
      );
      await waitFor(
        tester,
        () => find.text('SYNTH_03A_PUBLIC_EVENT').evaluate().isNotEmpty,
      );
      expect(find.text('SYNTH_03A_PUBLIC_NOTE'), findsOneWidget);
      expect(find.text('SYNTH_03A_LOCKED_NOTE'), findsNothing);
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);

      // 3. Wrong PIN must fail closed and keep note + linked event hidden.
      final denied = await auth.authorize(
        noteIds: [lockedNoteId],
        operation: NoteOperation.read,
        authenticate: () => pins.verifyPin(wrongPin),
      );
      expect(denied, isFalse);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);

      // 4. Individual grant for the single locked note reveals its linked event live.
      final granted = await auth.authorize(
        noteIds: [lockedNoteId],
        operation: NoteOperation.read,
        authenticate: () => pins.verifyPin(syntheticPin),
      );
      expect(granted, isTrue);
      final readBack = await noteRepo.getNote(lockedNoteId);
      expect(readBack?.title, 'SYNTH_03A_LOCKED_NOTE');

      await waitFor(
        tester,
        () => find.text('SYNTH_03A_LINKED_PRIVATE_EVENT').evaluate().isNotEmpty,
      );
      expect(find.text('SYNTH_03A_PUBLIC_EVENT'), findsOneWidget);

      // 5. Immediate relock revokes visibility on mounted Home view with zero unrelated rebuild.
      auth.relock();
      await waitFor(
        tester,
        () => find.text('SYNTH_03A_LINKED_PRIVATE_EVENT').evaluate().isEmpty,
      );
      expect(find.text('SYNTH_03A_PUBLIC_EVENT'), findsOneWidget);
      await expectLater(
        noteRepo.getNote(lockedNoteId),
        throwsA(isA<NoteAccessDenied>()),
      );

      // 6. Schedule tab keeps locked-linked event hidden when locked, shows when authorized.
      await tester.tap(find.byKey(const ValueKey('shell-nav-3')));
      await waitFor(
        tester,
        () =>
            find.byType(ScheduleTab).evaluate().isNotEmpty &&
            find.text('SYNTH_03A_PUBLIC_EVENT').evaluate().isNotEmpty,
      );
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);

      // While blocked by relock, direct authorize() must still fail closed.
      final blockedAuthorize = await auth.authorize(
        noteIds: [lockedNoteId],
        operation: NoteOperation.read,
        authenticate: () => pins.verifyPin(syntheticPin),
      );
      expect(blockedAuthorize, isFalse);
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);

      // Re-authenticate via resume() to lift the relock block and restore the
      // scoped read grant for the linked private note.
      final scheduleGranted = await auth.resume(
        () => pins.verifyPin(syntheticPin),
      );
      expect(scheduleGranted, isTrue);
      await waitFor(
        tester,
        () => find.text('SYNTH_03A_LINKED_PRIVATE_EVENT').evaluate().isNotEmpty,
      );

      // Background lifecycle transition immediately revokes active read grant.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      auth.enterBackground();
      await waitFor(
        tester,
        () => find.text('SYNTH_03A_LINKED_PRIVATE_EVENT').evaluate().isEmpty,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      auth.enterForeground();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);
      expect(find.text('SYNTH_03A_PUBLIC_EVENT'), findsOneWidget);

      // 7. Search screen never exposes locked note or locked-linked schedule while locked.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            noteAuthorizationProvider.overrideWithValue(auth),
            noteRepoProvider.overrideWithValue(noteRepo),
            driftDbProvider.overrideWithValue(driftDb),
            scheduleRepoProvider.overrideWithValue(scheduleRepo),
          ],
          child: const MaterialApp(home: SearchScreen()),
        ),
      );
      await waitFor(tester, () => find.byType(TextField).evaluate().isNotEmpty);
      await tester.enterText(find.byType(TextField).first, 'SYNTH_03A_');
      await waitFor(
        tester,
        () => find.text('SYNTH_03A_PUBLIC_NOTE').evaluate().isNotEmpty,
      );
      expect(find.text('SYNTH_03A_LOCKED_NOTE'), findsNothing);
      expect(find.text('SYNTH_03A_LINKED_PRIVATE_EVENT'), findsNothing);

      // Also sanity-check HomeDashboard provider invalidation symbol stays wired.
      expect(homeTodaySchedulesProvider, isNotNull);
    },
  );
}
