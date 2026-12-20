import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:digital_memory/presentation/widgets/note_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

ThemeData landingTheme(Brightness brightness) => ThemeData(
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
    const fonts = String.fromEnvironment('UX_FONT_DIR');
    if (fonts.isNotEmpty) {
      await ui.loadFontFromList(
        await File('$fonts/roboto-regular.ttf').readAsBytes(),
        fontFamily: 'Roboto',
      );
      await ui.loadFontFromList(
        await File('$fonts/materialicons-regular.otf').readAsBytes(),
        fontFamily: 'MaterialIcons',
      );
    }
  });

  setUp(() async {
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    final db = await AppDatabase.instance.db;
    await db.update('notes', {
      'is_pinned': 1,
      'category': 'Ideas',
      'updated_at': DateTime(2026, 10, 20).millisecondsSinceEpoch,
    }, where: 'id = 1');
    await db.update('notes', {'category': 'PRIVATE TAG'}, where: 'id = 2');
    await db.insert('notes', {
      'id': 3,
      'title': 'Weekend reading list',
      'category': 'Personal',
      'content_plain': 'Make room for a few good ideas this weekend.',
      'content_json': '[{"insert":"Reading list\\n"}]',
      'created_at': DateTime(2026, 10, 21).millisecondsSinceEpoch,
      'updated_at': DateTime(2026, 10, 21).millisecondsSinceEpoch,
    });
  });
  tearDown(() async {
    await drift.close();
    await f.close();
  });

  Future<HomeViewModel> open(
    WidgetTester tester, {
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
                    ? landingTheme(Brightness.dark)
                    : landingTheme(Brightness.light),
                child: const HomeScreen(),
              ),
            ),
          ),
          drift: drift,
        ),
      ),
    );
    final vm = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(homeVmProvider);
    await pumpUntil(tester, () => !vm.isLoading && vm.notes.length == 3);
    await tester.pumpAndSettle();
    return vm;
  }

  void redacted(WidgetTester tester) {
    final tree = tester
        .getSemantics(find.byType(Scaffold).first)
        .toStringDeep();
    for (final secret in [
      'PRIVATE TITLE',
      'PRIVATE BODY',
      'PRIVATE TAG',
      'PRIVATE FILE',
    ]) {
      expect(tree, isNot(contains(secret)));
      expect(find.textContaining(secret), findsNothing);
    }
  }

  for (final dark in [false, true]) {
    testWidgets('render landing ${dark ? 'dark' : 'light'}', (tester) async {
      await open(
        tester,
        size: dark ? const Size(320, 568) : const Size(393, 852),
        scale: dark ? 2 : 1,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
      const phase = String.fromEnvironment('UX_CAPTURE');
      if (phase.isNotEmpty) {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await render.toImage();
          final png = await picture.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory('docs/evidence/ux-01a');
          await directory.create(recursive: true);
          await File(
            '${directory.path}/$phase-${dark ? '320-dark-2x' : '393-light'}.png',
          ).writeAsBytes(png!.buffer.asUint8List());
          picture.dispose();
        });
      }
    });
  }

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
      'landing fits ${config.$1} at ${config.$2}x in both themes and views',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final vm = await open(
            tester,
            size: config.$1,
            scale: config.$2,
            reducedMotion: true,
          );
          for (final dark in [false, true]) {
            final context = tester.element(find.byType(HomeScreen));
            final theme = Theme.of(context);
            // Rebuild the existing scope so the real persisted view setting survives.
            if (dark) {
              await tester.pumpWidget(
                RepaintBoundary(
                  key: boundary,
                  child: f.app(
                    Builder(
                      builder: (context) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(config.$2),
                          disableAnimations: true,
                        ),
                        child: Theme(
                          data: landingTheme(Brightness.dark),
                          child: const HomeScreen(),
                        ),
                      ),
                    ),
                    drift: drift,
                  ),
                ),
              );
            }
            for (final mode in ViewMode.values) {
              await tester.runAsync(() => vm.setViewMode(mode));
              await tester.pumpAndSettle();
              expect(
                find.text('Your notes, captured and organized.'),
                findsOneWidget,
              );
              final toggle = find.byKey(ValueKey('notes-view-${mode.name}'));
              expect(toggle, findsOneWidget);
              expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
              redacted(tester);
              // Visit the rest of the one feed, including lazy grid metadata.
              final scroll = tester
                  .state<ScrollableState>(
                    find
                        .descendant(
                          of: find.byType(CustomScrollView).first,
                          matching: find.byType(Scrollable),
                        )
                        .first,
                  )
                  .position;
              scroll.jumpTo(scroll.maxScrollExtent);
              await tester.pumpAndSettle();
              redacted(tester);
              expect(
                tester.takeException(),
                isNull,
                reason: '$mode dark=$dark ${theme.brightness}',
              );
              scroll.jumpTo(0);
              await tester.pumpAndSettle();
            }
          }
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('sections partition notes once and preserve each selected sort', (
    tester,
  ) async {
    final vm = await open(tester);
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('shell-nav-1')))
          .properties
          .selected,
      isTrue,
    );
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    for (final sort in SortOption.values) {
      await tester.runAsync(() => vm.setSort(sort));
      await tester.pumpAndSettle();
      final expected = [
        ...vm.notes.where((n) => n.isPinned),
        ...vm.notes.where((n) => !n.isPinned),
      ].map((n) => n.id).toList();
      final cards = tester
          .widgetList<NoteCard>(find.byType(NoteCard))
          .map((c) => c.note.id)
          .toList();
      expect(cards, expected);
      expect(cards.toSet().length, cards.length);
    }
    await tester.runAsync(() async {
      final db = await AppDatabase.instance.db;
      await db.update('notes', {'is_pinned': 0}, where: 'id = 1');
      await vm.loadNotes();
    });
    await tester.pumpAndSettle();
    expect(find.text('Pinned'), findsNothing);
    expect(find.text('Recent'), findsOneWidget);
    await tester.longPress(find.text('PUBLIC TITLE'));
    await tester.pumpAndSettle();
    expect(find.text('Pin'), findsOneWidget);
    await tester.tap(find.text('Pin'));
    await pumpUntil(
      tester,
      () => !vm.isLoading && vm.notes.singleWhere((n) => n.id == 1).isPinned,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pinned'), findsOneWidget);
  });

  testWidgets(
    'rapid view switching opens Search, Back, note and one-tap capture',
    (tester) async {
      final vm = await open(tester);
      for (final mode in ViewMode.values) {
        await tester.runAsync(() => vm.setViewMode(mode));
        await tester.pumpAndSettle();
        for (final destination in ['search', 'note']) {
          await tester.runAsync(vm.toggleViewMode);
          await tester.pump();
          await tester.runAsync(vm.toggleViewMode);
          await tester.pump();
          await tester.tap(
            destination == 'search'
                ? find.byTooltip('Search notes, tasks and schedule')
                : find.text('PUBLIC TITLE').last,
          );
          await pumpUntil(
            tester,
            () => destination == 'search'
                ? find.byType(SearchScreen).evaluate().isNotEmpty
                : find
                      .descendant(
                        of: find.byType(NotePreviewScreen),
                        matching: find.text('PUBLIC TITLE'),
                      )
                      .evaluate()
                      .isNotEmpty,
          );
          await tester.pumpAndSettle();
          expect(
            find.byType(
              destination == 'search' ? SearchScreen : NotePreviewScreen,
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<Semantics>(find.byKey(const ValueKey('shell-nav-1')))
                .properties
                .selected,
            isTrue,
          );
          expect(find.byType(EditableText), findsNothing);
          expect(vm.viewMode, mode);
          expect(tester.testTextInput.isVisible, isFalse);
        }
      }
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(find.byTooltip('Create note'));
      await pumpUntil(
        tester,
        () =>
            find.byType(NoteEditorScreen).evaluate().isNotEmpty &&
            find.byType(TextField).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('card metadata wraps and locked card excludes raw secrets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    try {
      final note = NoteEntity(
        id: 9,
        title: 'PRIVATE TITLE',
        category: 'PRIVATE TAG',
        contentJson: '',
        contentPlain: 'PRIVATE BODY',
        isLocked: false,
        isPinned: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final attachments = [
        for (final ext in ['pdf', 'png', 'mp3', 'mp4', 'txt'])
          AttachmentEntity(
            id: null,
            noteId: 9,
            name: 'PRIVATE FILE',
            localPath: 'private.$ext',
            extension: ext,
            type: 'file',
            sortIndex: 0,
          ),
      ];
      for (final locked in [false, true]) {
        for (final mode in ViewMode.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: NoteCard(
                        note: note.copyWith(isLocked: locked),
                        category: note.category,
                        updatedAt: note.updatedAt,
                        attachments: attachments,
                        backgroundImagePath: locked
                            ? 'PRIVATE IMAGE.png'
                            : null,
                        isList: mode == ViewMode.list,
                        onTap: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (locked) {
            redacted(tester);
            expect(find.byType(Image), findsNothing);
          } else {
            expect(find.text('PDF'), findsOneWidget);
            expect(find.text('+1 more'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        }
      }
      await tester.pumpWidget(const SizedBox());
    } finally {
      semantics.dispose();
    }
  });
}
