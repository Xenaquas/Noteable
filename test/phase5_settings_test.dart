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
      appName: 'Digital Memory',
      packageName: 'com.example.digital_memory',
      version: '2.5.0',
      buildNumber: '42',
      buildSignature: 'test-signature',
    );
  });

  void setViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Widget buildSettingsApp() {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MaterialApp(
        home: SettingsScreen(),
      ),
    );
  }

  group('Checkpoint 5.3 — Honest Settings & Version Presentation (F13)', () {
    testWidgets('Misleading placeholder actions are completely eliminated', (tester) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      // No fake logout button
      expect(find.text('Log Out'), findsNothing);
      expect(find.byIcon(Icons.logout), findsNothing);

      // No fake voice setting
      expect(find.text('Voice'), findsNothing);
      expect(find.text('Ryan (US)'), findsNothing);

      // No fake update checker or rate buttons
      expect(find.text('Check for Updates'), findsNothing);
      expect(find.text('Rate on Play Store'), findsNothing);
      expect(find.text('Made with ?? in Flutter'), findsNothing);
    });

    testWidgets('Honest Backup & Storage section is presented clearly', (tester) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Encrypted Workspace Backup'), 200);
      expect(find.text('Encrypted Workspace Backup'), findsOneWidget);
      expect(find.text('Export Single Note'), findsOneWidget);
      expect(find.text('Restore from File'), findsOneWidget);
      expect(find.text('Local Storage'), findsOneWidget);

      // Misleading "Auto Backup: Unavailable" is replaced
      expect(find.text('Auto Backup'), findsNothing);
    });

    testWidgets('App version dynamically loads from PackageInfo', (tester) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('App Version'), 200);
      expect(find.text('App Version'), findsOneWidget);
      expect(find.text('2.5.0+42'), findsOneWidget);

      // Old hardcoded Phase 3 preview string must not exist
      expect(find.text('1.0.0 (1) · Phase 3 preview'), findsNothing);
    });

    testWidgets('Theme and appearance options remain accessible', (tester) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Font Family'), findsOneWidget);
      expect(find.text('Font Size'), findsOneWidget);
      expect(find.text('Notification Center'), findsOneWidget);
    });
  });
}
