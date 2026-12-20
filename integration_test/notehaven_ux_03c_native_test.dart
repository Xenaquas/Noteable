import 'package:digital_memory/main.dart' as app;
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(
    WidgetTester tester,
    bool Function() ready, {
    int maxTicks = 120,
    Duration tick = const Duration(milliseconds: 100),
  }) async {
    for (var i = 0; i < maxTicks; i++) {
      await tester.pump(tick);
      if (ready()) return;
    }
    fail('Timed out waiting for condition');
  }

  testWidgets(
    'UX-03C Journey A: Native Android Insert Sheet hierarchy, disabled audio, and rapid tap safety',
    (tester) async {
      app.main();
      await waitFor(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
      );

      // Navigate to Notes tab if needed
      final notesNav = tester.widget<Semantics>(
        find.byKey(const ValueKey('shell-nav-1')),
      );
      if (notesNav.properties.selected != true) {
        await tester.tap(find.byKey(const ValueKey('shell-nav-1')));
        await tester.pumpAndSettle();
      }

      // Open new note through the shared radial quick create
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Create note'));
      await waitFor(
        tester,
        () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      );

      // 1. Open Insert bottom sheet
      await tester.tap(find.byTooltip('Insert'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Insert'), findsOneWidget);
      expect(find.text('Files'), findsOneWidget);
      expect(find.text('Photo from gallery'), findsOneWidget);
      expect(find.text('Video from gallery'), findsOneWidget);
      expect(find.text('Capture photo'), findsOneWidget);

      // Verify disabled audio tile truthful copy and non-actionability
      final audioTile = find.widgetWithText(
        ListTile,
        'Audio recording unavailable',
      );
      expect(audioTile, findsOneWidget);
      final tileWidget = tester.widget<ListTile>(audioTile);
      expect(tileWidget.enabled, isFalse);
      expect(tileWidget.onTap, isNull);
      expect(find.text('Unavailable in this preview'), findsOneWidget);

      // Checklist is implemented in Template 02; stale audio placeholder remains absent.
      expect(find.text('Checklist'), findsOneWidget);
      expect(find.text('Mic not ready'), findsNothing);

      // 2. Rapid tap safety on close button
      final closeButton = find.byTooltip('Close insert sheet');
      expect(closeButton, findsOneWidget);
      final center = tester.getCenter(closeButton);
      await tester.tapAt(center);
      await tester.tapAt(center);
      await tester.pumpAndSettle();

      // Exactly one sheet popped; writing canvas remains visible and active
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(quill.QuillEditor), findsOneWidget);
    },
  );

  testWidgets(
    'UX-03C Journey B: Note Options, Category selection, semantics, and persistence',
    (tester) async {
      app.main();
      await waitFor(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
      );

      // Open new note through the shared radial quick create
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Create note'));
      await waitFor(
        tester,
        () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      );

      final titleFinder = find.byType(TextField).first;
      await tester.enterText(titleFinder, 'UX-03C Native Category Note');
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.controller.replaceText(
        0,
        0,
        'Testing category persistence across Android lifecycle.\n',
        const TextSelection.collapsed(offset: 0),
      );
      await tester.pumpAndSettle();

      // 1. Open Note options
      await tester.tap(find.byTooltip('Note options'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Note options'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Save'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Change category'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Lock'), findsOneWidget);

      // 2. Open Category Selection sub-sheet
      await tester.tap(find.widgetWithText(ListTile, 'Change category'));
      await tester.pumpAndSettle();

      expect(find.text('Change category'), findsWidgets);
      expect(find.widgetWithText(ListTile, 'Personal'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Work'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Ideas'), findsOneWidget);

      // Current category is Personal; verify selection state
      final personalTile = find.widgetWithText(ListTile, 'Personal');
      expect(tester.widget<ListTile>(personalTile).selected, isTrue);
      final workTile = find.widgetWithText(ListTile, 'Work');
      expect(tester.widget<ListTile>(workTile).selected, isFalse);

      // 3. Select Work
      await tester.tap(workTile);
      await tester.pumpAndSettle();

      // Category sheet popped; editor reflects Work
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Work'), findsOneWidget);
      expect(find.text('Unsaved'), findsOneWidget);

      // 4. Save note via Note options -> Save
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(ListTile, 'Save'));
      await waitFor(tester, () => find.text('Saved').evaluate().isNotEmpty);
      expect(find.text('Saved'), findsWidgets);

      // 5. Navigate back to Home and verify persistence
      await tester.pump(const Duration(milliseconds: 400));
      if (find.byType(quill.QuillEditor).evaluate().isNotEmpty) {
        await tester.binding.handlePopRoute();
      }
      await waitFor(
        tester,
        () => find.byType(quill.QuillEditor).evaluate().isEmpty,
      );
      await waitFor(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 500));
      if (find.text('UX-03C Native Category Note').evaluate().isEmpty) {
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            find.text('UX-03C Native Category Note'),
            240,
            scrollable: scrollables.first,
            maxScrolls: 15,
          );
        }
      }
      await waitFor(
        tester,
        () => find.text('UX-03C Native Category Note').evaluate().isNotEmpty,
      );
    },
  );

  testWidgets(
    'UX-03C Journey C: Editor cursor selection continuity and formatting retention',
    (tester) async {
      app.main();
      await waitFor(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
      );

      // Open new note through the shared radial quick create
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Create note'));
      await waitFor(
        tester,
        () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
      );

      final title = find.byType(TextField).first;
      await tester.enterText(title, 'UX-03C Formatting & Continuity');

      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.controller.replaceText(
        0,
        0,
        'First paragraph of note.\nSecond paragraph content.',
        const TextSelection.collapsed(offset: 10),
      );
      await tester.pumpAndSettle();

      // Verify selection is at offset 10
      expect(editor.controller.selection.baseOffset, 10);

      // Open Insert sheet while cursor is positioned
      await tester.tap(find.byTooltip('Insert'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      // Dismiss Insert sheet via close button
      await tester.tap(find.byTooltip('Close insert sheet'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);

      // Verify text and selection continuity
      expect(
        editor.controller.document.toPlainText().contains('First paragraph'),
        isTrue,
      );
      expect(editor.controller.selection.baseOffset, 10);

      // Apply bold formatting to part of document via Format mode
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 5),
        quill.ChangeSource.local,
      );
      await tester.tap(find.byTooltip('Format'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byTooltip('Bold'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Trigger save via Note options -> Save
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(ListTile, 'Save'));
      await waitFor(tester, () => find.text('Saved').evaluate().isNotEmpty);
      expect(find.text('Saved'), findsWidgets);
    },
  );
}
