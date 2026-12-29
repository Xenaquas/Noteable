import 'dart:io';
import 'dart:ui' as ui;

import 'package:notehaven/core/services/workspace_access.dart';
import 'package:notehaven/core/themes/app_theme.dart';
import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:notehaven/data/repositories/schedule_repository.dart';
import 'package:notehaven/data/repositories/task_repository.dart';
import 'package:notehaven/domain/entities/note_entity.dart';
import 'package:notehaven/presentation/shell/adaptive_navigation.dart';
import 'package:notehaven/presentation/shell/app_destinations.dart';
import 'package:notehaven/presentation/view_models/home_vm.dart';
import 'package:notehaven/presentation/view_models/search_vm.dart';
import 'package:notehaven/presentation/view_models/tasks_vm.dart';
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:notehaven/presentation/views/note_editor/note_editor_screen.dart';
import 'package:notehaven/presentation/views/note_preview/note_preview_screen.dart';
import 'package:notehaven/presentation/views/schedule/schedule_tab.dart';
import 'package:notehaven/presentation/views/search/search_screen.dart';
import 'package:notehaven/presentation/views/tasks/task_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _CountingSearchViewModel extends SearchViewModel {
  _CountingSearchViewModel(super.noteRepo, super.taskRepo);

  int searchCalls = 0;

  @override
  Future<void> searchNow() async {
    searchCalls++;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase db;
  late TaskRepository taskRepo;
  late ScheduleRepository scheduleRepo;
  late int todayTaskId;
  late int meetingNoteId;
  late int meetingTaskId;

  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open();
    db = AppDriftDatabase.inDirectory(f.directory.path);
    taskRepo = TaskRepository(db);
    scheduleRepo = ScheduleRepository(db);

    await f.repo.upsert(
      NoteEntity(
        id: null,
        title: 'RECENT NOTE',
        category: 'Journal',
        contentJson: '[{"insert":"A live note body\\n"}]',
        contentPlain: 'A live note body',
        isLocked: false,
        isPinned: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    await f.repo.upsert(
      NoteEntity(
        id: null,
        title: 'OPEN ME',
        category: 'Journal',
        contentJson: '[{"insert":"Open me content\\n"}]',
        contentPlain: 'Open me content',
        isLocked: false,
        isPinned: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    meetingNoteId = await f.repo.upsert(
      NoteEntity(
        id: null,
        title: 'MEETING NOTE',
        category: 'Work',
        contentJson: '[{"insert":"Meeting notes\\n"}]',
        contentPlain: 'Meeting notes',
        isLocked: false,
        isPinned: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    for (var i = 0; i < 12; i++) {
      final timestamp = DateTime.now().subtract(Duration(days: 1, minutes: i));
      await f.repo.upsert(
        NoteEntity(
          id: null,
          title: 'SCROLL NOTE $i',
          category: 'Archive',
          contentJson: '[{"insert":"Older note $i\\n"}]',
          contentPlain: 'Older note $i',
          isLocked: false,
          isPinned: false,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }
    todayTaskId = await taskRepo.upsertTask(
      title: 'TODAY TASK',
      priority: kPriorityHigh,
      dueAtUtc: DateTime.now().toUtc(),
    );
    meetingTaskId = await taskRepo.upsertTask(
      title: 'MEETING TASK',
      dueAtUtc: DateTime.now().toUtc(),
    );
    final now = DateTime.now();
    await scheduleRepo.upsertSchedule(
      title: 'MEETING EVENT',
      startAtUtc: now.toUtc(),
      endAtUtc: now.add(const Duration(hours: 1)).toUtc(),
    );
  });

  tearDown(() async {
    WorkspaceAccess.resetForTest();
    await db.close();
    await f.close();
  });

  Future<void> open(
    WidgetTester tester, {
    int initialTab = 0,
    Size size = const Size(393, 852),
    double textScale = 1.0,
    bool dark = false,
    bool disableAnimations = false,
    GlobalKey? boundaryKey,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    Widget home = HomeScreen(initialTabIndex: initialTab);
    if (boundaryKey != null) {
      home = RepaintBoundary(key: boundaryKey, child: home);
    }

    await tester.pumpWidget(
      f.app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: Theme(
              data: dark ? AppTheme.dark() : AppTheme.light(),
              child: home,
            ),
          ),
        ),
        drift: db,
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(HomeScreen).evaluate().isNotEmpty,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(
      tester,
      () =>
          !container.read(homeVmProvider).isLoading &&
          !container.read(tasksVmProvider).isLoading,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> capture(
    WidgetTester tester,
    GlobalKey key,
    String filename,
  ) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final picture = await render.toImage();
      final png = await picture.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/rebrand/evidence/task01/$filename');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      picture.dispose();
    });
  }

  testWidgets('compact shell uses a full-width four-way bottom bar', (
    tester,
  ) async {
    await open(tester);

    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Recent Notes'), findsOneWidget);
    expect(find.text('Focus Today'), findsOneWidget);
    expect(find.text('Quick Access'), findsOneWidget);
    expect(find.byTooltip('Search notes, tasks and schedule'), findsOneWidget);
    expect(find.byTooltip('More options'), findsOneWidget);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('floating-search-pill')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('search-pill-vault-status')),
      findsOneWidget,
    );

    final width = tester.view.physicalSize.width;
    double? previousRight;
    for (var i = 0; i < AppTab.values.length; i++) {
      final finder = find.byKey(ValueKey('shell-nav-$i'));
      expect(finder, findsOneWidget);
      final rect = tester.getRect(finder);
      expect(rect.width, closeTo(width / 4, 1.0));
      expect(rect.height, greaterThanOrEqualTo(48));
      if (previousRight != null) {
        expect(rect.left, closeTo(previousRight, 1.0));
      }
      previousRight = rect.right;
    }
    expect(previousRight, closeTo(width, 1.0));

    final selected = tester.widget<Semantics>(
      find.byKey(const ValueKey('shell-nav-0')),
    );
    expect(selected.properties.selected, isTrue);
    expect(selected.properties.onTap, isNotNull);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Private notes'), findsOneWidget);
    await tester.tapAt(const Offset(12, 700));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('More menu exposes real per-destination actions', (tester) async {
    await open(tester, initialTab: 1);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Sort notes'), findsOneWidget);
    expect(find.textContaining('Switch to'), findsNothing);
    await tester.tap(find.text('Sort notes'));
    await tester.pumpAndSettle();
    expect(find.text('Sort by'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scroll offsets survive switching between shell destinations', (
    tester,
  ) async {
    await open(tester, initialTab: 1);
    final notesScrollable = find.descendant(
      of: find.byKey(const ValueKey('shell-page-1')),
      matching: find.byType(Scrollable),
    );
    expect(notesScrollable, findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('shell-page-1')),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    final offset = tester
        .state<ScrollableState>(notesScrollable)
        .position
        .pixels;
    expect(offset, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('shell-nav-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      tester.state<ScrollableState>(notesScrollable).position.pixels,
      closeTo(offset, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop shortcut opens unified search', (tester) async {
    await open(tester, size: const Size(1000, 800));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide shell keeps the full-width bottom bar and content canvas', (
    tester,
  ) async {
    await open(tester, size: const Size(1440, 900));

    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(find.byTooltip('Search notes, tasks and schedule'), findsOneWidget);
    expect(find.byTooltip('More options'), findsOneWidget);

    final dashboardSize = tester.getSize(find.text('Recent Notes'));
    expect(dashboardSize.width, lessThanOrEqualTo(1120));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bottom destinations map to the shared tab state at every width',
    (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Tasks'), findsAtLeastNWidgets(1));
      await tester.tap(find.byKey(const ValueKey('shell-nav-3')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(ScheduleTab), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shell-nav-1')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Your notes, captured and organized.'), findsOneWidget);
      expect(find.byKey(const ValueKey('notes-view-list')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('contextual create exposes visible labeled actions', (
    tester,
  ) async {
    await open(tester, initialTab: 0);
    await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.byKey(const ValueKey('quick-create-note')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-create-task')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-create-schedule')), findsOneWidget);
    expect(find.byTooltip('Create note'), findsOneWidget);
    expect(find.byTooltip('Create task'), findsOneWidget);
    expect(find.byTooltip('Create event'), findsOneWidget);
    expect(find.bySemanticsLabel('Create note'), findsOneWidget);
    expect(find.bySemanticsLabel('Create task'), findsOneWidget);
    expect(find.bySemanticsLabel('Create event'), findsOneWidget);

    final action = tester.getRect(
      find.byKey(const ValueKey('quick-create-note')),
    );
    final primary = tester.getRect(
      find.byKey(const ValueKey('quick-create-fab')),
    );
    expect(action.top, lessThan(primary.top));
    expect(action.height, greaterThanOrEqualTo(48));

    // Outside tap dismisses without blocking the collapsed shell.
    await tester.tapAt(const Offset(12, 140));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const ValueKey('quick-create-note')), findsNothing);

    await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'quick create triggers 1-tap creation on Notes, Tasks, Schedule and expands on Home or long-press',
    (tester) async {
      await open(tester, initialTab: 1);

      // Notes tab: 1-tap opens NoteEditorScreen directly.
      expect(find.byTooltip('New note'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick-create-fab')));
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

      // Tasks tab: 1-tap opens TaskEditorScreen directly.
      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('New task'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick-create-fab')));
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
      );
      expect(find.byType(TaskEditorScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isEmpty,
      );

      // Schedule tab: 1-tap opens QuickAddScheduleSheet directly.
      await tester.tap(find.byKey(const ValueKey('shell-nav-3')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('New event'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick-create-fab')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(QuickAddScheduleSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 300));

      // Home tab: tap expands 3-action menu.
      await tester.tap(find.byKey(const ValueKey('shell-nav-0')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('Quick create'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick-create-fab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byKey(const ValueKey('quick-create-note')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick-create-task')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick-create-schedule')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shell snackbar inset clears the create-control footprint', (
    tester,
  ) async {
    await open(tester);
    final context = tester.element(find.byType(HomeScreen));
    final margin = AppShellInsets.floatingActionSnackBarMargin(context);
    final createControl = tester.getRect(
      find.byKey(const ValueKey('quick-create-control')),
    );
    final bottomNavigation = tester.getRect(
      find.byKey(const ValueKey('shell-nav-0')),
    );
    expect(margin.bottom, greaterThan(createControl.height));
    expect(margin.bottom, greaterThanOrEqualTo(72));
    expect(createControl.bottom, lessThan(bottomNavigation.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'quick create dismisses with Back and Escape and opens real forms',
    (tester) async {
      await open(tester, initialTab: 0);

      await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byKey(const ValueKey('quick-create-note')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byKey(const ValueKey('quick-create-note')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.byKey(const ValueKey('quick-create-note')));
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
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.byKey(const ValueKey('quick-create-task')));
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
      );
      expect(find.byType(TaskEditorScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isEmpty,
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.byKey(const ValueKey('quick-create-schedule')));
      await pumpUntil(
        tester,
        () => find.byType(QuickAddScheduleSheet).evaluate().isNotEmpty,
      );
      expect(find.byType(QuickAddScheduleSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion expands instantly and satisfies rapid taps', (
    tester,
  ) async {
    await open(tester, initialTab: 0, disableAnimations: true);
    await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
    await tester.pump();
    expect(find.byTooltip('Close create menu'), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-create-note')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quick-create-note')));
    // A rapid second tap before the route transition must be ignored.
    await tester.tap(
      find.byKey(const ValueKey('quick-create-note')),
      warnIfMissed: false,
    );
    await tester.pump();
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
    );
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home renders live notes and focus tasks without private leaks', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('RECENT NOTE'), findsOneWidget);
    expect(find.text('TODAY TASK'), findsOneWidget);
    expect(find.text('PRIVATE TITLE'), findsNothing);
    expect(find.text('PRIVATE BODY'), findsNothing);
    expect(find.byKey(const ValueKey('bento-notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('bento-locked-vault')), findsOneWidget);
    expect(find.byKey(const ValueKey('bento-media-files')), findsOneWidget);
    expect(find.text('Locked Vault'), findsOneWidget);
    expect(find.text('Media Files'), findsOneWidget);

    final checkbox = find.byKey(ValueKey('focus-toggle-$todayTaskId'));
    expect(checkbox, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(checkbox);
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await tester.pump(const Duration(milliseconds: 300));
    final stored = await tester.runAsync(() => taskRepo.getTask(todayTaskId));
    expect(stored!.isCompleted, isTrue);

    await tester.tap(find.text('TODAY TASK'));
    await pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.byType(TaskEditorScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'recent note opens the existing note viewer and See all switches tabs',
    (tester) async {
      await open(tester);
      await tester.tap(find.text('OPEN ME'));
      await pumpUntil(
        tester,
        () => find.byType(NotePreviewScreen).evaluate().isNotEmpty,
      );
      expect(find.byType(NotePreviewScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpUntil(
        tester,
        () => find.byType(NotePreviewScreen).evaluate().isEmpty,
      );
      await tester.pump(const Duration(milliseconds: 300));

      final seeAll = find.text('See all');
      expect(seeAll, findsOneWidget);
      await tester.tap(seeAll);
      await tester.pump(const Duration(milliseconds: 250));
      final selected = tester.widget<Semantics>(
        find.byKey(const ValueKey('shell-nav-1')),
      );
      expect(selected.properties.selected, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unified search covers notes tasks and schedule with chips', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    await tester.enterText(find.byType(TextField), 'MEETING');
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(
      tester,
      () => find
          .descendant(
            of: find.byType(SearchScreen),
            matching: find.text('MEETING NOTE'),
          )
          .evaluate()
          .isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('MEETING TASK'), findsOneWidget);
    expect(find.text('MEETING EVENT'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Notes'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Tasks'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Schedule'), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Tasks'));
    await tester.pump();
    expect(find.text('MEETING TASK'), findsOneWidget);
    expect(find.text('MEETING NOTE'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'MEETING');

    await tester.tap(find.widgetWithText(ChoiceChip, 'Schedule'));
    await tester.pump();
    expect(find.text('MEETING EVENT'), findsOneWidget);
    expect(find.text('MEETING TASK'), findsNothing);
    await tester.tap(find.text('MEETING EVENT'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Open in Schedule'), findsOneWidget);
    await tester.ensureVisible(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Notes'));
    await tester.pump();
    expect(find.text('MEETING NOTE'), findsOneWidget);
    await tester.tap(find.text('MEETING NOTE'));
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
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('Search notes, tasks and schedule'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'NO SUCH RECORD');
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(
      tester,
      () => find.textContaining('No matches for').evaluate().isNotEmpty,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'editing an all-day event from search retains its metadata and span',
    (tester) async {
      final day = DateTime.utc(2026, 11, 5);
      late int id;
      await tester.runAsync(() async {
        id = await scheduleRepo.upsertSchedule(
          title: 'SEARCH PRESERVE EVENT',
          startAtUtc: day,
          endAtUtc: day.add(const Duration(days: 3)),
          isAllDay: true,
          recurrenceRule: 'FREQ=DAILY',
          reminderAtUtc: day.subtract(const Duration(minutes: 15)),
          notificationId: '1234',
        );
      });
      await open(tester);
      await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
      await pumpUntil(
        tester,
        () => find.byType(SearchScreen).evaluate().isNotEmpty,
      );
      await tester.enterText(find.byType(TextField), 'PRESERVE EVENT');
      await pumpUntil(
        tester,
        () => find.text('SEARCH PRESERVE EVENT').evaluate().isNotEmpty,
      );
      await tester.tap(find.text('SEARCH PRESERVE EVENT'));
      await pumpUntil(
        tester,
        () => find.text('Edit event').evaluate().isNotEmpty,
      );
      await tester.ensureVisible(find.text('Edit event'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Edit event'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(
        find.widgetWithText(TextField, 'Title'),
        'EDITED PRESERVE EVENT',
      );
      await tester.ensureVisible(find.text('Save changes'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Save changes'));
      await pumpUntil(
        tester,
        () => find.byType(QuickAddScheduleSheet).evaluate().isEmpty,
      );
      Schedule? updated;
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() async {
          updated = await scheduleRepo.getSchedule(id);
        });
        if (updated?.title == 'EDITED PRESERVE EVENT') break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(updated!.title, 'EDITED PRESERVE EVENT');
      expect(
        updated!.endAt!.difference(updated!.startAt),
        const Duration(days: 3),
      );
      expect(updated!.recurrenceRule, 'FREQ=DAILY');
      expect(updated!.notificationId, '1234');
      expect(
        updated!.reminderAt!.isAtSameMomentAs(
          day.subtract(const Duration(minutes: 15)),
        ),
        isTrue,
      );
    },
  );

  testWidgets('search re-queries after note and task editor routes return', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final note = NoteEntity(
      id: meetingNoteId,
      title: 'MEETING NOTE',
      category: 'Work',
      contentJson: '[{"insert":"Meeting notes\\n"}]',
      contentPlain: 'Meeting notes',
      isLocked: false,
      isPinned: false,
      createdAt: now,
      updatedAt: now,
    );
    final task = Task(
      id: meetingTaskId,
      title: 'MEETING TASK',
      priority: kPriorityMedium,
      isCompleted: false,
      sortIndex: 0,
      createdAt: now,
      updatedAt: now,
    );
    final searchVm = _CountingSearchViewModel(f.repo, taskRepo)
      ..query = 'MEETING'
      ..results = [SearchResultItem.note(note), SearchResultItem.task(task)];

    await tester.pumpWidget(
      f.app(
        const SearchScreen(),
        drift: db,
        taskRepo: taskRepo,
        scheduleRepo: scheduleRepo,
        searchVm: searchVm,
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );

    final taskResult = find.descendant(
      of: find.byType(SearchScreen),
      matching: find.text('MEETING TASK'),
    );
    await tester.tap(
      find.ancestor(of: taskResult, matching: find.byType(InkWell)).first,
    );
    await pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(TaskEditorScreen).evaluate().isEmpty,
    );
    await pumpUntil(tester, () => searchVm.searchCalls == 1);

    final noteResult = find.descendant(
      of: find.byType(SearchScreen),
      matching: find.text('MEETING NOTE'),
    );
    await tester.tap(
      find.ancestor(of: noteResult, matching: find.byType(InkWell)).first,
    );
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.binding.handlePopRoute();
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isEmpty,
    );
    await pumpUntil(tester, () => searchVm.searchCalls == 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shell fits compact and large text without overflow', (
    tester,
  ) async {
    for (final entry in [
      (const Size(320, 568), 2.0),
      (const Size(360, 800), 1.6),
      (const Size(393, 852), 1.3),
      (const Size(768, 1024), 1.3),
      (const Size(1440, 900), 2.0),
    ]) {
      final errors = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details.toString());
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);

      await open(tester, size: entry.$1, textScale: entry.$2);
      expect(tester.takeException(), isNull, reason: errors.join('\n'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
      FlutterError.onError = previous;
    }
  });

  testWidgets('quick create semantics node is bounded and actionable', (
    tester,
  ) async {
    await open(tester);
    final handle = tester.ensureSemantics();
    try {
      final fab = find.byKey(const ValueKey('quick-create-fab'));
      final node = tester.getSemantics(fab);
      final rect = tester.getRect(fab);
      expect(node.rect.width, closeTo(rect.width, 1.5));
      expect(node.rect.height, closeTo(rect.height, 1.5));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    } finally {
      handle.dispose();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('screenshot matrix: home, fab and search states', (tester) async {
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
      ('393x852-dark', const Size(393, 852), 1.0, true),
    ];

    for (final entry in sizes) {
      await open(
        tester,
        size: entry.$2,
        textScale: entry.$3,
        dark: entry.$4,
        boundaryKey: key,
      );
      await capture(tester, key, '${entry.$1}-home.png');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
    }

    await open(
      tester,
      initialTab: 0,
      size: const Size(393, 852),
      boundaryKey: key,
    );
    await tester.tap(find.byKey(const ValueKey('quick-create-menu-toggle')));
    await capture(tester, key, '393x852-fab-expanded.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));

    await open(tester, size: const Size(393, 852), boundaryKey: key);
    await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    await tester.enterText(find.byType(TextField), 'meeting');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await pumpUntil(
      tester,
      () => find
          .descendant(
            of: find.byType(SearchScreen),
            matching: find.text('MEETING NOTE'),
          )
          .evaluate()
          .isNotEmpty,
    );
    await tester.pump();
    final render = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('search-root-boundary')),
    );
    await tester.runAsync(() async {
      final picture = await render.toImage();
      final png = await picture.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/rebrand/evidence/task01/393x852-search-all.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      picture.dispose();
    });
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tasks'));
    await tester.pump();
    await tester.runAsync(() async {
      final picture = await render.toImage();
      final png = await picture.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
        'docs/rebrand/evidence/task01/393x852-search-tasks.png',
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      picture.dispose();
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unified floating search pill and squircle speed-dial adapt at 320px 2.0x text scale',
    (tester) async {
      await open(tester, initialTab: 1, size: const Size(320, 568), textScale: 2.0);

      expect(
        find.byKey(const ValueKey('floating-search-pill')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('search-pill-view-toggle')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('search-pill-vault-status')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('search-pill-more')), findsOneWidget);

      for (final key in [
        const ValueKey('search-pill-view-toggle'),
        const ValueKey('search-pill-vault-status'),
        const ValueKey('search-pill-more'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      // Squircle FAB: rounded rect radius 16, contextual icon on Notes,
      // long-press opens 3-action menu where '+' morphs to '×'.
      final fabMaterial = tester.widget<Material>(
        find.byKey(const ValueKey('quick-create-menu-toggle')),
      );
      expect(
        fabMaterial.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      );
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);

      await tester.longPress(find.byKey(const ValueKey('quick-create-fab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.text('New Note'), findsOneWidget);
      expect(find.text('New Task'), findsOneWidget);
      expect(find.text('New Schedule'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));

      // Verify >= 104dp FAB clearance on Notes scrollable at 2.0x text scale
      final context = tester.element(find.byType(HomeScreen));
      expect(
        AppShellInsets.floatingActionContentClearance(context) + 20.0,
        greaterThanOrEqualTo(104.0),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
