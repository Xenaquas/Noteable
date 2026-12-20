import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  setUp(() async {
    f = PrivacyFixture();
    await f.open();
  });
  tearDown(() => f.close());
  testWidgets(
    'Insert accurately marks unavailable audio and omits deferred actions',
    (tester) async {
      await tester.pumpWidget(f.app(const NoteEditorScreen(noteId: 1)));
      await pumpUntil(
        tester,
        () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => find.text('Loading attachments...').evaluate().isEmpty,
      );
      await tester.tap(find.byTooltip('Insert'));
      await pumpUntil(tester, () => find.text('Files').evaluate().isNotEmpty);
      final audio = find.widgetWithText(
        ListTile,
        'Audio recording unavailable',
      );
      expect(audio, findsOneWidget);
      expect(tester.widget<ListTile>(audio).onTap, isNull);
      expect(find.text('Unavailable in this preview'), findsOneWidget);
      expect(find.text('Mic not ready'), findsNothing);
      expect(find.text('Checklist'), findsOneWidget);
      expect(
        tester.widget<ListTile>(find.widgetWithText(ListTile, 'Files')).onTap,
        isNotNull,
      );
      await tester.tapAt(const Offset(10, 10));
      await pumpUntil(tester, () => find.text('Files').evaluate().isEmpty);
      await tester.tap(find.byTooltip('Note options'));
      await pumpUntil(
        tester,
        () => find.text('Change category').evaluate().isNotEmpty,
      );
      for (final deferred in [
        'Find in note',
        'Make a copy',
        'Share / Export',
        'Delete note',
      ]) {
        expect(find.text(deferred), findsNothing);
      }
      expect(find.widgetWithText(ListTile, 'Reminder'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Save'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Change category'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await pumpUntil(
        tester,
        () => find.text('Change category').evaluate().isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('editor exposes focused actions and retains formatting', (
    tester,
  ) async {
    await tester.pumpWidget(f.app(const NoteEditorScreen(noteId: 1)));
    await pumpUntil(
      tester,
      () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
    );
    expect(find.byTooltip('Pin note'), findsOneWidget);
    expect(find.byTooltip('Note options'), findsOneWidget);
    expect(find.byTooltip('Insert'), findsOneWidget);
    expect(find.byTooltip('Format'), findsOneWidget);
    await pumpUntil(
      tester,
      () => find.text('Loading attachments...').evaluate().isEmpty,
    );
    await tester.tap(find.byTooltip('Pin note'));
    await tester.tap(find.byTooltip('Note options'));
    await pumpUntil(
      tester,
      () => find.widgetWithText(ListTile, 'Save').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Save'));
    await tester.tap(find.widgetWithText(ListTile, 'Save'));
    await pumpUntil(
      tester,
      () => find.byType(BottomSheet).evaluate().isEmpty,
    );
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect((await tester.runAsync(() => f.repo.getNote(1)))!.isPinned, isTrue);
    await tester.tap(find.byTooltip('Insert'));
    await pumpUntil(tester, () => find.text('Files').evaluate().isNotEmpty);
    expect(find.text('Files'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Files'),
        matching: find.byType(SingleChildScrollView),
      ),
      findsWidgets,
    );
    await tester.tapAt(const Offset(10, 10));
    await pumpUntil(tester, () => find.text('Files').evaluate().isEmpty);
    await tester.tap(find.byTooltip('Note options'));
    await pumpUntil(
      tester,
      () => find.text('Change category').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.text('Change category'));
    expect(find.text('Change category'), findsOneWidget);
    await tester.tap(find.text('Change category'));
    await pumpUntil(
      tester,
      () => find.widgetWithText(ListTile, 'Work').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Work'));
    await tester.tap(find.widgetWithText(ListTile, 'Work'));
    await pumpUntil(
      tester,
      () => find.byType(BottomSheet).evaluate().isEmpty,
    );
    await tester.tap(find.byTooltip('Note options'));
    await pumpUntil(
      tester,
      () => find.widgetWithText(ListTile, 'Save').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Save'));
    await tester.tap(find.widgetWithText(ListTile, 'Save'));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect((await tester.runAsync(() => f.repo.getNote(1)))!.category, 'Work');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
