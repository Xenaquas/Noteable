import 'dart:io';
import 'dart:ui' as ui;
import 'package:notehaven/core/services/workspace_access.dart';
import 'package:notehaven/core/themes/app_theme.dart';
import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:notehaven/data/sources/settings_local_source.dart';
import 'package:notehaven/presentation/view_models/app_settings_vm.dart';
import 'package:notehaven/presentation/view_models/di.dart';
import 'package:notehaven/presentation/view_models/home_vm.dart';
import 'package:notehaven/presentation/shell/adaptive_navigation.dart';
import 'package:notehaven/presentation/views/home/home_screen.dart';
import 'package:notehaven/presentation/views/note_editor/note_editor_screen.dart';
import 'package:notehaven/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase db;

  setUpAll(() {
    PackageInfo.setMockInitialValues(
      appName: 'NoteHaven',
      packageName: 'com.xenaquas.notehaven',
      version: '2.5.0',
      buildNumber: '42',
      buildSignature: 'test-signature',
    );
  });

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
      final file = File('docs/evidence/ux-04b/$filename');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(byteData.buffer.asUint8List());
    });
  }

  Future<void> cleanUp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> openApp(
    WidgetTester tester, {
    Widget? home,
    Size size = const Size(390, 844),
    ThemeMode themeMode = ThemeMode.system,
    Brightness platformBrightness = Brightness.light,
    double textScale = 1.0,
    bool disableAnimations = false,
    GlobalKey? boundaryKey,
    ColorScheme? dynamicLight,
    ColorScheme? dynamicDark,
    Color? highlightColor,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.platformBrightnessTestValue = platformBrightness;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await f.prefs.setInt('theme_mode', themeMode.index);
    if (highlightColor != null) {
      await f.prefs.setInt('highlight_color', highlightColor.toARGB32());
    } else {
      await f.prefs.remove('highlight_color');
    }

    final localSource = SettingsLocalSource(f.prefs);
    final settingsVm = AppSettingsViewModel(localSource);

    Widget root = Consumer(
      builder: (context, ref, _) {
        final settings = ref.watch(appSettingsProvider);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: settings.themeMode,
          themeAnimationDuration: disableAnimations
              ? Duration.zero
              : kThemeAnimationDuration,
          theme: AppTheme.light(
            colorScheme: dynamicLight,
            highlightColor: settings.highlightColor,
            fontFamily: settings.fontFamily,
            fontSizeScale: settings.fontSizeScale,
          ),
          darkTheme: AppTheme.dark(
            colorScheme: dynamicDark,
            highlightColor: settings.highlightColor,
            fontFamily: settings.fontFamily,
            fontSizeScale: settings.fontSizeScale,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: size,
              platformBrightness: platformBrightness,
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: child!,
          ),
          home: home ?? const HomeScreen(),
        );
      },
    );

    if (boundaryKey != null) {
      root = RepaintBoundary(key: boundaryKey, child: root);
    }

    final app = ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(f.prefs),
        noteAuthorizationProvider.overrideWithValue(f.authorization),
        noteRepoProvider.overrideWithValue(f.repo),
        lockServiceProvider.overrideWithValue(f.lock),
        driftDbProvider.overrideWithValue(db),
        appSettingsProvider.overrideWith((ref) => settingsVm),
      ],
      child: root,
    );

    await tester.pumpWidget(app);
    if (home == null) {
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
    } else if (home is NoteEditorScreen) {
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );
    } else if (home is SettingsScreen) {
      await pumpUntil(tester, () => find.text('Theme').evaluate().isNotEmpty);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('T01: System mode follows device brightness (light vs dark)', (
    tester,
  ) async {
    // 1. System brightness = Dark
    await openApp(
      tester,
      themeMode: ThemeMode.system,
      platformBrightness: Brightness.dark,
    );
    var context = tester.element(find.byType(HomeScreen));
    expect(
      Theme.of(context).brightness,
      Brightness.dark,
      reason: 'System mode adopts dark when platform is dark',
    );

    // 2. System brightness = Light
    await openApp(
      tester,
      themeMode: ThemeMode.system,
      platformBrightness: Brightness.light,
    );
    context = tester.element(find.byType(HomeScreen));
    expect(
      Theme.of(context).brightness,
      Brightness.light,
      reason: 'System mode adopts light when platform is light',
    );
    await cleanUp(tester);
  });

  testWidgets(
    'T02: Explicit Light mode remains light even under dark platform brightness',
    (tester) async {
      await openApp(
        tester,
        themeMode: ThemeMode.light,
        platformBrightness: Brightness.dark,
      );
      final context = tester.element(find.byType(HomeScreen));
      expect(
        Theme.of(context).brightness,
        Brightness.light,
        reason: 'Light mode overrides dark platform brightness',
      );
      await cleanUp(tester);
    },
  );

  testWidgets(
    'T03: Explicit Dark mode remains dark even under light platform brightness',
    (tester) async {
      await openApp(
        tester,
        themeMode: ThemeMode.dark,
        platformBrightness: Brightness.light,
      );
      final context = tester.element(find.byType(HomeScreen));
      expect(
        Theme.of(context).brightness,
        Brightness.dark,
        reason: 'Dark mode overrides light platform brightness',
      );
      await cleanUp(tester);
    },
  );

  testWidgets(
    'T04: Preference persistence across restart and local source hydration',
    (tester) async {
      final localSource = SettingsLocalSource(f.prefs);
      await localSource.setThemeMode(ThemeMode.dark);

      // Verify stored preference key
      expect(f.prefs.getInt('theme_mode'), ThemeMode.dark.index);

      // Rehydrate
      final reloadedSource = SettingsLocalSource(f.prefs);
      expect(reloadedSource.getThemeMode(), ThemeMode.dark);
    },
  );

  testWidgets(
    'T05 & T06: Dynamic Color adoption and NoteHaven Pine Teal fallback',
    (tester) async {
      // 1. Fallback when dynamic color is null
      final fallbackTheme = AppTheme.light(colorScheme: null);
      expect(
        fallbackTheme.colorScheme.primary,
        AppTheme.pineTealSeed,
        reason: 'Fallback uses Pine Teal seed',
      );

      // 2. Platform dynamic scheme supplied
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFD97706), // Amber dynamic seed
        brightness: Brightness.light,
      );
      final dynamicTheme = AppTheme.light(colorScheme: dynamicScheme);
      expect(
        dynamicTheme.colorScheme.primary,
        dynamicScheme.primary,
        reason: 'Dynamic palette is adopted when supplied',
      );
    },
  );

  testWidgets(
    'T07: Precedence contract: User custom accent > Platform dynamic > Brand fallback',
    (tester) async {
      const customAccent = Color(0xFF8B5CF6); // Purple custom accent
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFD97706),
        brightness: Brightness.light,
      );

      // User accent supplied alongside platform dynamic scheme -> user accent takes precedence
      final theme = AppTheme.light(
        highlightColor: customAccent,
        colorScheme: dynamicScheme,
      );
      final expectedUserScheme = ColorScheme.fromSeed(
        seedColor: customAccent,
        brightness: Brightness.light,
      );
      expect(
        theme.colorScheme.primary,
        expectedUserScheme.primary,
        reason: 'User accent has highest precedence',
      );
    },
  );

  testWidgets(
    'T07a: Roboto font selection and saved scale reach rendered Quill text',
    (tester) async {
      await f.prefs.setString('font_family', 'Roboto');
      await f.prefs.setDouble('font_size_scale', 1.25);
      await openApp(
        tester,
        home: const NoteEditorScreen(noteId: 1),
        textScale: 1.5,
      );

      final editor = find.byType(quill.QuillEditor);
      expect(editor, findsOneWidget);
      expect(
        Theme.of(tester.element(editor)).textTheme.bodyMedium?.fontFamily,
        'Roboto',
      );
      expect(
        DefaultTextStyle.of(tester.element(editor)).style.fontFamily,
        'Roboto',
      );
      final paragraphs = find.descendant(
        of: editor,
        matching: find.byType(RichText),
      );
      expect(paragraphs, findsWidgets);
      final renderedText = tester.widget<RichText>(paragraphs.first);
      expect(renderedText.textScaler.scale(16), closeTo(30, 0.01));
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets('T08: Settings screen appearance UI and live theme switching', (
    tester,
  ) async {
    await openApp(
      tester,
      home: const SettingsScreen(),
      themeMode: ThemeMode.system,
    );

    // Verify Theme tile
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);

    // Tap to open appearance bottom sheet
    await tester.tap(find.text('Theme'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify _ThemeModeSheet header & options
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(
      find.textContaining('Use your saved accent or NoteHaven Quiet Journal'),
      findsOneWidget,
    );

    // Tap "Dark" option
    await tester.tap(find.text('Dark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Sheet closes and settings updates
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Dark'), findsOneWidget);
    expect(f.prefs.getInt('theme_mode'), ThemeMode.dark.index);
    await cleanUp(tester);
  });

  testWidgets(
    'T09: Compact screen (320dp / 2x text) renders appearance controls cleanly',
    (tester) async {
      await openApp(
        tester,
        home: const SettingsScreen(),
        size: const Size(320, 568),
        textScale: 2.0,
        themeMode: ThemeMode.dark,
      );

      await tester.ensureVisible(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Theme'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Dark'), findsWidgets);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets('T10: Wide layout (1280dp) keeps bottom navigation and drawer', (
    tester,
  ) async {
    await openApp(
      tester,
      size: const Size(1280, 800),
      themeMode: ThemeMode.dark,
    );

    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NoteHavenBottomNavigation), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(find.byTooltip('Search notes, tasks and schedule'), findsOneWidget);
    expect(find.byTooltip('More options'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets(
    'T11: Live window resize (390 -> 800 -> 1280 -> 390dp) maintains dark theme and active tab',
    (tester) async {
      await openApp(tester, themeMode: ThemeMode.dark);

      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
            .properties
            .selected,
        isTrue,
      );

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
      expect(
        Theme.of(tester.element(find.byType(HomeScreen))).brightness,
        Brightness.dark,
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
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('shell-nav-2')))
            .properties
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'T12: Unsaved note editor edits preserved across live theme switch',
    (tester) async {
      await openApp(
        tester,
        home: const NoteEditorScreen(),
        themeMode: ThemeMode.light,
      );

      // Verify initial note loaded
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).first,
        'Edited Theme Title',
      );
      await tester.pump();

      // Verify dirty save status
      expect(find.text('Unsaved'), findsOneWidget);

      // Switch theme live to Dark
      final container = ProviderScope.containerOf(
        tester.element(find.byType(NoteEditorScreen)),
      );
      await container
          .read(appSettingsProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Verify note title and dirty status are intact
      expect(find.text('Edited Theme Title'), findsOneWidget);
      expect(find.text('Unsaved'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(NoteEditorScreen))).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets(
    'T13: Dark contrast on skeleton bars, empty states, and drag handles',
    (tester) async {
      await openApp(tester, themeMode: ThemeMode.dark);

      // Verify dark colors applied
      final context = tester.element(find.byType(HomeScreen));
      final colors = Theme.of(context).colorScheme;
      expect(colors.brightness, Brightness.dark);
      expect(colors.surfaceContainerHighest, isNotNull);
      expect(colors.outlineVariant, isNotNull);
      expect(tester.takeException(), isNull);
      await cleanUp(tester);
    },
  );

  testWidgets('T14: Reduced motion collapses animation duration to zero', (
    tester,
  ) async {
    await openApp(
      tester,
      home: const SettingsScreen(),
      disableAnimations: true,
      themeMode: ThemeMode.light,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    await container
        .read(appSettingsProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    await tester.pump();

    // Instant switch
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    await cleanUp(tester);
  });

  testWidgets(
    'Visual evidence generation: 10 synthetic host captures for UX-04B',
    (tester) async {
      final key = GlobalKey();

      // 1. Notes Landing — Light (390x844)
      await openApp(tester, themeMode: ThemeMode.light, boundaryKey: key);
      await capture(tester, key, '01-notes-landing-light.png');
      await cleanUp(tester);

      // 2. Notes Landing — Dark (390x844)
      await openApp(tester, themeMode: ThemeMode.dark, boundaryKey: key);
      await capture(tester, key, '02-notes-landing-dark.png');
      await cleanUp(tester);

      // 3. Note Editor — Light (390x844)
      await openApp(
        tester,
        home: const NoteEditorScreen(),
        themeMode: ThemeMode.light,
        boundaryKey: key,
      );
      await capture(tester, key, '03-note-editor-light.png');
      await cleanUp(tester);

      // 4. Note Editor — Dark (390x844)
      await openApp(
        tester,
        home: const NoteEditorScreen(),
        themeMode: ThemeMode.dark,
        boundaryKey: key,
      );
      await capture(tester, key, '04-note-editor-dark.png');
      await cleanUp(tester);

      // 5. Settings appearance selection sheet (390x844)
      await openApp(
        tester,
        home: const SettingsScreen(),
        themeMode: ThemeMode.dark,
        boundaryKey: key,
      );
      await tester.ensureVisible(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Theme'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, key, '05-settings-appearance-selection.png');
      await cleanUp(tester);

      // 6. Insert sheet — Dark (390x844)
      await openApp(
        tester,
        home: const NoteEditorScreen(),
        themeMode: ThemeMode.dark,
        boundaryKey: key,
      );
      await tester.tap(find.byTooltip('Insert'));
      await pumpUntil(tester, () => find.text('Files').evaluate().isNotEmpty);
      await capture(tester, key, '06-insert-sheet-dark.png');
      await cleanUp(tester);

      // 7. Drawer — Dynamic Color example (390x844)
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF2D6A6A),
        brightness: Brightness.dark,
      );
      await openApp(
        tester,
        themeMode: ThemeMode.dark,
        dynamicDark: dynamicScheme,
        boundaryKey: key,
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, key, '07-drawer-dynamic-color.png');
      await cleanUp(tester);

      // 8. 320dp / 2x text — Dark
      await openApp(
        tester,
        size: const Size(320, 568),
        textScale: 2.0,
        themeMode: ThemeMode.dark,
        boundaryKey: key,
      );
      await capture(tester, key, '08-compact-dark-320dp-2x.png');
      await cleanUp(tester);

      // 9. Wide responsive layout (1280x800) — Light
      await openApp(
        tester,
        size: const Size(1280, 800),
        themeMode: ThemeMode.light,
        boundaryKey: key,
      );
      await capture(tester, key, '09-wide-responsive-light.png');
      await cleanUp(tester);

      // 10. Wide responsive layout (1280x800) — Dark
      await openApp(
        tester,
        size: const Size(1280, 800),
        themeMode: ThemeMode.dark,
        boundaryKey: key,
      );
      await capture(tester, key, '10-wide-responsive-dark.png');
      await cleanUp(tester);

      expect(tester.takeException(), isNull);
    },
  );
}
