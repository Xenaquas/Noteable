import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:notehaven/presentation/view_models/tasks_vm.dart';
import 'package:notehaven/presentation/shell/adaptive_navigation.dart';
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase db;
  setUpAll(() async {
    await f.open();
    db = AppDriftDatabase.inDirectory(f.directory.path);
  });
  tearDownAll(() async {
    await db.close();
    await f.close();
  });

  testWidgets('Notes landing and the shared shell track live tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(f.app(const HomeScreen(), drift: db));
    await pumpUntil(
      tester,
      () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
    );
    final notesNav = tester.widget<Semantics>(
      find.byKey(const ValueKey('shell-nav-1')),
    );
    expect(notesNav.properties.selected, isTrue);
    expect(find.text('Your notes, captured and organized.'), findsOneWidget);
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);

    // Notes tab: 1-tap 'New note'; long-press opens the 3-action menu.
    expect(find.byTooltip('New note'), findsOneWidget);
    await tester.longPress(find.byKey(const ValueKey('quick-create-fab')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byTooltip('Create note'), findsOneWidget);
    expect(find.byTooltip('Create task'), findsOneWidget);
    expect(find.byTooltip('Create event'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'History'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Home'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(
      tester,
      () => !ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      ).read(tasksVmProvider).isLoading,
    );
    await tester.pumpAndSettle();
    final tasksNav = tester.widget<Semantics>(
      find.byKey(const ValueKey('shell-nav-2')),
    );
    expect(tasksNav.properties.selected, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('All dashboard uses live sections and the shared quick create', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      f.app(const HomeScreen(initialTabIndex: 0), drift: db),
    );
    await pumpUntil(
      tester,
      () => find.text('Recent Notes').evaluate().isNotEmpty,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    await tester.scrollUntilVisible(
      find.text('No focus tasks'),
      240,
      scrollable: find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ),
    );

    expect(
      find.text('Tasks due today or overdue appear here.'),
      findsOneWidget,
    );
    expect(find.text('Quick Access'), findsOneWidget);
    expect(find.text('New task'), findsNothing);
    expect(find.byTooltip('Quick create'), findsOneWidget);
    expect(find.byTooltip('More creation options'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
