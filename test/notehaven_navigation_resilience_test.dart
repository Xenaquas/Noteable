import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/shell/adaptive_navigation.dart';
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

    await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
    await pumpUntil(
      tester,
      () => find.byType(SearchScreen).evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Quick create'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byTooltip('Create note'));
    await tester.tap(find.byTooltip('Create note'), warnIfMissed: false);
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
    'expanded creation dismisses outside and Back without blocking capture',
    (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byTooltip('Create note'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byTooltip('Create note'), findsNothing);

      await tester.tap(find.byTooltip('Quick create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byTooltip('Create note'), findsNothing);

      // A remaining scrim must not block this real pointer event.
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
      expect(
        find.byType(NoteEditorScreen, skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.arrow_back));
      await pumpUntil(
        tester,
        () => find.byType(NoteEditorScreen).evaluate().isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('creation choices open text task and event forms', (
    tester,
  ) async {
    await open(tester);
    final choices = <String, Type>{
      'Create note': NoteEditorScreen,
      'Create task': TaskEditorScreen,
      'Create event': QuickAddScheduleSheet,
    };
    for (final entry in choices.entries) {
      await tester.tap(find.byTooltip('Quick create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(find.byTooltip(entry.key));
      await pumpUntil(
        tester,
        () => find.byType(entry.value).evaluate().isNotEmpty,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(entry.value, skipOffstage: false), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpUntil(
        tester,
        () => find.byType(entry.value).evaluate().isEmpty,
      );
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
      'Home': 0,
      'Notes': 1,
      'Tasks': 2,
      'Schedule': 3,
    }.entries) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.widgetWithText(ListTile, 'History'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Private Notes'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, entry.key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
      final nav = tester.widget<Semantics>(
        find.byKey(ValueKey('shell-nav-${entry.value}')),
      );
      expect(nav.properties.selected, isTrue);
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

    expect(
      find.widgetWithText(FloatingActionButton, 'New task'),
      findsOneWidget,
    );
    expect(find.text('Add a task'), findsNothing);
    expect(find.text('Open Agenda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide window uses the bottom bar and keeps drawer access', (
    tester,
  ) async {
    await open(tester, wide: true);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
          .properties
          .selected,
      isTrue,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpUntil(tester, () => !container.read(homeVmProvider).isLoading);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
