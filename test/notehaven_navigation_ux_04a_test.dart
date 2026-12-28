import 'package:notehaven/core/services/workspace_access.dart';
import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:notehaven/presentation/shell/adaptive_navigation.dart';
import 'package:notehaven/presentation/view_models/home_vm.dart';
import 'package:notehaven/presentation/view_models/tasks_vm.dart';
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:notehaven/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    bool waitForNote = true,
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

    await tester.pumpWidget(
      f.app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: Theme(data: theme, child: const HomeScreen()),
          ),
        ),
        drift: db,
      ),
    );
    if (waitForNote) {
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
            container.read(homeVmProvider).notes.isNotEmpty,
      );
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> cleanUp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> tapNav(WidgetTester tester, int index) async {
    await tester.tap(find.byKey(ValueKey('shell-nav-$index')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  bool isSelected(WidgetTester tester, int index) {
    return tester
            .widget<Semantics>(find.byKey(ValueKey('shell-nav-$index')))
            .properties
            .selected ??
        false;
  }

  testWidgets('N01 & N02: default landing is Notes and destinations navigate', (
    tester,
  ) async {
    await open(tester);
    expect(isSelected(tester, 1), isTrue, reason: 'Notes is the default');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );

    await tapNav(tester, 0);
    expect(isSelected(tester, 0), isTrue);
    expect(find.text('Recent Notes'), findsOneWidget);

    await tapNav(tester, 2);
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    expect(isSelected(tester, 2), isTrue);

    await tapNav(tester, 3);
    expect(isSelected(tester, 3), isTrue);

    await tapNav(tester, 1);
    expect(isSelected(tester, 1), isTrue);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N03 & N11: drawer hierarchy, branding and selection semantics', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('NoteHaven'), findsAtLeastNWidgets(1));
    expect(find.text('A quiet place for your thoughts.'), findsOneWidget);
    expect(find.text('WORKSPACE'), findsOneWidget);
    expect(find.text('LIBRARY & PRIVACY'), findsOneWidget);
    for (final label in [
      'Home',
      'Notes',
      'Tasks',
      'Schedule',
      'Private Notes',
      'Settings',
    ]) {
      expect(find.widgetWithText(ListTile, label), findsOneWidget);
    }
    final notesTile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Notes'),
    );
    expect(notesTile.selected, isTrue);
    expect(
      tester.getSize(find.widgetWithText(ListTile, 'Notes')).height,
      greaterThanOrEqualTo(48.0),
    );

    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    expect(isSelected(tester, 2), isTrue);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Tasks')).selected,
      isTrue,
    );
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Notes')).selected,
      isFalse,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('drawer Escape dismisses without changing the selected tab', (
    tester,
  ) async {
    await open(tester);
    await tapNav(tester, 3);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(isSelected(tester, 3), isTrue);
    expect(find.text('LIBRARY & PRIVACY'), findsNothing);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton &&
                  widget.tooltip == 'Open navigation menu',
            ),
          )
          .focusNode!
          .hasFocus,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets(
    'drawer Backup opens the real Settings section without starting restore',
    (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('Backup & Recovery'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Backup & Recovery'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('BACKUP & DATA'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('BACKUP & DATA')).dy,
        inInclusiveRange(0, 852),
      );
      expect(find.text('Restore from File'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  for (final width in <double>[
    320,
    360,
    393,
    430,
    600,
    768,
    1024,
    1280,
    1440,
    1920,
  ]) {
    testWidgets('drawer adapts at $width logical pixels', (tester) async {
      await open(
        tester,
        size: Size(width, width == 320 ? 480 : 852),
        textScale: width == 320 ? 2 : 1,
        disableAnimations: true,
        waitForNote: false,
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('WORKSPACE'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Notes'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('About NoteHaven'),
        250,
        scrollable: find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(find.text('About NoteHaven'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    });
  }

  testWidgets('N04: private vault authorization gate keeps secrets hidden', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('PRIVATE TITLE'), findsNothing);
    expect(find.text('PRIVATE BODY'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Private Notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('PRIVATE TITLE'), findsNothing);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N05 & N12: Settings opens once and returns cleanly', (
    tester,
  ) async {
    await open(tester);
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
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(
      tester,
      () => find.byType(SettingsScreen).evaluate().isEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SettingsScreen), findsNothing);
    expect(isSelected(tester, 1), isTrue);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N06: rapid repeated settings taps do not push duplicates', (
    tester,
  ) async {
    await open(tester, size: const Size(1000, 800));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final settingsTile = find.widgetWithText(ListTile, 'Settings');
    await tester.tap(settingsTile, warnIfMissed: false);
    await tester.tap(settingsTile, warnIfMissed: false);
    await pumpUntil(
      tester,
      () => find.byType(SettingsScreen).evaluate().isNotEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(
      tester,
      () => find.byType(SettingsScreen).evaluate().isEmpty,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N07: wide layout keeps bottom navigation and drawer access', (
    tester,
  ) async {
    await open(tester, size: const Size(1000, 1200));
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('NoteHaven'),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(900, 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await pumpUntil(tester, () => !container.read(tasksVmProvider).isLoading);
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
          .properties
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('shell-nav-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('shell-nav-0')))
          .properties
          .selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N08: bottom navigation persists through responsive widths', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 568), textScale: 2.0);
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await cleanUp(tester);

    await open(tester, size: const Size(568, 320));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await cleanUp(tester);

    await open(tester, size: const Size(899, 1000));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await cleanUp(tester);

    await open(tester, size: const Size(900, 1000));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await cleanUp(tester);

    await open(tester, size: const Size(1280, 1000));
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N09: view preferences survive drawer open and close', (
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
    expect(vm.viewMode, isNot(initialMode));

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(vm.viewMode, isNot(initialMode));
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N10: reduced motion switches destinations without animation', (
    tester,
  ) async {
    await open(tester, size: const Size(480, 800), disableAnimations: true);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump();
    expect(isSelected(tester, 2), isTrue);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets('N12: Back closes the drawer without exiting the app', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Drawer), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });
}
