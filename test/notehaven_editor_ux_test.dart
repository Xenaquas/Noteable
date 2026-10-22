import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  setUpAll(() => f.open());
  tearDownAll(f.close);
  testWidgets('editor exposes focused actions and retains formatting', (tester) async {
    await tester.pumpWidget(f.app(const NoteEditorScreen(noteId: 1)));
    await pumpUntil(tester, () => find.text('PUBLIC TITLE').evaluate().isNotEmpty);
    expect(find.byTooltip('Pin note'), findsOneWidget);
    expect(find.byTooltip('Note options'), findsOneWidget);
    expect(find.byTooltip('Insert'), findsOneWidget);
    expect(find.byTooltip('Format'), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
    await pumpUntil(tester, () => find.text('Loading attachments...').evaluate().isEmpty);
    await tester.tap(find.byTooltip('Pin note'));
    await tester.tap(find.byTooltip('Save'));
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect((await tester.runAsync(() => f.repo.getNote(1)))!.isPinned, isTrue);
    await tester.tap(find.byTooltip('Insert'));
    await tester.pumpAndSettle();
    expect(find.text('Files'), findsOneWidget);
    expect(find.ancestor(of: find.text('Files'), matching: find.byType(SingleChildScrollView)), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Note options'));
    await tester.pumpAndSettle();
    expect(find.text('Change category'), findsOneWidget);
    await tester.tap(find.text('Change category'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save'));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect((await tester.runAsync(() => f.repo.getNote(1)))!.category, 'Work');
    await tester.pumpWidget(const SizedBox());
  });
}
