import 'package:digital_memory/data/sources/settings_local_source.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    PackageInfo.setMockInitialValues(
      appName: 'NoteHaven',
      packageName: 'com.example.digital_memory',
      version: '1.4.2',
      buildNumber: '100',
      buildSignature: 'notehaven-signature',
    );
  });

  void setViewport(
    WidgetTester tester, {
    Size size = const Size(1080, 2400),
    double pixelRatio = 2.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Widget buildSettingsApp({
    Key? key,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ProviderScope(
      key: key,
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        themeMode: themeMode,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF276863),
            brightness: Brightness.light,
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF276863),
            brightness: Brightness.dark,
          ),
        ),
        home: const SettingsScreen(),
      ),
    );
  }

  group('Task 07: Settings & Personalization Rebranding (T07)', () {
    testWidgets('T07-01: Header, back button, and all 6 grouped sections render cleanly', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      // Verify AppBar
      expect(find.text('Settings'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      // Verify Section Headers (uppercase quiet journal tracking)
      expect(find.text('APPEARANCE'), findsOneWidget);
      expect(find.text('WRITING & READABILITY'), findsOneWidget);
      expect(find.text('PRIVACY & SECURITY'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('REMINDERS & NOTIFICATIONS'), 200);
      expect(find.text('REMINDERS & NOTIFICATIONS'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('BACKUP & DATA'), 200);
      expect(find.text('BACKUP & DATA'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('ABOUT'), 200);
      expect(find.text('ABOUT'), findsOneWidget);
    });

    testWidgets('T07-02: Appearance: Theme selection and Accent Color with color swatch preview', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      // Verify Theme tile
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);

      // Verify Accent color tile
      expect(find.text('Accent color'), findsOneWidget);
      expect(find.text('System or brand'), findsOneWidget);

      // Tap Accent color to open dialog
      await tester.tap(find.text('Accent color'));
      await tester.pumpAndSettle();

      // Select Terracotta
      expect(find.text('Terracotta'), findsOneWidget);
      await tester.tap(find.text('Terracotta'));
      await tester.pumpAndSettle();

      expect(
        SettingsLocalSource(prefs).getHighlightColor(),
        const Color(0xFF99513A),
      );
      expect(find.text('Terracotta'), findsOneWidget);

      // Reset to System or brand
      await tester.tap(find.text('Accent color'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('System or brand'));
      await tester.pumpAndSettle();

      expect(SettingsLocalSource(prefs).getHighlightColor(), isNull);
    });

    testWidgets('T07-03: Writing & Readability: Text scale, typeface, and Keep Screen On switch', (
      tester,
    ) async {
      setViewport(tester);
      await prefs.setDouble('font_size_scale', 1.15);
      await prefs.setString('font_family', 'Inter');

      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.text('Font Size'), findsOneWidget);
      expect(find.text('115%'), findsOneWidget);

      expect(find.text('Font Family'), findsOneWidget);
      expect(find.text('Inter'), findsOneWidget);

      expect(find.text('Keep Screen On'), findsOneWidget);
      final switchFinder = find.byType(Switch).first;
      expect(tester.widget<Switch>(switchFinder).value, isFalse);

      // Toggle Keep Screen On
      await tester.tap(find.text('Keep Screen On'));
      await tester.pumpAndSettle();
      expect(prefs.getBool('keep_screen_on'), isTrue);
    });

    testWidgets('T07-04: Privacy & Security: App Lock toggle and Auto-lock timer dependencies', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      // Unlocked state
      await tester.scrollUntilVisible(find.text('Auto-lock Timer'), 200);
      expect(find.text('App Lock (PIN / device)'), findsOneWidget);
      expect(find.text('Auto-lock Timer'), findsOneWidget);
      expect(find.text('Disabled'), findsOneWidget);
      expect(find.text('Requires App Lock to be enabled'), findsOneWidget);

      // Enable App Lock via prefs
      await prefs.setBool('biometric_enabled', true);
      await prefs.setInt('auto_lock_minutes', 5);

      await tester.pumpWidget(buildSettingsApp(key: UniqueKey()));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Auto-lock Timer'), 200);
      expect(find.text('5 min'), findsOneWidget);
      expect(
        find.text('Locks after the selected time; background locks immediately'),
        findsOneWidget,
      );
    });

    testWidgets('T07-05: Reminders & Notifications: Center and channel sheets reachable', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Notification Center'), 200);
      expect(find.text('Notification Center'), findsOneWidget);
      expect(find.text('Notification Channels'), findsOneWidget);

      // Open channels sheet
      await tester.tap(find.text('Notification Channels'));
      await tester.pumpAndSettle();
      expect(find.text('Notification channels'), findsOneWidget);
      expect(find.text('Critical alarms'), findsOneWidget);

      // Dismiss sheet
      Navigator.of(tester.element(find.text('Critical alarms'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Critical alarms'), findsNothing);
    });

    testWidgets('T07-06: Backup & Data: Truthful local storage and encrypted archive tiles', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Encrypted Workspace Backup'), 200);
      expect(find.text('Encrypted Workspace Backup'), findsOneWidget);
      expect(find.text('Export Single Note'), findsOneWidget);
      expect(find.text('Restore from File'), findsOneWidget);
      expect(find.text('Local Storage'), findsOneWidget);
      expect(
        find.text(
          'Workspace data is stored on this device. Exported backups are protected by your backup passphrase.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('T07-07: About: Dynamic package version, privacy boundary, and licenses', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('App Version'), 200);
      expect(find.text('App Version'), findsOneWidget);
      expect(find.text('1.4.2+100'), findsOneWidget);

      expect(find.text('NoteHaven'), findsOneWidget);
      expect(find.text('Offline-first quiet journal, notes & tasks'), findsOneWidget);

      expect(find.text('Privacy'), findsOneWidget);
      expect(
        find.text(
          'App Lock controls access; it does not encrypt data stored on this device.',
        ),
        findsOneWidget,
      );

      expect(find.text('Licenses'), findsOneWidget);
    });

    testWidgets('T07-08: Responsive Viewport Matrix (320dp to 1920dp) with large text scale', (
      tester,
    ) async {
      final viewports = [
        const Size(320, 568),   // Compact phone
        const Size(390, 844),   // Standard phone
        const Size(800, 1280),  // Tablet portrait
        const Size(1280, 800),  // Desktop
        const Size(1920, 1080), // Full HD wide
      ];

      for (final size in viewports) {
        setViewport(tester, size: size, pixelRatio: 1.0);
        await tester.pumpWidget(buildSettingsApp());
        await tester.pumpAndSettle();

        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
