import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/presentation/widgets/note_card.dart';
import 'package:digital_memory/presentation/views/home/locked_notes_page.dart';
import 'package:digital_memory/presentation/views/home/widgets/locked_vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _ControllableVault extends VaultSession {
  _ControllableVault(super.authorization);
  bool active = true;
  @override
  bool get unlocked => active;
  void expire() {
    active = false;
    notifyListeners();
  }

  @override
  void relock() => expire();
}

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
  testWidgets(
    'vault expiration removes private workspace and search immediately',
    (tester) async {
      await fixture.authorization.authorize(
        noteIds: [7],
        operation: NoteOperation.read,
        authenticate: () async => true,
      );
      final session = _ControllableVault(fixture.authorization);
      final now = DateTime(2026);
      final note = NoteEntity(
        id: 7,
        title: 'SYNTHETIC SECRET',
        category: 'Personal',
        contentJson: '[]',
        contentPlain: 'SYNTHETIC BODY',
        isLocked: true,
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        fixture.app(
          LockedNotesPage(
            notes: [note],
            attachmentsFor: (_) => [],
            vaultSession: session,
          ),
          shield: false,
        ),
      );
      expect(find.text('Locked notes'), findsOneWidget);
      expect(find.text('SYNTHETIC SECRET'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'SYNTHETIC SECRET');
      await tester.tap(find.byTooltip('Lock private notes'));
      await tester.pump();
      expect(find.text('Private Notes are locked'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('SYNTHETIC SECRET'), findsNothing);
      expect(find.bySemanticsLabel('SYNTHETIC SECRET'), findsNothing);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      fixture.authorization.relock();
    },
  );
  testWidgets('pinning refreshes the private workspace from persisted data', (
    tester,
  ) async {
    await fixture.authorization.authorize(
      noteIds: [2],
      operation: NoteOperation.edit,
      authenticate: () async => true,
    );
    final note = await tester.runAsync(() => fixture.repo.getNote(2));
    final session = _ControllableVault(fixture.authorization);
    await tester.pumpWidget(
      fixture.app(
        LockedNotesPage(
          notes: [note!],
          attachmentsFor: (_) => [],
          vaultSession: session,
        ),
        shield: false,
      ),
    );
    await tester.longPress(find.byType(NoteCard));
    await pumpUntil(
      tester,
      () => tester.widget<NoteCard>(find.byType(NoteCard)).note.isPinned,
    );
    expect(
      (await tester.runAsync(() => fixture.repo.getNote(2)))!.isPinned,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    session.dispose();
    fixture.authorization.relock();
  });
}
