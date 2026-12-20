import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: f.app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
              ),
              child: Theme(
                data: dark
                    ? sheetTheme(Brightness.dark)
                    : sheetTheme(Brightness.light),
                child: NoteEditorScreen(noteId: noteId),
              ),
            ),
          ),
          drift: drift,
        ),
      ),
    );

    await pumpUntil(
      tester,
      () => find.byType(TextField).evaluate().isNotEmpty,
    );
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
          final file = File('docs/evidence/ux-03a/$filename');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png.buffer.asUint8List());
        }
      });
    }
  }

  testWidgets('Capture AFTER evidence and verify Insert & Options sheets', (
    tester,
  ) async {
    await openEditor(tester, noteId: 1);

    // 1. Open and verify Insert Bottom Sheet
    await tester.tap(find.byTooltip('Insert'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Insert'), findsOneWidget);
    expect(find.text('Files'), findsOneWidget);
    expect(find.text('PDF, docs, zips'), findsOneWidget);
    expect(find.text('Photo from gallery'), findsOneWidget);
    expect(find.text('Video from gallery'), findsOneWidget);
    expect(find.text('Capture photo'), findsOneWidget);
    expect(find.text('Audio recording unavailable'), findsOneWidget);
    expect(find.text('Unavailable in this preview'), findsOneWidget);

    // Template 02 approved Checklist insertion & non-presence of deferred items
    expect(find.text('Checklist'), findsOneWidget);
    expect(find.text('Mic not ready'), findsNothing);
    expect(find.text('Delete note'), findsNothing);

    // Audio tile disabled
    final audioTile = find.widgetWithText(ListTile, 'Audio recording unavailable');
    expect(tester.widget<ListTile>(audioTile).onTap, isNull);

    // Touch targets >= 48dp
    final insertTiles = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(ListTile),
    );
    for (final tile in insertTiles.evaluate()) {
      expect(
        tester.getSize(find.byWidget(tile.widget)).height,
        greaterThanOrEqualTo(48),
      );
    }

    await captureImage(tester, 'after-insert-sheet.png');

    // Dismiss Insert Sheet with close button
    await tester.tap(find.byTooltip('Close insert sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BottomSheet), findsNothing);

    // 2. Open and verify Note Options Bottom Sheet
    await tester.tap(find.byTooltip('Note options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Note options'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Save'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Change category'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Lock'), findsOneWidget);

    // Template 02 approved Reminder & non-presence of deferred actions
    expect(find.widgetWithText(ListTile, 'Reminder'), findsOneWidget);
    for (final deferred in [
      'Find in note',
      'Make a copy',
      'Share / Export',
      'Delete note',
    ]) {
      expect(find.text(deferred), findsNothing);
    }

    // Touch targets >= 48dp
    final optionTiles = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(ListTile),
    );
    for (final tile in optionTiles.evaluate()) {
      expect(
        tester.getSize(find.byWidget(tile.widget)).height,
        greaterThanOrEqualTo(48),
      );
    }

    await captureImage(tester, 'after-options-sheet.png');

    // 3. Open Category Selection Sub-Sheet
    await tester.tap(find.widgetWithText(ListTile, 'Change category'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Change category'), findsWidgets);
    expect(find.widgetWithText(ListTile, 'Personal'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Work'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Ideas'), findsOneWidget);

    await captureImage(tester, 'after-category-sheet.png');

    // Select 'Work'
    await tester.tap(find.widgetWithText(ListTile, 'Work'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Category changed and sheet dismissed
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Work'), findsOneWidget);
  });

  testWidgets('Capture AFTER compact 320x568 at 2.0x scale in dark theme', (
    tester,
  ) async {
    await openEditor(
      tester,
      noteId: 1,
      size: const Size(320, 568),
      scale: 2.0,
      dark: true,
    );

    // Insert sheet on compact dark
    await tester.tap(find.byTooltip('Insert'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BottomSheet), findsOneWidget);
    await captureImage(tester, 'after-320-insert-sheet-2x.png');

    await tester.tap(find.byTooltip('Close insert sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Options sheet on compact dark
    await tester.tap(find.byTooltip('Note options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(BottomSheet), findsOneWidget);
    await captureImage(tester, 'after-320-options-sheet-2x.png');

    await tester.tap(find.byTooltip('Close note options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });

  for (final config in [
    (const Size(320, 568), 2.0, '320x568 2.0x'),
    (const Size(360, 640), 2.0, '360x640 2.0x'),
    (const Size(393, 852), 1.0, '393x852 1.0x'),
    (const Size(568, 320), 2.0, '568x320 landscape 2.0x'),
    (const Size(800, 1280), 1.5, '800x1280 tablet'),
    (const Size(1280, 800), 1.5, '1280x800 desktop'),
  ]) {
    testWidgets(
      'contextual sheets adapt cleanly to viewport ${config.$3}',
      (tester) async {
        await openEditor(
          tester,
          noteId: 1,
          size: config.$1,
          scale: config.$2,
        );

        // Verify Insert Sheet
        await tester.tap(find.byTooltip('Insert'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final insertSheet = find.byType(BottomSheet);
        expect(insertSheet, findsOneWidget);
        final insertTiles = find.descendant(
          of: insertSheet,
          matching: find.byType(ListTile),
        );
        await tester.ensureVisible(insertTiles.last);
        await tester.pump();
        expect(
          tester.getBottomRight(insertTiles.last).dy,
          lessThanOrEqualTo(config.$1.height),
        );

        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Verify Note Options Sheet
        await tester.tap(find.byTooltip('Note options'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final optionsSheet = find.byType(BottomSheet);
        expect(optionsSheet, findsOneWidget);
        final optionTiles = find.descendant(
          of: optionsSheet,
          matching: find.byType(ListTile),
        );
        await tester.ensureVisible(optionTiles.last);
        await tester.pump();
        expect(
          tester.getBottomRight(optionTiles.last).dy,
          lessThanOrEqualTo(config.$1.height),
        );

        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  }
}
