import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/about/about_screen.dart';
import 'package:digital_memory/presentation/views/about/privacy_security_screen.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      version: '1.2.0',
      buildNumber: '102',
      buildSignature: 'notehaven-sig',
    );

    String? mockClipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (methodCall) async {
      if (methodCall.method == 'Clipboard.setData') {
        mockClipboardText =
            (methodCall.arguments as Map<dynamic, dynamic>)['text'] as String?;
        return null;
      } else if (methodCall.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': mockClipboardText};
      }
      return null;
    });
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

  Widget buildAboutApp({
    ThemeMode themeMode = ThemeMode.light,
    Widget home = const AboutScreen(),
  }) {
    return ProviderScope(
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
        home: home,
      ),
    );
  }

  group('Task 05: About & Application Information Workspace (T05)', () {
    testWidgets('T05-01: Brand Identity & Tranquil Motif Presentation', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // App Header
      expect(find.text('About NoteHaven'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);

      // Brand Identity
      expect(find.text('NoteHaven'), findsWidgets);
      expect(find.text('THE QUIET JOURNAL'), findsOneWidget);
      expect(
        find.text(
          'A simple, calm and private space to capture notes, plan tasks, and organize your day.',
        ),
        findsOneWidget,
      );

      // Action Tiles present
      expect(find.text('About the app'), findsOneWidget);
      expect(find.text('Privacy & Security'), findsOneWidget);
      expect(find.text('Open-source licenses'), findsOneWidget);
      expect(find.text("What's New"), findsOneWidget);
      expect(find.text('Feedback & Support'), findsOneWidget);
    });

    testWidgets('T05-02: Dynamic Package Version & Build Number Presentation', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // Dynamic version injected via PackageInfo
      expect(find.text('Version 1.2.0 (Build 102)'), findsOneWidget);
    });

    testWidgets('T05-03: Privacy & Security Screen & Fact-Checked Details', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // Scroll to and tap Privacy & Security tile
      await tester.scrollUntilVisible(find.text('Privacy & Security'), 100);
      await tester.tap(find.text('Privacy & Security'));
      await tester.pumpAndSettle();

      // Verify on PrivacySecurityScreen
      expect(find.byType(PrivacySecurityScreen), findsOneWidget);
      expect(find.text('Privacy & Security'), findsOneWidget);
      expect(find.text('Your data, your control.'), findsOneWidget);

      // Fact 1: Local Storage
      expect(find.text('Local Data Storage'), findsOneWidget);
      expect(
        find.text(
          'All notes, tasks, and attachments are stored locally on your device.',
        ),
        findsOneWidget,
      );

      // Fact 2: App Lock
      expect(find.text('App Lock'), findsOneWidget);
      expect(
        find.text(
          'Restricts access to the app using a PIN or biometric authentication.',
        ),
        findsOneWidget,
      );

      // Fact 3: Encrypted Backups
      await tester.scrollUntilVisible(find.text('Encrypted Backups'), 100);
      expect(find.text('Encrypted Backups'), findsOneWidget);
      expect(
        find.text(
          'Backups exported from the app are encrypted (AES-GCM + Argon2id).',
        ),
        findsOneWidget,
      );

      // Fact 4: Architectural Note & Boundary
      await tester.scrollUntilVisible(find.text('Note'), 100);
      expect(find.text('Note'), findsOneWidget);
      expect(
        find.text(
          'The app lock protects access to your data. On-device data is stored locally and is not separately encrypted.',
        ),
        findsOneWidget,
      );

      // Verify back navigation returns to AboutScreen
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.byType(PrivacySecurityScreen), findsNothing);
    });

    testWidgets('T05-04: Flutter Open-Source Licenses Page Invocation', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // Tap Open-source licenses
      await tester.scrollUntilVisible(find.text('Open-source licenses'), 100);
      await tester.tap(find.text('Open-source licenses'));
      await tester.pumpAndSettle();

      // Verify LicensePage opened
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('NoteHaven'), findsWidgets);

      // Pop LicensePage
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.byType(LicensePage), findsNothing);
    });

    testWidgets('T05-05: About the App & What\'s New Modal Sheets', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // Open About the app sheet
      await tester.scrollUntilVisible(find.text('About the app'), 100);
      await tester.tap(find.text('About the app'));
      await tester.pumpAndSettle();

      expect(find.text('The Quiet Journal'), findsWidgets);
      expect(find.text('Offline-First Notes'), findsOneWidget);
      expect(find.text('Integrated Task Lists'), findsOneWidget);

      // Dismiss sheet
      Navigator.of(tester.element(find.text('Offline-First Notes'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Offline-First Notes'), findsNothing);

      // Open What's New sheet
      await tester.scrollUntilVisible(find.text("What's New"), 100);
      await tester.tap(find.text("What's New"));
      await tester.pumpAndSettle();

      expect(find.text("What's New in NoteHaven"), findsOneWidget);
      expect(find.text('The Quiet Journal Rebrand'), findsOneWidget);
      expect(find.text('Private Notes Vault'), findsOneWidget);
      expect(find.text('Comprehensive Calendar Views'), findsOneWidget);

      // Dismiss sheet
      Navigator.of(tester.element(find.text('The Quiet Journal Rebrand'))).pop();
      await tester.pumpAndSettle();
      expect(find.text("What's New in NoteHaven"), findsNothing);
    });

    testWidgets('T05-06: Feedback & Support Verified Copy Action', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildAboutApp());
      await tester.pumpAndSettle();

      // Scroll to and tap Feedback & Support
      await tester.scrollUntilVisible(find.text('Feedback & Support'), 100);
      await tester.tap(find.text('Feedback & Support'));
      await tester.pumpAndSettle();

      expect(find.text('support@notehaven.app'), findsOneWidget);
      expect(find.text('Copy Email Address'), findsOneWidget);

      // Tap copy email button
      await tester.tap(find.text('Copy Email Address'));
      await tester.pumpAndSettle();

      // Verify clipboard received the email
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      expect(clipboardData?.text, 'support@notehaven.app');

      // Verify SnackBar confirmation
      expect(
        find.text('Support email copied to clipboard (support@notehaven.app)'),
        findsOneWidget,
      );
    });

    testWidgets('T05-07: SettingsScreen Navigation to About and Privacy Screens', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(
        buildAboutApp(home: const SettingsScreen()),
      );
      await tester.pumpAndSettle();

      // Scroll to About section in Settings
      await tester.scrollUntilVisible(find.text('App Version'), 200);
      await tester.pumpAndSettle();

      // Tap Privacy tile in Settings
      await tester.tap(find.widgetWithText(InkWell, 'Privacy'));
      await tester.pumpAndSettle();

      // Verifies PrivacySecurityScreen reached
      expect(find.byType(PrivacySecurityScreen), findsOneWidget);
      expect(find.text('Your data, your control.'), findsOneWidget);

      // Go back to Settings
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Tap NoteHaven tile in Settings
      await tester.tap(find.widgetWithText(InkWell, 'NoteHaven'));
      await tester.pumpAndSettle();

      // Verifies AboutScreen reached
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('About NoteHaven'), findsOneWidget);

      // Go back to Settings
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('T05-08: Responsive Viewport Matrix (320dp to 1920dp)', (
      tester,
    ) async {
      final viewports = [
        const Size(320, 568),   // Small phone
        const Size(360, 640),   // Compact Android
        const Size(393, 852),   // Standard phone
        const Size(430, 932),   // Large phone
        const Size(600, 960),   // Small tablet
        const Size(768, 1024),  // Tablet portrait
        const Size(1024, 768),  // Tablet landscape
        const Size(1280, 800),  // Desktop standard
        const Size(1440, 900),  // Desktop widescreen
        const Size(1920, 1080), // Desktop Full HD
      ];

      for (final size in viewports) {
        setViewport(tester, size: size, pixelRatio: 1.0);

        // Test AboutScreen
        await tester.pumpWidget(buildAboutApp(home: const AboutScreen()));
        await tester.pumpAndSettle();
        expect(find.byType(AboutScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Test PrivacySecurityScreen
        await tester.pumpWidget(
          buildAboutApp(home: const PrivacySecurityScreen()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PrivacySecurityScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('T05-09: Accessibility, Dark Theme & 200% Text Scaling', (
      tester,
    ) async {
      // 200% text scale in dark theme
      setViewport(tester, size: const Size(1080, 2400));
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(
        buildAboutApp(themeMode: ThemeMode.dark, home: const AboutScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AboutScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Privacy Screen at 200% text scale
      await tester.pumpWidget(
        buildAboutApp(
          themeMode: ThemeMode.dark,
          home: const PrivacySecurityScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PrivacySecurityScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
