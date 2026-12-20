import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  setUpAll(() => f.open());
  setUp(f.resetSession);
  tearDownAll(f.close);

  Future<void> open(WidgetTester tester, Size size, double scale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    final scope = f.app(const NoteEditorScreen(noteId: 1)) as ProviderScope;
    final original = scope.child as MaterialApp;
    // The override surrounds Navigator so modal routes inherit it too.
    await tester.pumpWidget(
      ProviderScope(
        overrides: scope.overrides,
        child: MaterialApp(
          localizationsDelegates: original.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: original.builder!(context, child),
          ),
          home: const NoteEditorScreen(noteId: 1),
        ),
      ),
    );
    await pumpUntil(
      tester,
      () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
    );
    var ready = false;
    f.repo.listAttachments(1).then((_) => ready = true);
    await pumpUntil(
      tester,
      () => ready && find.text('Loading attachments...').evaluate().isEmpty,
    );
  }

  Future<void> transition(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final config in [
    (const Size(320, 568), 2.0),
    (const Size(568, 320), 2.0),
    (const Size(393, 852), 1.0),
  ]) {
    testWidgets(
      'sheet actions clear gesture inset at ${config.$1} scale ${config.$2}',
      (tester) async {
        await open(tester, config.$1, config.$2);
        for (final action in ['Insert', 'Note options']) {
          await tester.tap(find.byTooltip(action));
          await transition(tester);
          final sheet = find.byType(BottomSheet);
          expect(sheet, findsOneWidget);
          expect(MediaQuery.disableAnimationsOf(tester.element(sheet)), isTrue);
          expect(
            find.descendant(
              of: sheet,
              matching: find.byType(SingleChildScrollView),
            ),
            findsOneWidget,
          );
          final tiles = find.descendant(
            of: sheet,
            matching: find.byType(ListTile),
          );
          await tester.ensureVisible(tiles.last);
          await tester.pump();
          expect(
            tester.getBottomRight(tiles.last).dy,
            lessThanOrEqualTo(config.$1.height - 24),
          );
          for (final tile in tiles.evaluate()) {
            expect(
              tester.getSize(find.byWidget(tile.widget)).height,
              greaterThanOrEqualTo(48),
            );
          }
          expect(find.text('Delete note'), findsNothing);
          if (action == 'Insert') {
            expect(find.text('Checklist'), findsOneWidget);
            expect(find.text('Files'), findsOneWidget);
            expect(find.text('Photo from gallery'), findsOneWidget);
            expect(find.text('Video from gallery'), findsOneWidget);
            expect(find.text('Capture photo'), findsOneWidget);
            expect(
              tester
                  .widget<ListTile>(
                    find.widgetWithText(ListTile, 'Audio recording unavailable'),
                  )
                  .onTap,
              isNull,
            );
          } else {
            expect(find.text('Change category'), findsOneWidget);
            expect(find.widgetWithText(ListTile, 'Lock'), findsOneWidget);
          }
          await tester.binding.handlePopRoute();
          await transition(tester);
          expect(find.byType(BottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }

  testWidgets(
    'sheet dismissal retains editor focus usability and labeled toolbar',
    (tester) async {
      await open(tester, const Size(393, 852), 1);
      final semantics = tester.ensureSemantics();
      try {
        final editor = tester.widget<quill.QuillEditor>(
          find.byType(quill.QuillEditor),
        );
        for (final action in ['Insert', 'Note options']) {
          await tester.tap(find.byTooltip(action));
          await transition(tester);
          final sheet = find.byType(BottomSheet);
          final labels = tester.getSemantics(sheet).toStringDeep();
          expect(
            labels.contains(action == 'Insert' ? 'Files' : 'Change category'),
            isTrue,
          );
          // Dismiss with a real outside pointer event.
          await tester.tapAt(const Offset(4, 4));
          await transition(tester);
          expect(find.byType(BottomSheet), findsNothing);
          editor.focusNode.requestFocus();
          await tester.pump();
          expect(editor.focusNode.hasFocus, isTrue);
        }
        expect(find.byType(quill.QuillSimpleToolbar), findsNothing);
        for (final label in [
          'Insert',
          'Undo',
          'Redo',
          'Format',
          'Dismiss keyboard',
        ]) {
          final button = find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == label,
          );
          expect(button, findsOneWidget);
          final size = tester.getSize(button);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        await tester.ensureVisible(find.byTooltip('Format'));
        await tester.tap(find.byTooltip('Format'));
        await transition(tester);
        for (final label in [
          'Back to main toolbar',
          'Bold',
          'Italic',
          'Underline',
          'List',
          'Checklist',
          'Link',
        ]) {
          final button = find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == label,
          );
          expect(button, findsOneWidget);
          final size = tester.getSize(button);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        // In formatting mode, the main toolbar is swapped out and non-interactive.
        expect(find.byTooltip('Insert').hitTestable(), findsNothing);
        await tester.tap(find.byTooltip('Back to main toolbar'));
        await transition(tester);
        expect(find.byTooltip('Insert').hitTestable(), findsOneWidget);
        // Verify system Back (handlePopRoute) does not crash or leave stray sheets.
        await tester.binding.handlePopRoute();
        await transition(tester);
        tester.view.padding = FakeViewPadding.zero;
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        addTearDown(tester.view.resetViewInsets);
        await transition(tester);
        await tester.ensureVisible(find.byTooltip('Insert'));
        await tester.tap(find.byTooltip('Insert'));
        await transition(tester);
        final lastTile = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(ListTile),
            )
            .last;
        await tester.ensureVisible(lastTile);
        await tester.pump();
        expect(
          tester.getBottomRight(lastTile).dy,
          lessThanOrEqualTo(852 - 200),
        );
        await tester.binding.handlePopRoute();
        await transition(tester);
        tester.view.viewInsets = FakeViewPadding.zero;
        tester.view.padding = const FakeViewPadding(bottom: 24);
        await transition(tester);
        editor.focusNode.requestFocus();
        await tester.pump();
        expect(editor.focusNode.hasFocus, isTrue);
      } finally {
        semantics.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    },
  );
}
