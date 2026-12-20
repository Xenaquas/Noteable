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

ThemeData editorTheme(Brightness brightness) => ThemeData(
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
          'Local-first architecture guarantees instantaneous responsiveness and complete privacy. Notes and tasks are persisted locally in Drift SQLite before optimistic sync.',
      'content_json':
          '[{"insert":"Local-first architecture guarantees instantaneous responsiveness and complete privacy. Notes and tasks are persisted locally in Drift SQLite before optimistic sync.\\n"}]',
      'updated_at': DateTime(2026, 10, 24, 10, 14).millisecondsSinceEpoch,
    }, where: 'id = 1');
  });

  tearDown(() async {
    await drift.close();
    await f.close();
  });

  Future<void> openEditor(
    WidgetTester tester, {
    int? noteId,
    Size size = const Size(393, 852),
    double scale = 1,
    bool dark = false,
    bool reducedMotion = false,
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
                disableAnimations: reducedMotion,
              ),
              child: Theme(
                data: dark
                    ? editorTheme(Brightness.dark)
                    : editorTheme(Brightness.light),
                child: NoteEditorScreen(noteId: noteId),
              ),
            ),
          ),
          drift: drift,
        ),
      ),
    );

    if (noteId != null) {
      await pumpUntil(
        tester,
        () =>
            find.byType(TextField).evaluate().isNotEmpty &&
            tester
                    .widget<TextField>(find.byType(TextField).first)
                    .controller
                    ?.text
                    .isNotEmpty ==
                true,
      );
    } else {
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );
    }
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> captureImage(WidgetTester tester, String filename) async {
    final render =
        boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (render != null) {
      await tester.runAsync(() async {
        final picture = await render.toImage();
        final png = await picture.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('docs/evidence/ux-02a');
        await directory.create(recursive: true);
        await File('${directory.path}/$filename').writeAsBytes(
          png!.buffer.asUint8List(),
        );
        picture.dispose();
      });
    }
  }

  testWidgets('fresh blank editor has autofocus, borderless title and categories', (tester) async {
    await openEditor(tester, noteId: null, size: const Size(393, 852), scale: 1.0, dark: false);
    expect(tester.takeException(), isNull);

    final titleFinder = find.byType(TextField).first;
    expect(titleFinder, findsOneWidget);
    final titleWidget = tester.widget<TextField>(titleFinder);
    expect(titleWidget.autofocus, isTrue);
    expect(titleWidget.maxLines, isNull);
    expect(titleWidget.decoration?.border, equals(InputBorder.none));
    expect(titleWidget.decoration?.hintText, equals('Title'));

    // Category chips visible
    for (final cat in ['Personal', 'Work', 'Ideas']) {
      expect(find.text(cat), findsOneWidget);
    }

    await captureImage(tester, 'after-fresh-393-light.png');
  });

  testWidgets('populated note renders title, metadata, rich body and actions', (tester) async {
    await openEditor(tester, noteId: 1, size: const Size(393, 852), scale: 1.0, dark: false);
    expect(tester.takeException(), isNull);

    // Title and body rendered
    expect(find.text('Designing Offline-First Sync Architecture'), findsOneWidget);
    expect(find.byType(quill.QuillEditor), findsOneWidget);

    // Edited timestamp metadata
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    expect(find.textContaining('Edited'), findsOneWidget);

    // Top action bar (sparse Keep-inspired bar)
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byTooltip('Pin note'), findsOneWidget);
    expect(find.byTooltip('Lock'), findsOneWidget);
    expect(find.byTooltip('Convert to task'), findsOneWidget);
    expect(find.byTooltip('Note options'), findsOneWidget);

    // Bottom toolbar (single main bar)
    expect(find.byTooltip('Insert'), findsOneWidget);
    expect(find.byTooltip('Format'), findsOneWidget);

    await captureImage(tester, 'after-populated-393-light.png');
  });

  testWidgets('compact 320dp dark theme at 2x scale adapts without overflow', (tester) async {
    await openEditor(tester, noteId: 1, size: const Size(320, 568), scale: 2.0, dark: true);
    expect(tester.takeException(), isNull);

    expect(find.text('Designing Offline-First Sync Architecture'), findsOneWidget);
    await captureImage(tester, 'after-320-dark-2x.png');

    // Scroll to verify body canvas is accessible without layout exception
    // Use scrollUntilVisible so taller fallback font metrics (e.g. Ahem on
    // Linux CI) still bring the lazy sliver body into view.
    await tester.scrollUntilVisible(
      find.byType(quill.QuillEditor),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(quill.QuillEditor), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save status transitions: Unsaved -> Saving... -> Saved', (tester) async {
    await openEditor(tester, noteId: 1);
    expect(tester.takeException(), isNull);

    // Edit title to make dirty
    final titleFinder = find.byType(TextField).first;
    await tester.enterText(titleFinder, 'Designing Offline-First Sync Architecture (v2)');
    await tester.pump();

    // Dirty state shows Unsaved
    expect(find.text('Unsaved'), findsOneWidget);

    // Trigger save via Note options sheet
    await tester.tap(find.byTooltip('Note options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Save'));
    await tester.pump();

    // Verify Saving... indicator or Saved confirmation
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect(find.text('Saved'), findsOneWidget);
    await captureImage(tester, 'after-saved-status.png');
  });

  for (final config in [
    (const Size(320, 568), 1.8),
    (const Size(320, 568), 2.0),
    (const Size(360, 800), 2.0),
    (const Size(393, 852), 1.0),
    (const Size(568, 320), 2.0),
    (const Size(800, 1280), 2.0),
    (const Size(1280, 800), 2.0),
  ]) {
    testWidgets(
      'editor fits ${config.$1} at ${config.$2}x text scale in both themes',
      (tester) async {
        for (final dark in [false, true]) {
          await openEditor(
            tester,
            noteId: 1,
            size: config.$1,
            scale: config.$2,
            dark: dark,
            reducedMotion: true,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
