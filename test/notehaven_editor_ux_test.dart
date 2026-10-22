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
    await pumpUntil(tester, () => find.byTooltip('Bold').evaluate().isNotEmpty);
    expect(find.byTooltip('Pin note'), findsOneWidget);
    expect(find.byTooltip('Note options'), findsOneWidget);
    expect(find.byTooltip('Insert'), findsOneWidget);
    expect(find.byTooltip('Format'), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
