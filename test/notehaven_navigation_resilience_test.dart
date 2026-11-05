import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:digital_memory/presentation/views/tasks/tasks_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase db;
  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open();
    db = AppDriftDatabase.inDirectory(f.directory.path);
  });
  tearDown(() async {
    WorkspaceAccess.resetForTest();
    await db.close();
    await f.close();
  });

  Future<void> open(WidgetTester tester, {bool wide = false}) async {
    tester.view.physicalSize = wide
        ? const Size(1000, 1200)
        : const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
    await tester.pumpWidget(f.app(const HomeScreen(), drift: db));

    await pumpUntil(
      tester,
      () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('rapid view switches still allow search and one-tap capture', (
    tester,
  ) async {
    await open(tester);
    final vm = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(homeVmProvider);
    await tester.runAsync(vm.toggleViewMode);
    await tester.pump();
    await tester.runAsync(vm.toggleViewMode);
    await tester.pump();
    // Navigate while both outgoing feed animations are alive.
    await tester.tap(find.text('Search notes'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final create = tester.widget<FloatingActionButton>(
      find.widgetWithText(FloatingActionButton, 'New note'),
    );
    create.onPressed!();
    create.onPressed!();
    await pumpUntil(
      tester,
      () =>
          find.byType(NoteEditorScreen).evaluate().isNotEmpty &&
          find.byType(TextField).evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NoteEditorScreen, skipOffstage: false), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isEmpty,
    );
    expect((await tester.runAsync(() => f.repo.listNotes()))!.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'expanded creation ignores rapid opens and dismisses outside and Back',
    (tester) async {
      await open(tester);
      final expand = tester.widget<FloatingActionButton>(
        find.byWidgetPredicate(
          (w) =>
              w is FloatingActionButton && w.tooltip == 'More creation options',
        ),
      );
      expand.onPressed!();
      expand.onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.widgetWithText(ListTile, 'Text note'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ListTile), findsNothing);
      await tester.tap(find.byTooltip('More creation options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ListTile), findsNothing);
      // A remaining scrim would block this real pointer event.
      await tester.tap(find.text('New note'));
      await pumpUntil(
        tester,
        () =>
            find.byType(NoteEditorScreen).evaluate().isNotEmpty &&
            find.byType(TextField).evaluate().isNotEmpty,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byType(NoteEditorScreen, skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.arrow_back));
      await pumpUntil(
        tester,
        () => find.byType(NoteEditorScreen).evaluate().isEmpty,
      );
      expect((await tester.runAsync(() => f.repo.listNotes()))!.length, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('creation choices open text task and event forms', (
    tester,
  ) async {
    await open(tester);
    for (final choice in ['Text note', 'Task', 'Schedule event']) {
      await tester.tap(find.byTooltip('More creation options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(ListTile, choice));
      final type = choice == 'Text note'
          ? NoteEditorScreen
          : choice == 'Task'
          ? TaskEditorScreen
          : QuickAddScheduleSheet;
      await pumpUntil(tester, () => find.byType(type).evaluate().isNotEmpty);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(type, skipOffstage: false), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpUntil(tester, () => find.byType(type).evaluate().isEmpty);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect((await tester.runAsync(() => f.repo.listNotes()))!.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer maps four tabs and keeps Settings and private access', (
    tester,
  ) async {
    await open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    for (final entry in {
      'All': 0,
      'Notes': 1,
      'Tasks': 2,
      'Schedule': 3,
    }.entries) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.widgetWithText(ListTile, 'History'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Private notes'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, entry.key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
      expect(
        tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
        entry.value,
      );
    }
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(ListTile, 'Settings'));
    await pumpUntil(
      tester,
      () => find.byType(SettingsScreen).evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(
      tester,
      () => find.byType(SettingsScreen).evaluate().isEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('standalone Tasks screen has one empty-state create action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    await tester.pumpWidget(f.app(const TasksScreen(), drift: db));
    await pumpUntil(
      tester,
      () => find.text('No tasks yet').evaluate().isNotEmpty,
    );

    expect(find.widgetWithText(FloatingActionButton, 'New task'), findsOneWidget);
    expect(find.text('Add a task'), findsNothing);
    expect(find.text('Open Agenda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'wide window keeps drawer and tabs functional without NavigationRail or invalid index',
    (tester) async {
      await open(tester, wide: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      expect(find.byType(NavigationRail), findsNothing, reason: 'NavigationRail removed');
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      for (final index in [0, 2, 3, 1]) {
        await tester.tap(find.byType(Tab).at(index));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await pumpUntil(
          tester,
          () => !container.read(tasksVmProvider).isLoading,
        );
        expect(find.byType(Tab).at(index), findsOneWidget);
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpUntil(tester, () => !container.read(homeVmProvider).isLoading);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 500));
    },
  );
}
