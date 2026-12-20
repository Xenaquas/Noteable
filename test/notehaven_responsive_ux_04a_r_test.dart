import 'dart:io';
import 'dart:ui' as ui;
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/shell/adaptive_navigation.dart';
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
      final file = File('docs/rebrand/evidence/task01/$filename');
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

    await tester.pumpWidget(
      f.app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: Theme(data: testTheme, child: home),
          ),
        ),
        drift: db,
      ),
    );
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
    'R01: live resize preserves the active destination and bottom bar',
    (tester) async {
      await open(tester, size: const Size(390, 844));
      expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);

      tester.view.physicalSize = const Size(800, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
            .properties
            .selected,
        isTrue,
      );

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
            .properties
            .selected,
        isTrue,
      );

      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
      final tasksNav = tester.widget<Semantics>(
        find.byKey(const ValueKey('shell-nav-2')),
      );
      expect(tasksNav.properties.selected, isTrue);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets('R02: live resize preserves view mode and the note list', (
    tester,
  ) async {
    await open(tester, size: const Size(1280, 900));
    final vm = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(homeVmProvider);

    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    final initialMode = vm.viewMode;
    await tester.runAsync(vm.toggleViewMode);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode));

    tester.view.physicalSize = const Size(600, 900);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);

    tester.view.physicalSize = const Size(1000, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('R03: four destinations remain in the bottom bar at wide sizes', (
    tester,
  ) async {
    await open(tester, size: const Size(599, 800));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);

    tester.view.physicalSize = const Size(600, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    tester.view.physicalSize = const Size(1199, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    tester.view.physicalSize = const Size(1200, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets(
    'R04: drawer access and destination selection work at compact and ultra-wide',
    (tester) async {
      await open(tester, size: const Size(390, 844));
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('NoteHaven'),
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(350, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsNothing);

      tester.view.physicalSize = const Size(1600, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Drawer), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Schedule'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('shell-nav-3')))
            .properties
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets('R05: responsive evidence for the shared bottom bar layouts', (
    tester,
  ) async {
    final key = GlobalKey();

    await open(tester, size: const Size(390, 844), boundaryKey: key);
    await capture(tester, key, '01-compact-390dp.png');
    await cleanUp(tester);

    await open(tester, size: const Size(800, 1000), boundaryKey: key);
    await capture(tester, key, '02-medium-800dp.png');
    await cleanUp(tester);

    await open(tester, size: const Size(1000, 800), boundaryKey: key);
    await capture(tester, key, '03-expanded-1000dp.png');
    await cleanUp(tester);

    await open(tester, size: const Size(1280, 800), boundaryKey: key);
    await capture(tester, key, '04-wide-1280dp.png');
    await cleanUp(tester);

    await open(tester, size: const Size(390, 844), boundaryKey: key);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '05-compact-drawer.png');
    await cleanUp(tester);

    await open(tester, size: const Size(390, 844), boundaryKey: key);
    await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    tester.view.physicalSize = const Size(800, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await capture(tester, key, '06-live-resize-tasks.png');
    await cleanUp(tester);

    await open(tester, size: const Size(1200, 800), boundaryKey: key);
    await capture(tester, key, '07-wide-bottom-bar-1200dp.png');
    await cleanUp(tester);

    expect(tester.takeException(), isNull);
  });
}
