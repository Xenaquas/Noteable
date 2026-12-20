import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture fixture;

  setUp(() async {
    fixture = PrivacyFixture();
    await fixture.open();
  });

  tearDown(() async {
    await fixture.close();
  });

  group('Private Notes Workspace & Data Privacy Lifecycle (Phase 03)', () {
    test('1 & 2. Create private note and verify public search/listing redaction', () async {
      // Create empty shell
      final id = await fixture.repo.createEmptyNote(category: 'Secret');
      expect(id, isPositive);

      // Authorize changeLock to lock the note
      await fixture.authorization.authorize(
        noteIds: [id],
        operation: NoteOperation.changeLock,
        authenticate: () async => true,
      );

      final note = await fixture.repo.getNote(id, operation: NoteOperation.changeLock);
      expect(note, isNotNull);

      // Save as locked private note
      await fixture.repo.upsert(note!.copyWith(
        title: 'TOP SECRET NOTE',
        contentPlain: 'CONFIDENTIAL VAULT CONTENT',
        isLocked: true,
      ));

      // Public search must NEVER find it
      final searchResults = await fixture.repo.searchNotes('CONFIDENTIAL');
      expect(searchResults, isEmpty);
      final searchByTitle = await fixture.repo.searchNotes('SECRET');
      expect(searchByTitle, isEmpty);

      // Public summary must be strictly redacted
      final summary = await fixture.repo.getNoteSummary(id);
      expect(summary, isNotNull);
      expect(summary!.isLocked, isTrue);
      expect(summary.title, 'Locked note');
      expect(summary.contentPlain, isEmpty);
      expect(summary.contentJson, '[]');
    });

    test('3. Relock immediately revokes access and fails closed', () async {
      final id = await fixture.repo.createEmptyNote();
      await fixture.authorization.authorize(
        noteIds: [id],
        operation: NoteOperation.changeLock,
        authenticate: () async => true,
      );

      final note = await fixture.repo.getNote(id, operation: NoteOperation.changeLock);
      await fixture.repo.upsert(note!.copyWith(
        title: 'CLASSIFIED',
        contentPlain: 'SECRET BODY',
        isLocked: true,
      ));

      // Relock
      fixture.authorization.relock();

      // Attempting to read note without authorization must throw NoteAccessDenied or StateError
      expect(fixture.authorization.allows(id, NoteOperation.read), isFalse);
      expect(() => fixture.authorization.require(id, NoteOperation.read), throwsA(isA<NoteAccessDenied>()));
      await expectLater(
        fixture.repo.getNote(id),
        throwsA(isA<StateError>()),
      );
    });

    test('4. Moving regular note to Private Notes requires changeLock authorization', () async {
      // Note 1 is a seeded public note
      final publicNote = await fixture.repo.getNote(1);
      expect(publicNote, isNotNull);
      expect(publicNote!.isLocked, isFalse);
      expect(publicNote.title, 'PUBLIC TITLE');

      // Attempting to lock without authorization must fail closed
      await expectLater(
        fixture.repo.upsert(publicNote.copyWith(isLocked: true)),
        throwsA(isA<NoteAccessDenied>()),
      );

      // Authorize changeLock
      await fixture.authorization.authorize(
        noteIds: [1],
        operation: NoteOperation.changeLock,
        authenticate: () async => true,
      );

      // Now lock succeeds
      await fixture.repo.upsert(publicNote.copyWith(isLocked: true));
      expect(await fixture.repo.isNoteLocked(1), isTrue);

      // Relock and verify public search no longer exposes it
      fixture.authorization.relock();
      final searchAfter = await fixture.repo.searchNotes('PUBLIC');
      expect(searchAfter, isEmpty);
    });

    test('5. Moving private note back to Notes Library (unlock) works reversibly', () async {
      // Note 2 is a seeded locked note
      expect(await fixture.repo.isNoteLocked(2), isTrue);

      // Authorize changeLock
      await fixture.authorization.authorize(
        noteIds: [2],
        operation: NoteOperation.changeLock,
        authenticate: () async => true,
      );

      final note = await fixture.repo.getNote(2, operation: NoteOperation.changeLock);
      expect(note, isNotNull);

      // Move out of Private Notes
      await fixture.repo.upsert(note!.copyWith(isLocked: false));
      expect(await fixture.repo.isNoteLocked(2), isFalse);

      // Now visible in public search without authorization
      fixture.authorization.relock();
      final searchUnlocked = await fixture.repo.searchNotes('PRIVATE');
      expect(searchUnlocked.length, 1);
      expect(searchUnlocked.first.id, 2);
    });

    test('6. Empty vault authorization correctly unlocks empty vault and relocks cleanly', () async {
      final auth = fixture.authorization;
      expect(auth.hasReadAccess, isFalse);
      expect(auth.vaultGranted, isFalse);

      // Authorize vault with no note IDs
      final granted = await auth.authorizeVault(() async => true);
      expect(granted, isTrue);
      expect(auth.vaultGranted, isTrue);
      expect(auth.hasReadAccess, isTrue);

      // Relock clears vault access
      auth.relock();
      expect(auth.vaultGranted, isFalse);
      expect(auth.hasReadAccess, isFalse);
    });

    test('7. Denied or canceled authentication does not grant vault access', () async {
      final auth = fixture.authorization;
      final denied = await auth.authorizeVault(() async => false);
      expect(denied, isFalse);
      expect(auth.vaultGranted, isFalse);
      expect(auth.hasReadAccess, isFalse);
    });
  });
}
