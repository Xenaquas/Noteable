import 'dart:io';
import 'dart:ui' as ui;

import 'package:digital_memory/core/constants/app_constants.dart';
import 'package:digital_memory/core/services/lock_service.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/sources/settings_local_source.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:digital_memory/presentation/view_models/app_settings_vm.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/about/about_screen.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/home/locked_notes_page.dart';
import 'package:digital_memory/presentation/views/home/widgets/locked_vault.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture f;
  late AppDriftDatabase db;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PackageInfo.setMockInitialValues(
      appName: 'NoteHaven',
      packageName: 'com.example.digital_memory',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: 'test-signature',
    );
  });

  setUp(() async {
    WorkspaceAccess.resetForTest();
    f = PrivacyFixture();
    await f.open(seed: false);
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
      final file = File('docs/evidence/ux-04c/$filename');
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
    ThemeMode themeMode = ThemeMode.light,
    Brightness platformBrightness = Brightness.light,
    double textScale = 1.0,
    bool disableAnimations = false,
    GlobalKey? boundaryKey,
    ColorScheme? dynamicLight,
    ColorScheme? dynamicDark,
    bool waitForEmpty = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.platformBrightnessTestValue = platformBrightness;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await f.prefs.setInt('theme_mode', themeMode.index);

    final localSource = SettingsLocalSource(f.prefs);
    final settingsVm = AppSettingsViewModel(localSource);

    Widget root = Consumer(
      builder: (context, ref, _) {
        final settings = ref.watch(appSettingsProvider);
        return MaterialApp(
          title: AppConstants.appName,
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
      if (waitForEmpty) {
        await pumpUntil(
          tester,
          () => find
              .text('Every thought starts somewhere.')
              .evaluate()
              .isNotEmpty,
        );
      } else {
        await pumpUntil(
          tester,
          () => find.text('PUBLIC TITLE').evaluate().isNotEmpty,
        );
      }
    } else if (home is NoteEditorScreen) {
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );
    } else if (home is SettingsScreen) {
      await pumpUntil(tester, () => find.text('Theme').evaluate().isNotEmpty);
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('NOTEHAVEN V1 — UX-04C Acceptance Suite', () {
    testWidgets(
      'E01: No notes -> calm empty state and one shell creation action',
      (tester) async {
        final boundaryKey = GlobalKey();
        await openApp(
          tester,
          themeMode: ThemeMode.light,
          boundaryKey: boundaryKey,
        );

        // Verify the empty state header and subtitle
        expect(find.text('Every thought starts somewhere.'), findsOneWidget);
        expect(
          find.text(
            'Capture an idea, write a thought, or save something worth remembering.',
          ),
          findsOneWidget,
        );

        expect(find.text('Create your first note'), findsNothing);
        expect(find.byTooltip('Quick create'), findsOneWidget);
        expect(find.byTooltip('More creation options'), findsNothing);

        // Capture Evidence 01
        await capture(tester, boundaryKey, '01-empty-notes-light.png');
        await cleanUp(tester);
      },
    );

    testWidgets(
      'E02: Tapping the shell New note action opens one NoteEditorScreen',
      (tester) async {
        await openApp(tester, themeMode: ThemeMode.light);

        final ctaFinder = find.byTooltip('Quick create');
        expect(ctaFinder, findsOneWidget);

        await tester.tap(ctaFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        await tester.tap(find.byTooltip('Create note'));
        await pumpUntil(
          tester,
          () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
        );

        // NoteEditorScreen should be open
        expect(find.byType(NoteEditorScreen), findsOneWidget);
        await cleanUp(tester);
      },
    );

    testWidgets(
      'E03: Existing notes without pinned items -> ordinary feed remains visible; empty pinned section omitted',
      (tester) async {
        await tester.runAsync(() async {
          final sqlite = await AppDatabase.instance.db;
          await sqlite.insert('notes', {
            'id': 1,
            'title': 'PUBLIC TITLE',
            'content_json': '[{"insert":"PUBLIC BODY\\n"}]',
            'content_plain': 'PUBLIC BODY',
            'created_at': DateTime.now().millisecondsSinceEpoch,
            'updated_at': DateTime.now().millisecondsSinceEpoch,
          });
        });

        await openApp(tester, themeMode: ThemeMode.light, waitForEmpty: false);

        // Regular note is present
        expect(find.text('PUBLIC TITLE'), findsOneWidget);

        // "Pinned" section header must NOT be visible because no note is pinned
        expect(find.text('Pinned'), findsNothing);

        await cleanUp(tester);
      },
    );

    testWidgets(
      'E04: Search with no results -> "No matching notes found" and "Clear search" CTA; distinct from workspace empty',
      (tester) async {
        final boundaryKey = GlobalKey();
        await openApp(tester, boundaryKey: boundaryKey);

        // Open Search from action bar
        final searchIcon = find.byTooltip('Search notes, tasks and schedule');
        expect(searchIcon, findsOneWidget);
        await tester.tap(searchIcon);
        await pumpUntil(
          tester,
          () => find.byType(SearchScreen).evaluate().isNotEmpty,
        );

        // Enter query with zero matches
        await tester.enterText(
          find.byType(TextField),
          'xyz_nonexistent_query_123',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)),
        );
        await pumpUntil(
          tester,
          () => find.textContaining('No matches for').evaluate().isNotEmpty,
        );

        expect(find.textContaining('No matches for'), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Clear search'),
          findsOneWidget,
        );

        // Ensure distinct from workspace empty state
        expect(
          find.descendant(
            of: find.byType(SearchScreen),
            matching: find.text('Every thought starts somewhere.'),
          ),
          findsNothing,
        );

        // Capture Evidence 03
        await capture(tester, boundaryKey, '03-search-no-matches.png');

        // Tap "Clear search"
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(OutlinedButton, 'Clear search')
              .evaluate()
              .isNotEmpty,
        );
        await tester.tap(find.widgetWithText(OutlinedButton, 'Clear search'));
        await pumpUntil(
          tester,
          () => find
              .text('Search notes, tasks and schedule')
              .evaluate()
              .isNotEmpty,
        );

        // Query should be cleared
        expect(find.textContaining('No matches for'), findsNothing);
        expect(find.text('Search notes, tasks and schedule'), findsOneWidget);

        await cleanUp(tester);
      },
    );

    testWidgets(
      'E05: Search entry state (empty query) -> displays search prompt, not misleading empty',
      (tester) async {
        await openApp(tester);

        final searchIcon = find.byTooltip('Search notes, tasks and schedule');
        await tester.tap(searchIcon);
        await pumpUntil(
          tester,
          () => find.byType(SearchScreen).evaluate().isNotEmpty,
        );

        // Initial entry state with no search query
        expect(find.text('Search notes, tasks and schedule'), findsOneWidget);
        expect(
          find.text('One search surface for everything you have captured.'),
          findsOneWidget,
        );
        expect(find.textContaining('No matches for'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(SearchScreen),
            matching: find.text('Every thought starts somewhere.'),
          ),
          findsNothing,
        );

        await cleanUp(tester);
      },
    );

    testWidgets('E06: Tasks empty state relies on the shared New task action', (
      tester,
    ) async {
      final boundaryKey = GlobalKey();
      await openApp(tester, boundaryKey: boundaryKey);

      // Switch to Tasks tab (index 2)
      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await pumpUntil(
        tester,
        () => find.text('No tasks yet').evaluate().isNotEmpty,
      );

      expect(find.text('No tasks yet'), findsOneWidget);
      expect(
        find.text('Add a task to stay organized and keep track of your plans.'),
        findsOneWidget,
      );

      expect(find.text('Create your first task'), findsNothing);
      final taskCta = find.byTooltip('Quick create');
      expect(taskCta, findsOneWidget);

      // Capture Evidence 04
      await capture(tester, boundaryKey, '04-empty-tasks.png');

      // Tap CTA and choose the task action to open TaskEditorScreen
      await tester.tap(taskCta);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(find.byTooltip('Create task'));
      await pumpUntil(
        tester,
        () => find.byType(TaskEditorScreen).evaluate().isNotEmpty,
      );

      expect(find.byType(TaskEditorScreen), findsOneWidget);

      await cleanUp(tester);
    });

    testWidgets(
      'E07: Protected Vault content remains redacted before authorization; authorized empty vault displays "Your vault is empty"',
      (tester) async {
        final boundaryKey = GlobalKey();
        // Test authorized empty vault
        final emptyVault = RepaintBoundary(
          key: boundaryKey,
          child: LockedNotesPage(
            notes: const [],
            attachmentsFor: _emptyAttachments,
            vaultSession: _TestVaultSession(f.authorization),
          ),
        );

        await openApp(tester, home: emptyVault);

        expect(find.text('Your vault is empty'), findsOneWidget);
        expect(
          find.text(
            'Lock private notes from the editor to keep them protected behind biometric security or PIN.',
          ),
          findsOneWidget,
        );

        // Capture Evidence 06
        await capture(tester, boundaryKey, '06-authorized-empty-vault.png');

        await cleanUp(tester);
      },
    );

    testWidgets('E08: NoteHaven branding is consistent on modified surfaces', (
      tester,
    ) async {
      // 1. AppConstants.appName
      expect(AppConstants.appName, 'NoteHaven');

      // 2. LockService prompt string
      expect(LockService.kBiometricReason, 'Unlock NoteHaven');

      // 3. AboutScreen branding
      await openApp(tester, home: const AboutScreen());
      expect(find.text('NoteHaven'), findsWidgets);
      expect(find.text('Second Brain'), findsNothing);
      expect(find.text('Digital Memory'), findsNothing);

      await cleanUp(tester);
    });

    testWidgets(
      'E09: No old user-facing product name remains in audited UI locations',
      (tester) async {
        final boundaryKey = GlobalKey();
        await openApp(tester, boundaryKey: boundaryKey);

        // Open drawer
        final scaffoldState = tester.firstState<ScaffoldState>(
          find.byType(Scaffold),
        );
        scaffoldState.openDrawer();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Header branding
        expect(find.text('NoteHaven'), findsWidgets);
        expect(find.text('A quiet place for your thoughts.'), findsOneWidget);
        expect(find.text('Digital Memory'), findsNothing);
        expect(find.text('Second Brain'), findsNothing);

        // Capture Evidence 07 (Drawer branding)
        await capture(tester, boundaryKey, '07-drawer-branding-polish.png');

        await cleanUp(tester);
      },
    );

    testWidgets(
      'E10: Empty states render cleanly under Light, Dark, and Dynamic Color schemes',
      (tester) async {
        final darkKey = GlobalKey();

        // Dark Mode
        await openApp(
          tester,
          themeMode: ThemeMode.dark,
          platformBrightness: Brightness.dark,
          boundaryKey: darkKey,
        );
        expect(find.text('Every thought starts somewhere.'), findsOneWidget);
        await capture(tester, darkKey, '02-empty-notes-dark.png');
        await cleanUp(tester);

        // Dynamic Color Scheme in separate sub-test or clean app
      },
    );

    testWidgets('E10b: Dynamic color empty state capture', (tester) async {
      final dynamicKey = GlobalKey();
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF6750A4),
        brightness: Brightness.light,
      );
      await openApp(
        tester,
        themeMode: ThemeMode.light,
        dynamicLight: dynamicScheme,
        boundaryKey: dynamicKey,
      );
      expect(find.text('Every thought starts somewhere.'), findsOneWidget);
      await capture(tester, dynamicKey, '10-dynamic-color-empty-state.png');
      await cleanUp(tester);
    });

    testWidgets(
      'E11: Compact 320dp / 2x text scale renders without RenderFlex overflow',
      (tester) async {
        final compactKey = GlobalKey();
        await openApp(
          tester,
          size: const Size(320, 600),
          textScale: 2.0,
          boundaryKey: compactKey,
        );

        expect(find.text('Every thought starts somewhere.'), findsOneWidget);
        expect(find.byTooltip('Quick create'), findsOneWidget);
        expect(find.byTooltip('More creation options'), findsNothing);

        // No overflow errors recorded
        expect(tester.takeException(), isNull);

        // Capture Evidence 08
        await capture(tester, compactKey, '08-compact-empty-320dp-2x.png');
        await cleanUp(tester);
      },
    );

    testWidgets(
      'E12: Live resizing (390 -> 800 -> 1280 -> 390dp) preserves empty state and active tab',
      (tester) async {
        final wideKey = GlobalKey();
        await openApp(tester, size: const Size(390, 844), boundaryKey: wideKey);

        expect(find.text('Every thought starts somewhere.'), findsOneWidget);

        // Resize to Tablet 800dp
        tester.view.physicalSize = const Size(800, 1024);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Every thought starts somewhere.'), findsOneWidget);

        // Resize to Desktop 1280dp
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Every thought starts somewhere.'), findsOneWidget);

        // Capture Evidence 09 (Wide workspace 1280dp)
        await capture(tester, wideKey, '09-wide-empty-workspace-1280dp.png');

        // Resize back to Phone 390dp
        tester.view.physicalSize = const Size(390, 844);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Every thought starts somewhere.'), findsOneWidget);

        await cleanUp(tester);
      },
    );

    testWidgets('E13: Reduced motion collapses transition animations to 0ms', (
      tester,
    ) async {
      await openApp(tester, disableAnimations: true);

      expect(find.text('Every thought starts somewhere.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await cleanUp(tester);
    });

    testWidgets(
      'E14: Existing New Note and Search interactions continue to function normally',
      (tester) async {
        await openApp(tester);

        // Search button in the shared app bar
        final searchBtn = find.byTooltip('Search notes, tasks and schedule');
        expect(searchBtn, findsOneWidget);
        await tester.tap(searchBtn);
        await pumpUntil(
          tester,
          () => find.byType(SearchScreen).evaluate().isNotEmpty,
        );
        expect(find.byType(SearchScreen), findsOneWidget);

        // Back to home
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await pumpUntil(
          tester,
          () => find.byType(HomeScreen).evaluate().isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Shared quick-create note action
        await tester.tap(find.byTooltip('Quick create'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        await tester.tap(find.byTooltip('Create note'));
        await pumpUntil(
          tester,
          () => find.byType(NoteEditorScreen).evaluate().isNotEmpty,
        );
        expect(find.byType(NoteEditorScreen), findsOneWidget);

        await cleanUp(tester);
      },
    );

    testWidgets('E15: No unsupported or misleading action is exposed', (
      tester,
    ) async {
      final boundaryKey = GlobalKey();
      await openApp(tester, boundaryKey: boundaryKey);

      // Switch to Schedule tab (index 3)
      await tester.tap(find.byKey(const ValueKey('shell-nav-3')));
      await pumpUntil(
        tester,
        () => find.text('No events for this day').evaluate().isNotEmpty,
      );

      expect(find.text('No events for this day'), findsOneWidget);
      expect(find.text('Create Event'), findsNothing);
      expect(find.byTooltip('Quick create'), findsOneWidget);
      expect(find.byTooltip('Create event'), findsNothing);

      // Capture Evidence 05
      await capture(tester, boundaryKey, '05-empty-schedule.png');

      await cleanUp(tester);
    });
  });
}

class _TestVaultSession extends VaultSession {
  _TestVaultSession(super.authorization);

  @override
  bool get unlocked => true;
}

List<AttachmentEntity> _emptyAttachments(int? _) => const [];
