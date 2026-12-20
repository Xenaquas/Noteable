import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/views/home/locked_notes_page.dart';
import 'package:digital_memory/presentation/views/home/widgets/locked_vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _FakeVaultSession extends VaultSession {
  _FakeVaultSession(super.authorization, {this.isInitiallyUnlocked = true});
  bool isInitiallyUnlocked;

  @override
  bool get unlocked => isInitiallyUnlocked;

  @override
  void relock() {
    isInitiallyUnlocked = false;
    notifyListeners();
  }

  void unlock() {
    isInitiallyUnlocked = true;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture fixture;

  setUp(() async {
    fixture = PrivacyFixture();
    await fixture.open();
  });

  tearDown(() async {
    fixture.authorization.relock();
    await fixture.close();
  });

  group('Private Notes Workspace Deep Verification', () {
    testWidgets('Locked view displays shield, explanation, and unlock action', (tester) async {
      final session = _FakeVaultSession(fixture.authorization, isInitiallyUnlocked: false);

      await tester.pumpWidget(
        fixture.app(
          LockedNotesPage(
            notes: const [],
            attachmentsFor: (_) => [],
            vaultSession: session,
          ),
          shield: false,
        ),
      );
      await tester.pump();

      expect(find.text('Private Notes are locked'), findsOneWidget);
      expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
      expect(
        find.textContaining('A quiet, protected space for your confidential reflections'),
        findsOneWidget,
      );
      expect(find.text('Unlock'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      session.dispose();
    });

    testWidgets('Unlocked view renders title, search, layout toggle, sort, and notes', (tester) async {
      final session = _FakeVaultSession(fixture.authorization, isInitiallyUnlocked: true);
      final now = DateTime.now();
      final privateNote1 = NoteEntity(
        id: 101,
        title: 'Secret Diary Entry',
        contentPlain: 'Personal reflections inside the vault',
        contentJson: '[]',
        category: 'Personal',
        isLocked: true,
        isPinned: true,
        createdAt: now,
        updatedAt: now,
      );
      final privateNote2 = NoteEntity(
        id: 102,
        title: 'Confidential Ideas',
        contentPlain: 'Unpinned private thoughts',
        contentJson: '[]',
        category: 'Work',
        isLocked: true,
        isPinned: false,
        createdAt: now.subtract(const Duration(hours: 1)),
        updatedAt: now.subtract(const Duration(hours: 1)),
      );

      // Authorize reading these notes
      await fixture.authorization.authorize(
        noteIds: [101, 102],
        operation: NoteOperation.read,
        authenticate: () async => true,
      );

      await tester.pumpWidget(
        fixture.app(
          LockedNotesPage(
            notes: [privateNote1, privateNote2],
            attachmentsFor: (_) => [],
            vaultSession: session,
          ),
          shield: false,
        ),
      );
      await tester.pumpAndSettle();

      // Heading and item count
      expect(find.text('Locked notes'), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);

      // Section headers for Pinned and All Private Notes
      expect(find.text('PINNED'), findsOneWidget);
      expect(find.text('ALL PRIVATE NOTES'), findsOneWidget);
      expect(find.text('Secret Diary Entry'), findsOneWidget);
      expect(find.text('Confidential Ideas'), findsOneWidget);

      // Action buttons in AppBar
      expect(find.byTooltip('Switch to grid'), findsOneWidget);
      expect(find.byTooltip('Only pinned'), findsOneWidget);
      expect(find.byTooltip('Sort options'), findsOneWidget);
      expect(find.byTooltip('Lock private notes'), findsOneWidget);

      // Test Grid Toggle
      await tester.tap(find.byTooltip('Switch to grid'));
      await tester.pump();
      expect(find.byTooltip('Switch to list'), findsOneWidget);

      // Test Searching
      await tester.enterText(find.byType(TextField), 'Diary');
      await tester.pump();
      expect(find.text('Secret Diary Entry'), findsOneWidget);
      expect(find.text('Confidential Ideas'), findsNothing);

      // Test Relock action
      await tester.tap(find.byTooltip('Lock private notes'));
      await tester.pump();
      expect(find.text('Private Notes are locked'), findsOneWidget);
      expect(find.text('Secret Diary Entry'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      session.dispose();
      fixture.authorization.relock();
    });

    testWidgets('Private Note bottom sheet displays all actions and undo delete', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = _FakeVaultSession(fixture.authorization, isInitiallyUnlocked: true);

      // Create a locked note in DB
      final db = await tester.runAsync(() => fixture.repo.createEmptyNote(category: 'Secret'));
      expect(db, isNotNull);
      await fixture.authorization.authorize(
        noteIds: [db!],
        operation: NoteOperation.changeLock,
        authenticate: () async => true,
      );
      final seeded = await tester.runAsync(() => fixture.repo.getNote(db, operation: NoteOperation.changeLock));
      final lockedNote = seeded!.copyWith(
        title: 'Private Note For Deletion Test',
        contentPlain: 'This note will be deleted and restored via Undo.',
        isLocked: true,
      );
      await tester.runAsync(() => fixture.repo.upsert(lockedNote));

      // Pre-authorize operations for db note and seeded note 2
      await fixture.authorization.authorize(
        noteIds: [2, db],
        operation: NoteOperation.read,
        authenticate: () async => true,
      );
      await fixture.authorization.authorize(
        noteIds: [2, db],
        operation: NoteOperation.delete,
        authenticate: () async => true,
      );

      await tester.pumpWidget(
        fixture.app(
          LockedNotesPage(
            notes: [lockedNote],
            attachmentsFor: (_) => [],
            vaultSession: session,
          ),
          shield: false,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Private Note For Deletion Test'), findsOneWidget);

      // Open card more menu
      await tester.tap(find.byKey(ValueKey('note-more-$db')));
      await tester.pumpAndSettle();

      // Check all actions are present
      expect(find.text('Edit note'), findsOneWidget);
      expect(find.text('Pin note'), findsOneWidget);
      expect(find.text('Share note'), findsOneWidget);
      expect(find.text('Move to Notes Library'), findsOneWidget);
      expect(find.text('Delete note'), findsOneWidget);

      // Tap Delete note
      await tester.tap(find.text('Delete note'));
      await tester.pumpAndSettle();

      // Confirm dialog appears
      expect(find.text('Delete private note?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await pumpUntil(
        tester,
        () => find.text('Private note deleted').evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));

      // SnackBar with Undo action appears
      expect(find.text('Private note deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Tap Undo to restore
      await tester.tap(find.text('Undo'));
      await pumpUntil(
        tester,
        () => find.text('Private Note For Deletion Test').evaluate().isNotEmpty,
      );

      // Note is restored in repository
      final restored = await tester.runAsync(() => fixture.repo.getNoteSummary(db));
      expect(restored, isNotNull);
      expect(restored!.isLocked, isTrue);

      await tester.pumpWidget(const SizedBox());
      session.dispose();
      fixture.authorization.relock();
    });
  });
}
