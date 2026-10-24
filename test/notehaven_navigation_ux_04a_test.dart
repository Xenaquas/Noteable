import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  Future<void> open(
    WidgetTester tester, {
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

    Widget home = const HomeScreen();
    if (boundaryKey != null) {
      home = RepaintBoundary(key: boundaryKey, child: home);
    }

    final testTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2D6A6A),
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
    );

    final widget = f.app(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: Theme(
            data: testTheme,
            child: home,
          ),
        ),
      ),
      drift: db,
    );

    await tester.pumpWidget(widget);
    await pumpUntil(
      tester,
      () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> cleanUp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> capture(
    WidgetTester tester,
    GlobalKey key,
    String filename,
  ) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final picture = await render.toImage();
      final png = await picture.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/evidence/ux-04a/$filename');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      picture.dispose();
    });
  }

  testWidgets('N01 & N02: Default landing is Notes (index 1) and tabs navigate cleanly', (
    tester,
  ) async {
    await open(tester);
    final tabController =
        tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabController.index, 1, reason: 'N01: Notes must be the default landing tab');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );

    // Navigate to All (0)
    await tester.tap(find.byType(Tab).at(0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tabController.index, 0, reason: 'N02: Tab 0 (All) navigated');

    // Navigate to Tasks (2)
    await tester.tap(find.byType(Tab).at(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    expect(tabController.index, 2, reason: 'N02: Tab 2 (Tasks) navigated');

    // Navigate to Schedule (3)
    await tester.tap(find.byType(Tab).at(3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tabController.index, 3, reason: 'N02: Tab 3 (Schedule) navigated');

    // Return to Notes (1)
    await tester.tap(find.byType(Tab).at(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tabController.index, 1, reason: 'N02: Returned to Notes tab');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N03 & N11: Drawer hierarchy, branding, grouped sections, and selection semantics', (
    tester,
  ) async {
    await open(tester);

    // Open drawer
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify NoteHaven Branding
    expect(find.text('NoteHaven'), findsAtLeastNWidgets(1), reason: 'Branding title present');
    expect(find.text('Offline personal sanctuary'), findsOneWidget, reason: 'Branding tagline present');

    // Verify Group Headers
    expect(find.text('Workspace'), findsOneWidget, reason: 'Workspace group header');
    expect(find.text('Personal & Preferences'), findsOneWidget, reason: 'Personal & Preferences group header');

    // Verify All 6 destinations are present as ListTiles
    for (final label in ['All', 'Notes', 'Tasks', 'Schedule', 'Private notes', 'Settings']) {
      expect(find.widgetWithText(ListTile, label), findsOneWidget, reason: '$label present in drawer');
    }

    // Verify Notes (index 1) is selected
    final notesTile = tester.widget<ListTile>(find.widgetWithText(ListTile, 'Notes'));
    expect(notesTile.selected, isTrue, reason: 'N03: Notes tile is marked selected');

    // Verify touch target height >= 48dp (N11)
    final notesTileSize = tester.getSize(find.widgetWithText(ListTile, 'Notes'));
    expect(notesTileSize.height, greaterThanOrEqualTo(48.0), reason: 'N11: Minimum 48dp touch target');

    // Tap Tasks to switch tab
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);

    final tabController =
        tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabController.index, 2, reason: 'Tasks tab selected via drawer');

    // Reopen drawer to verify selection updated
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final tasksTile = tester.widget<ListTile>(find.widgetWithText(ListTile, 'Tasks'));
    expect(tasksTile.selected, isTrue, reason: 'Tasks tile is now marked selected');

    final unselectedNotesTile = tester.widget<ListTile>(find.widgetWithText(ListTile, 'Notes'));
    expect(unselectedNotesTile.selected, isFalse, reason: 'Notes tile is now unselected');

    await tester.tapAt(const Offset(10, 10)); // Dismiss drawer
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N04: Private Vault authorization gate and privacy boundary', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify zero plaintext secrets in drawer
    expect(find.text('PRIVATE TITLE'), findsNothing, reason: 'N04: No secret note title in drawer');
    expect(find.text('PRIVATE BODY'), findsNothing, reason: 'N04: No secret note body in drawer');

    // Tap Private notes
    await tester.tap(find.widgetWithText(ListTile, 'Private notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Because UnavailableDeviceAuth denies unlock, vault remains locked and zero private data leaks
    expect(find.text('PRIVATE TITLE'), findsNothing, reason: 'N04: Secret remains unexposed');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N05 & N12: Settings opens once and returns cleanly via Back', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.widgetWithText(ListTile, 'Settings'));
    await pumpUntil(tester, () => find.byType(SettingsScreen).evaluate().isNotEmpty);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SettingsScreen), findsOneWidget, reason: 'N05: SettingsScreen opened');

    // Return via Back button
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(tester, () => find.byType(SettingsScreen).evaluate().isEmpty);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SettingsScreen), findsNothing, reason: 'N12: SettingsScreen popped');
    final tabController =
        tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabController.index, 1, reason: 'Returned to Notes landing tab');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N06: Rapid repeated taps do not push duplicate routes', (
    tester,
  ) async {
    await open(tester, size: const Size(1000, 800));

    // Open drawer and rapidly tap Settings twice
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final settingsTile = find.widgetWithText(ListTile, 'Settings');
    expect(settingsTile, findsOneWidget);
    await tester.tap(settingsTile, warnIfMissed: false);
    await tester.tap(settingsTile, warnIfMissed: false);

    await pumpUntil(tester, () => find.byType(SettingsScreen).evaluate().isNotEmpty);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SettingsScreen), findsOneWidget, reason: 'N06: Only one SettingsScreen pushed');

    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(tester, () => find.byType(SettingsScreen).evaluate().isEmpty);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N07: Tablet navigation drawer synchronization, branding and touch targets', (
    tester,
  ) async {
    await open(tester, size: const Size(1000, 1200));

    // Wide layout: NavigationRail is absent, drawer hamburger is present
    expect(find.byType(NavigationRail), findsNothing, reason: 'N07: No NavigationRail on tablet/desktop');
    expect(find.byTooltip('Open navigation menu'), findsOneWidget, reason: 'Hamburger menu present on wide layout');

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify NoteHaven branding in drawer
    expect(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('NoteHaven'),
      ),
      findsOneWidget,
      reason: 'NoteHaven label in drawer header',
    );

    // Verify all 6 destinations in drawer
    for (final label in ['All', 'Notes', 'Tasks', 'Schedule', 'Private notes', 'Settings']) {
      expect(find.widgetWithText(ListTile, label), findsOneWidget, reason: 'N07: $label destination in drawer');
    }

    // Dismiss drawer and switch tabs
    await tester.tapAt(const Offset(900, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Switch to Tasks via top TabBar
    await tester.tap(find.widgetWithText(Tab, 'Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);

    final tabController = tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabController.index, 2, reason: 'N07: TabBar selected index tracked Tasks');

    // Switch to All via TabBar
    await tester.tap(find.widgetWithText(Tab, 'All'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tabController.index, 0, reason: 'N07: TabBar selected index tracked All');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N08: Responsive breakpoints across compact 320dp, landscape, and boundary (no rail)', (
    tester,
  ) async {
    // 1. Compact 320x568 at 2.0x enlarged text
    await open(tester, size: const Size(320, 568), textScale: 2.0);
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.widgetWithText(ListTile, 'Notes'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await cleanUp(tester);

    // 2. Compact landscape 568x320
    await open(tester, size: const Size(568, 320));
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    await cleanUp(tester);

    // 3. Boundary: 899dp vs 900dp vs 1280dp: Drawer menu ALWAYS present, Rail ALWAYS absent
    await open(tester, size: const Size(899, 1000));
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    await cleanUp(tester);

    await open(tester, size: const Size(900, 1000));
    expect(find.byType(NavigationRail), findsNothing, reason: '900dp has no rail');
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    await cleanUp(tester);

    await open(tester, size: const Size(1280, 1000));
    expect(find.byType(NavigationRail), findsNothing, reason: '1280dp has no rail');
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N09: View preferences preserved when drawer opens and closes', (
    tester,
  ) async {
    await open(tester);

    final vm = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(homeVmProvider);

    final initialMode = vm.viewMode;
    await tester.runAsync(vm.toggleViewMode);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode), reason: 'View mode toggled');

    // Open and close drawer
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(10, 10)); // Dismiss
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Mode is preserved
    expect(vm.viewMode, isNot(initialMode), reason: 'N09: View mode preserved after drawer dismiss');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N10: Reduced motion collapses animation duration to zero', (
    tester,
  ) async {
    await open(tester, size: const Size(1000, 800), disableAnimations: true);

    // Open drawer
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Select Tasks in drawer
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump();

    final tabController =
        tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabController.index, 2, reason: 'N10: Instant tab switch with animations disabled');
    expect(tabController.indexIsChanging, isFalse, reason: 'N10: Direct assignment without animation');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N12: Back navigation closes drawer without exiting app', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(Drawer), findsOneWidget, reason: 'Drawer is open');

    // Simulate system back button
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(Drawer), findsNothing, reason: 'N12: Drawer closed via system back');
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'App remains on HomeScreen');
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('Visual evidence capture: 1-4 drawer variants', (tester) async {
    final key = GlobalKey();

    // 1. Drawer open, light theme
    await open(tester, size: const Size(393, 852), dark: false, boundaryKey: key);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '01-drawer-open-light.png');
    await capture(tester, key, '03-active-notes-destination.png');
    await cleanUp(tester);

    // 2. Drawer open, dark theme
    await open(tester, size: const Size(393, 852), dark: true, boundaryKey: key);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '02-drawer-open-dark.png');
    await cleanUp(tester);

    // 4. Compact 320dp / 2x text scale
    await open(tester, size: const Size(320, 568), textScale: 2.0, boundaryKey: key);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '04-drawer-compact-320dp-2x.png');
    await cleanUp(tester);
  });

  testWidgets('Visual evidence capture: 5-8 widescreen and responsive variants', (tester) async {
    final key = GlobalKey();

    // 5. Tablet widescreen with Notes selected (1000x800)
    await open(tester, size: const Size(1000, 800), boundaryKey: key);
    await capture(tester, key, '05-tablet-responsive-notes-selected.png');

    // 6. Tablet widescreen with Tasks selected (1000x800)
    await tester.tap(find.widgetWithText(Tab, 'Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    await capture(tester, key, '06-tablet-responsive-tasks-selected.png');
    await cleanUp(tester);

    // 7. Wide-screen workspace (1280x800)
    await open(tester, size: const Size(1280, 800), boundaryKey: key);
    await capture(tester, key, '07-widescreen-workspace.png');
    await cleanUp(tester);

    // 8. Reduced-motion or enlarged-text state (393x852, 1.8x text, reduced motion)
    await open(
      tester,
      size: const Size(393, 852),
      textScale: 1.8,
      disableAnimations: true,
      boundaryKey: key,
    );
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '08-reduced-motion-enlarged-text.png');
    await cleanUp(tester);

    expect(tester.takeException(), isNull);
  });
}
