import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

ThemeData sheetTheme(Brightness brightness) => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF2D6A6A),
    brightness: brightness,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PrivacyFixture f;
  late AppDriftDatabase drift;
  final boundary = GlobalKey();

  setUpAll(() async {
    const fonts = 'C:/flutter/src/flutter/bin/cache/artifacts/material_fonts';
    if (Directory(fonts).existsSync()) {
      try {
        final robotoFile = File('$fonts/roboto-regular.ttf');
        if (robotoFile.existsSync()) {
          await ui.loadFontFromList(
            await robotoFile.readAsBytes(),
            fontFamily: 'Roboto',
          );
        }
        final iconsFile = File('$fonts/materialicons-regular.otf');
        if (iconsFile.existsSync()) {
          await ui.loadFontFromList(
            await iconsFile.readAsBytes(),
            fontFamily: 'MaterialIcons',
          );
        }
      } catch (_) {}
    }
  });

  setUp(() async {
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    final db = await AppDatabase.instance.db;
    await db.update('notes', {
      'category': 'Ideas',
      'title': 'Designing Offline-First Sync Architecture',
      'content_plain':
          'Local-first architecture guarantees instantaneous responsiveness and complete privacy.',
      'content_json':
          '[{"insert":"Local-first architecture guarantees instantaneous responsiveness and complete privacy.\\n"}]',
      'updated_at': DateTime(2026, 10, 24, 10, 14).millisecondsSinceEpoch,
    }, where: 'id = 1');
  });

  tearDown(() async {
    await drift.close();
    await f.close();
  });

  Future<void> openEditor(
    WidgetTester tester, {
    int? noteId = 1,
    Size size = const Size(393, 852),
    double scale = 1,
    bool dark = false,
    bool reducedMotion = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final scope = f.app(
      NoteEditorScreen(noteId: noteId),
      drift: drift,
    ) as ProviderScope;
    final original = scope.child as MaterialApp;

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ProviderScope(
          overrides: scope.overrides,
          child: MaterialApp(
            theme: dark
                ? sheetTheme(Brightness.dark)
                : sheetTheme(Brightness.light),
            localizationsDelegates: original.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reducedMotion,
              ),
              child: original.builder != null
                  ? original.builder!(context, child)
                  : child!,
            ),
            home: NoteEditorScreen(noteId: noteId),
          ),
        ),
      ),
    );

    await pumpUntil(
      tester,
      () => find.byType(TextField).evaluate().isNotEmpty,
    );
    if (noteId != null) {
      var ready = false;
      f.repo.listAttachments(noteId).then((_) => ready = true);
      await pumpUntil(
        tester,
        () => ready && find.text('Loading attachments...').evaluate().isEmpty,
      );
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> captureImage(WidgetTester tester, String filename) async {
    final render =
        boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (render != null) {
      await tester.runAsync(() async {
        final picture = await render.toImage();
        final png = await picture.toByteData(format: ui.ImageByteFormat.png);
        if (png != null) {
          final file = File('docs/evidence/ux-03b/$filename');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png.buffer.asUint8List());
        }
      });
    }
  }

  testWidgets(
    'M01 & M08: Insert sheet opening, rapid tap safety, and clean dismissal',
    (tester) async {
      await openEditor(tester, noteId: 1);

      // Open insert sheet
      await tester.tap(find.byTooltip('Insert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);

      await captureImage(tester, 'insert-sheet-feedback.png');

      // Rapid tap on close button to verify double-tap safety
      final closeButton = find.byTooltip('Close insert sheet');
      expect(closeButton, findsOneWidget);
      final center = tester.getCenter(closeButton);
      await tester.tapAt(center);
      await tester.tapAt(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Exactly one sheet popped; editor is still active
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    },
  );

  testWidgets(
    'M02, M06 & M08: Options sheet focus preservation, cancellation, and rapid tap safety',
    (tester) async {
      await openEditor(tester, noteId: 1);

      // Open options sheet
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);

      await captureImage(tester, 'options-sheet-feedback.png');

      // Rapid tap on close button
      final closeButton = find.byTooltip('Close note options');
      expect(closeButton, findsOneWidget);
      final center = tester.getCenter(closeButton);
      await tester.tapAt(center);
      await tester.tapAt(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BottomSheet), findsNothing);

      // Editor content intact and focusable
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.focusNode.requestFocus();
      await tester.pump();
      expect(editor.focusNode.hasFocus, isTrue);

      // No false save status triggered by cancellation
      expect(find.text('Saved'), findsNothing);
    },
  );

  testWidgets(
    'M03 & M04: Category selection semantic state and persistence contract',
    (tester) async {
      await openEditor(tester, noteId: 1);

      // Open note options
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Open category sub-sheet
      await tester.tap(find.widgetWithText(ListTile, 'Change category'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Change category'), findsWidgets);

      // Current category is Ideas; verify selection semantics
      final ideasTile = find.widgetWithText(ListTile, 'Ideas');
      expect(tester.widget<ListTile>(ideasTile).selected, isTrue);
      final workTile = find.widgetWithText(ListTile, 'Work');
      expect(tester.widget<ListTile>(workTile).selected, isFalse);

      await captureImage(tester, 'category-sheet-selected.png');

      // Select Work
      await tester.tap(workTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Sheet dismissed cleanly
      expect(find.byType(BottomSheet), findsNothing);

      // Category chip updated to Work
      expect(find.widgetWithText(ChoiceChip, 'Work'), findsOneWidget);

      // Persistence contract: note is dirty (Unsaved status shows)
      expect(find.text('Unsaved'), findsOneWidget);

      // Save note manually via Note options sheet to persist
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Save'));
      await tester.pump();
      await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);

      // Verify DB persistence
      final savedNote = await tester.runAsync(() => f.repo.getNote(1));
      expect(savedNote?.category, equals('Work'));
    },
  );

  testWidgets(
    'M05: Disabled audio recording tile behavior and truthful copy',
    (tester) async {
      await openEditor(tester, noteId: 1);

      await tester.tap(find.byTooltip('Insert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final audioTile = find.widgetWithText(
        ListTile,
        'Audio recording unavailable',
      );
      expect(audioTile, findsOneWidget);

      final tileWidget = tester.widget<ListTile>(audioTile);
      expect(tileWidget.onTap, isNull);
      expect(tileWidget.enabled, isFalse);
      expect(find.text('Unavailable in this preview'), findsOneWidget);

      // Tapping disabled tile does nothing
      await tester.tap(audioTile);
      await tester.pump();
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.tap(find.byTooltip('Close insert sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsNothing);
    },
  );

  testWidgets(
    'M09: Reduced motion compliance eliminates unnecessary transitions',
    (tester) async {
      await openEditor(tester, noteId: 1, reducedMotion: true);

      // Open insert sheet under reduced motion
      await tester.tap(find.byTooltip('Insert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);

      final sheet = find.byType(BottomSheet);
      expect(MediaQuery.disableAnimationsOf(tester.element(sheet)), isTrue);

      await tester.tap(find.byTooltip('Close insert sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsNothing);
    },
  );

  testWidgets(
    'M10: Compact 320x568 at 2.0x scale in dark theme captures evidence',
    (tester) async {
      await openEditor(
        tester,
        noteId: 1,
        size: const Size(320, 568),
        scale: 2.0,
        dark: true,
      );

      // Insert sheet on 320dp dark
      await tester.tap(find.byTooltip('Insert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BottomSheet), findsOneWidget);
      await captureImage(tester, '320-insert-sheet-2x-dark.png');

      await tester.tap(find.byTooltip('Close insert sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Options sheet on 320dp dark
      await tester.tap(find.byTooltip('Note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BottomSheet), findsOneWidget);
      await captureImage(tester, '320-options-sheet-2x-dark.png');

      await tester.tap(find.byTooltip('Close note options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsNothing);
    },
  );
}
