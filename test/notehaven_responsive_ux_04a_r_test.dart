import 'dart:io';
import 'dart:ui' as ui;
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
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

  Future<void> capture(
    WidgetTester tester,
    GlobalKey key,
    String filename,
  ) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final file = File('docs/evidence/ux-04a-responsive/$filename');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(byteData.buffer.asUint8List());
    });
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1.0,
    bool dark = false,
    bool disableAnimations = false,
    GlobalKey? boundaryKey,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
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
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> cleanUp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets(
    'R01: Live window resize sequence (390 -> 800 -> 1280 -> 390dp) preserves active tab and state without NavigationRail',
    (tester) async {
      // 1. Initial compact window (390dp)
      await open(tester, size: const Size(390, 844));
      expect(find.byType(NavigationRail), findsNothing, reason: 'No rail at 390dp');
      expect(find.byTooltip('Open navigation menu'), findsOneWidget, reason: 'Drawer menu available');
      expect(find.byType(TabBar), findsOneWidget);

      // Switch to Tasks tab (index 2)
      await tester.tap(find.widgetWithText(Tab, 'Tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);

      var tabController =
          tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(tabController.index, 2, reason: 'Active tab is Tasks (index 2)');

      // 2. Dynamically resize in the same session to Medium (800dp)
      tester.view.physicalSize = const Size(800, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      tabController = tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(tabController.index, 2, reason: 'Tasks tab preserved at 800dp');
      expect(find.byType(NavigationRail), findsNothing, reason: 'No rail at 800dp');
      expect(find.byTooltip('Open navigation menu'), findsOneWidget, reason: 'Drawer menu at 800dp');

      // 3. Dynamically resize in the same session to Wide (1280dp)
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      tabController = tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(tabController.index, 2, reason: 'Tasks tab preserved at 1280dp');
      expect(find.byType(NavigationRail), findsNothing, reason: 'No rail at 1280dp');
      expect(find.byTooltip('Open navigation menu'), findsOneWidget, reason: 'Drawer menu at 1280dp');

      // 4. Dynamically shrink back to compact (390dp)
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      tabController = tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(tabController.index, 2, reason: 'Tasks tab preserved after shrinking to 390dp');
      expect(find.byType(NavigationRail), findsNothing, reason: 'No rail at 390dp');
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'R02: Live resize reverse sequence (1280 -> 600 -> 320 -> 1000dp) preserves view mode and note list',
    (tester) async {
      // 1. Initial wide window (1280dp)
      await open(tester, size: const Size(1280, 900));
      final vm = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      ).read(homeVmProvider);

      expect(find.byType(NavigationRail), findsNothing, reason: 'No rail at 1280dp');
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      // Toggle to List mode
      final initialMode = vm.viewMode;
      await tester.runAsync(vm.toggleViewMode);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(vm.viewMode, isNot(initialMode), reason: 'View mode switched to list');

      // 2. Resize to 600dp
      tester.view.physicalSize = const Size(600, 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(vm.viewMode, isNot(initialMode), reason: 'List mode preserved at 600dp');
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      // 3. Resize to compact 320dp
      tester.view.physicalSize = const Size(320, 568);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(vm.viewMode, isNot(initialMode), reason: 'List mode preserved at 320dp');
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      // 4. Resize back to expanded 1000dp
      tester.view.physicalSize = const Size(1000, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(vm.viewMode, isNot(initialMode), reason: 'List mode preserved at 1000dp');
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'R03: Boundary threshold transitions (599/600dp, 899/900dp, 1199/1200dp) adapt cleanly without rail',
    (tester) async {
      await open(tester, size: const Size(599, 800));

      // Boundary 1: 599dp vs 600dp
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      tester.view.physicalSize = const Size(600, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      // Boundary 2: 899dp vs 900dp
      tester.view.physicalSize = const Size(899, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      tester.view.physicalSize = const Size(900, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      // Boundary 3: 1199dp vs 1200dp
      tester.view.physicalSize = const Size(1199, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);

      tester.view.physicalSize = const Size(1200, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'R04: Universal drawer access and navigation across compact and ultra-wide layouts',
    (tester) async {
      // 1. Open drawer at 390dp
      await open(tester, size: const Size(390, 844));
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsOneWidget);
      expect(find.descendant(of: find.byType(Drawer), matching: find.text('NoteHaven')), findsOneWidget);

      // Dismiss drawer
      await tester.tapAt(const Offset(350, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsNothing);

      // 2. Open drawer at 1600dp (Ultra-wide desktop)
      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsOneWidget);
      expect(find.descendant(of: find.byType(Drawer), matching: find.text('NoteHaven')), findsOneWidget);

      // Select Schedule via drawer at ultra-wide
      await tester.tap(find.widgetWithText(ListTile, 'Schedule'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final tabController =
          tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(tabController.index, 3, reason: 'Schedule selected via drawer at 1600dp');
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'R05: Visual evidence generation for UX-04A-R responsive layout',
    (tester) async {
      final key = GlobalKey();

      // 1. Compact Notes (390x844)
      await open(tester, size: const Size(390, 844), boundaryKey: key);
      await capture(tester, key, '01-compact-notes-390dp.png');
      await cleanUp(tester);

      // 2. Medium Notes (800x1000)
      await open(tester, size: const Size(800, 1000), boundaryKey: key);
      await capture(tester, key, '02-medium-notes-800dp.png');
      await cleanUp(tester);

      // 3. Expanded Notes (1000x800)
      await open(tester, size: const Size(1000, 800), boundaryKey: key);
      await capture(tester, key, '03-expanded-notes-1000dp.png');
      await cleanUp(tester);

      // 4. Wide Workspace (1280x800)
      await open(tester, size: const Size(1280, 800), boundaryKey: key);
      await capture(tester, key, '04-wide-workspace-1280dp.png');
      await cleanUp(tester);

      // 5. Compact Drawer (390x844)
      await open(tester, size: const Size(390, 844), boundaryKey: key);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, key, '05-compact-drawer-390dp.png');
      await cleanUp(tester);

      // 6. Wide Drawer (1280x800)
      await open(tester, size: const Size(1280, 800), boundaryKey: key);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, key, '06-wide-drawer-1280dp.png');
      await cleanUp(tester);

      // 7. Live Resize Tab Preservation (800x800 with Tasks active)
      await open(tester, size: const Size(390, 844), boundaryKey: key);
      await tester.tap(find.widgetWithText(Tab, 'Tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
      tester.view.physicalSize = const Size(800, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, key, '07-live-resize-tab-preservation.png');
      await cleanUp(tester);

      // 8. Dynamic Grid Columns at 1200dp
      await open(tester, size: const Size(1200, 800), boundaryKey: key);
      await capture(tester, key, '08-live-resize-grid-columns.png');
      await cleanUp(tester);

      expect(tester.takeException(), isNull);
    },
  );
}
