import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:digital_memory/presentation/widgets/note_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase drift;
  late int pinnedOneId;
  late int pinnedTwoId;
  late int recentId;
  late int attachedId;

  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);

    final db = await AppDatabase.instance.db;
    final now = DateTime.now();
    int at(Duration ago) => now.subtract(ago).millisecondsSinceEpoch;

    await db.update('notes', {
      'category': 'Journal',
      'updated_at': at(const Duration(minutes: 10)),
    }, where: 'id = 1');

    pinnedOneId = 10;
    pinnedTwoId = 11;
    recentId = 12;
    final longId = 13;
    attachedId = 14;

    for (final row in [
      {
        'id': pinnedOneId,
        'title': 'PINNED ONE',
        'category': 'Ideas',
        'content_plain': 'A pinned thought that should remain in place.',
        'content_json': '[{"insert":"A pinned thought\\n"}]',
        'is_pinned': 1,
        'created_at': at(const Duration(hours: 4)),
        'updated_at': at(const Duration(hours: 2)),
      },
      {
        'id': pinnedTwoId,
        'title': 'PINNED TWO',
        'category': 'Research',
        'content_plain': 'A second pinned note with the same timestamp.',
        'content_json': '[{"insert":"Second pinned note\\n"}]',
        'is_pinned': 1,
        'created_at': at(const Duration(hours: 4)),
        'updated_at': at(const Duration(hours: 2)),
      },
      {
        'id': recentId,
        'title': 'RECENT NOTE',
        'category': 'Work',
        'content_plain': 'Most recently edited note in the feed.',
        'content_json': '[{"insert":"Most recent note\\n"}]',
        'created_at': at(const Duration(hours: 3)),
        'updated_at': at(const Duration(minutes: 2)),
      },
      {
        'id': longId,
        'title':
            'A very long note title that needs careful wrapping on narrow devices',
        'category': 'A category with a deliberately long name',
        'content_plain':
            'A long preview with SUPERLONGUNBROKENWORDTHATNEEDSTOBEHANDLEDWITHOUTOVERFLOW and more words to fill the space.',
        'content_json': '[{"insert":"Long preview\\n"}]',
        'created_at': at(const Duration(hours: 3)),
        'updated_at': at(const Duration(minutes: 3)),
      },
      {
        'id': attachedId,
        'title': 'ATTACHED NOTE',
        'category': 'Archive',
        'content_plain': 'This note has a real attachment.',
        'content_json': '[{"insert":"Attachment note\\n"}]',
        'created_at': at(const Duration(hours: 3)),
        'updated_at': at(const Duration(minutes: 1)),
      },
      for (var i = 0; i < 12; i++)
        {
          'id': 20 + i,
          'title': 'SCROLL NOTE $i',
          'category': 'Archive',
          'content_plain':
              'Synthetic scroll note $i for lazy-list verification.',
          'content_json': '[{"insert":"Scroll note $i\\n"}]',
          'created_at': at(Duration(days: 1, minutes: i)),
          'updated_at': at(Duration(days: 1, minutes: i)),
        },
    ]) {
      await db.insert('notes', {
        ...row,
        'is_locked': 0,
        'is_pinned': row['is_pinned'] ?? 0,
        'is_deleted': 0,
      });
    }

    final attachmentFile = File('${f.directory.path}/fixture.pdf');
    await attachmentFile.writeAsString('synthetic pdf');
    await db.insert('attachments', {
      'note_id': attachedId,
      'type': 'file',
      'path': attachmentFile.path,
      'name': 'fixture.pdf',
      'mime': 'application/pdf',
      'sort_index': 0,
      'created_at': at(const Duration(minutes: 1)),
    });
  });

  tearDown(() async {
    WorkspaceAccess.resetForTest();
    await drift.close();
    await f.close();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    double scale = 1,
    bool dark = false,
    bool rtl = false,
    GlobalKey? boundaryKey,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF276863),
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
    );

    Widget home = const HomeScreen();
    if (rtl) {
      home = Directionality(textDirection: TextDirection.rtl, child: home);
    }
    if (boundaryKey != null) {
      home = RepaintBoundary(key: boundaryKey, child: home);
    }

    await tester.pumpWidget(
      f.app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: Theme(data: theme, child: home),
          ),
        ),
        drift: drift,
      ),
    );
    await pumpUntil(
      tester,
      () => find
          .text('Your notes, captured and organized.')
          .evaluate()
          .isNotEmpty,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(homeVmProvider).isLoading);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> cleanUp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  }

  HomeViewModel vmOf(WidgetTester tester) {
    return ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(homeVmProvider);
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/rebrand/evidence/task02/$name');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'library header owns the title, support line and real view toggle',
    (tester) async {
      await open(tester);
      expect(find.text('Your notes, captured and organized.'), findsOneWidget);
      expect(find.text('Notes'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.byTooltip('Search notes, tasks and schedule'),
        findsOneWidget,
      );
      expect(find.byTooltip('List view'), findsOneWidget);
      expect(find.byTooltip('Grid view'), findsOneWidget);
      final listToggle = find.byKey(const ValueKey('notes-view-list'));
      final gridToggle = find.byKey(const ValueKey('notes-view-grid'));
      expect(tester.getSize(listToggle).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(listToggle).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(gridToggle).height, greaterThanOrEqualTo(48));

      final selected = tester.widget<Semantics>(
        find.byKey(const ValueKey('notes-view-list-semantics')),
      );
      expect(selected.properties.selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pinned and recent sections use live data with stable ordering', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);

    final cards = tester.widgetList<NoteCard>(find.byType(NoteCard)).toList();
    expect(cards.length, greaterThanOrEqualTo(2));
    expect(cards[0].note.id, pinnedTwoId);
    expect(cards[1].note.id, pinnedOneId);
    expect(cards[0].note.isPinned, isTrue);
    expect(cards[1].note.isPinned, isTrue);

    final ids = cards.map((card) => card.note.id).toList();
    expect(ids.toSet().length, ids.length);

    final pinnedHeaders = find.text('Pinned');
    expect(pinnedHeaders, findsOneWidget);
    expect(find.text('ATTACHED NOTE'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('view mode is real, persisted and survives tab changes', (
    tester,
  ) async {
    await open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    final vm = container.read(homeVmProvider);
    expect(vm.viewMode, ViewMode.list);

    await tester.tap(find.byKey(const ValueKey('notes-view-grid')));
    await tester.pumpAndSettle();
    expect(vm.viewMode, ViewMode.grid);
    expect(f.prefs.getString('home_view_mode'), 'grid');
    expect(
      tester
          .widgetList<NoteCard>(find.byType(NoteCard))
          .every((c) => !c.isList),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
    await tester.pump(const Duration(milliseconds: 250));
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    await tester.tap(find.byKey(const ValueKey('shell-nav-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, ViewMode.grid);

    await cleanUp(tester);
    await open(tester);
    final restored = vmOf(tester);
    expect(restored.viewMode, ViewMode.grid);
    expect(
      tester
          .widgetList<NoteCard>(find.byType(NoteCard))
          .every((c) => !c.isList),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('card more menu edits, pins and survives persistence', (
    tester,
  ) async {
    await open(tester);
    final more = find.byKey(ValueKey('note-more-$attachedId'));
    expect(more, findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();

    expect(find.text('Edit note'), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Share / Print'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Pin'));
    await pumpUntil(tester, () {
      final vm = vmOf(tester);
      return !vm.isLoading &&
          vm.notes.singleWhere((n) => n.id == attachedId).isPinned;
    });
    await tester.pumpAndSettle();
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);

    expect(
      (await tester.runAsync(() => f.repo.getNote(attachedId)))!.isPinned,
      isTrue,
    );

    await tester.tap(find.byKey(ValueKey('note-more-$attachedId')));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    await tester.tap(find.text('Edit note'));
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
    );
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('secondary click opens the same real note actions', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('ATTACHED NOTE'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Edit note'), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('delete follows confirmation and undo restores the note', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(ValueKey('note-more-$attachedId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete note?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(
      tester,
      () =>
          find.text('Note hidden; retained for recovery').evaluate().isNotEmpty,
    );
    expect(find.text('ATTACHED NOTE'), findsNothing);

    await tester.pump(const Duration(milliseconds: 350));
    await tester.ensureVisible(find.text('Undo'));
    await tester.tap(find.text('Undo'));
    await pumpUntil(
      tester,
      () => find.text('ATTACHED NOTE').evaluate().isNotEmpty,
    );
    ScaffoldMessenger.of(
      tester.element(find.byType(HomeScreen)),
    ).clearSnackBars();
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pointer hover and keyboard traversal exercise card states', (
    tester,
  ) async {
    await open(tester);
    final card = find.byType(NoteCard).first;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: tester.getCenter(card));
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(card));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('private note content is masked in the Notes Library', (
    tester,
  ) async {
    await open(tester);
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Locked note'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('PRIVATE TITLE'), findsNothing);
    expect(find.text('PRIVATE BODY'), findsNothing);
    expect(find.text('PRIVATE TAG'), findsNothing);
    expect(find.text('PRIVATE FILE'), findsNothing);
    expect(find.text('Locked note'), findsOneWidget);
    expect(find.byTooltip('Note actions'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('last card stays above the shared FAB and remains tappable', (
    tester,
  ) async {
    await open(tester);
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('SCROLL NOTE 11'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    final lastCard = find.ancestor(
      of: find.text('SCROLL NOTE 11'),
      matching: find.byType(NoteCard),
    );
    final cardRect = tester.getRect(lastCard);
    final fabRect = tester.getRect(
      find.byKey(const ValueKey('quick-create-control')),
    );
    expect(cardRect.bottom, lessThanOrEqualTo(fabRect.top));
    await tester.tap(find.text('SCROLL NOTE 11'));
    await pumpUntil(
      tester,
      () => find.byType(NotePreviewScreen).evaluate().isNotEmpty,
    );
    expect(find.byType(NotePreviewScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL and 200% text scale do not overflow the library', (
    tester,
  ) async {
    await open(tester, scale: 2, rtl: true, size: const Size(320, 568));
    expect(find.text('Your notes, captured and organized.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notes-view-list')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('global search remains one shared search surface', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Notes'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Tasks'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Schedule'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'RECENT');
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(
      tester,
      () => find
          .descendant(
            of: find.byType(SearchScreen),
            matching: find.text('RECENT NOTE'),
          )
          .evaluate()
          .isNotEmpty,
    );
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('screenshot matrix: responsive list and grid states', (
    tester,
  ) async {
    final key = GlobalKey();
    final sizes = <(String, Size, double, bool)>[
      ('320x568', const Size(320, 568), 1.0, false),
      ('360x800', const Size(360, 800), 1.0, false),
      ('393x852', const Size(393, 852), 1.0, false),
      ('430x932', const Size(430, 932), 1.0, false),
      ('600x960', const Size(600, 960), 1.0, false),
      ('768x1024', const Size(768, 1024), 1.0, false),
      ('1024x768', const Size(1024, 768), 1.0, false),
      ('1280x800', const Size(1280, 800), 1.0, false),
      ('1440x900', const Size(1440, 900), 1.0, false),
      ('1920x1080', const Size(1920, 1080), 1.0, false),
      ('393x852-dark', const Size(393, 852), 1.0, true),
      ('320x568-2x', const Size(320, 568), 2.0, false),
      ('393x852-1.6x', const Size(393, 852), 1.6, false),
    ];

    for (final entry in sizes) {
      await open(
        tester,
        size: entry.$2,
        scale: entry.$3,
        dark: entry.$4,
        boundaryKey: key,
      );
      await tester.runAsync(() => vmOf(tester).setViewMode(ViewMode.list));
      await tester.pumpAndSettle();
      await capture(tester, key, '${entry.$1}-list.png');
      await cleanUp(tester);
    }

    for (final entry in [
      ('393x852', const Size(393, 852), false),
      ('768x1024', const Size(768, 1024), false),
      ('1440x900', const Size(1440, 900), false),
      ('393x852-dark', const Size(393, 852), true),
    ]) {
      await open(tester, size: entry.$2, dark: entry.$3, boundaryKey: key);
      await tester.runAsync(() => vmOf(tester).setViewMode(ViewMode.grid));
      await tester.pumpAndSettle();
      await capture(tester, key, '${entry.$1}-grid.png');
      await cleanUp(tester);
    }
    expect(tester.takeException(), isNull);
  });
}
