import 'package:notehaven/main.dart' as app;
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:notehaven/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (ready()) return;
    }
    fail('Timed out waiting for the expected UI');
  }

  testWidgets('Android shell navigation and synthetic note save', (
    tester,
  ) async {
    app.main();
    await waitFor(tester, () => find.byType(HomeScreen).evaluate().isNotEmpty);
    for (final index in [0, 1, 2, 3, 1]) {
      final nav = find.byKey(ValueKey('shell-nav-$index'));
      await waitFor(tester, () => nav.evaluate().isNotEmpty);
      await tester.tap(nav);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<Semantics>(nav).properties.selected, isTrue);
    }
    await tester.tap(find.byTooltip('Quick create'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Create note'));
    await waitFor(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
    );
    await waitFor(tester, () => find.byType(TextField).evaluate().isNotEmpty);
    await tester.enterText(
      find.byType(TextField).first,
      'QA_Integration_Dec04',
    );
    await tester.tap(find.byTooltip('Note options'));
    await waitFor(
      tester,
      () => find.widgetWithText(ListTile, 'Save').evaluate().isNotEmpty,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Save'));
    await waitFor(
      tester,
      () =>
          find.text('Saved').evaluate().isNotEmpty &&
          find.widgetWithText(ListTile, 'Save').evaluate().isEmpty &&
          find.byTooltip('Back').hitTestable().evaluate().isNotEmpty,
    );
    await tester.tap(find.byTooltip('Back'));
    await waitFor(
      tester,
      () =>
          find.byType(NoteEditorScreen).evaluate().isEmpty &&
          find.byType(HomeScreen).evaluate().isNotEmpty &&
          find.text('QA_Integration_Dec04').evaluate().isNotEmpty,
    );
    expect(find.text('QA_Integration_Dec04'), findsOneWidget);
  });
}
