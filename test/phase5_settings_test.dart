import 'package:digital_memory/app/app.dart';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/data/sources/settings_local_source.dart';
import 'package:digital_memory/presentation/view_models/app_settings_vm.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopNotificationSync extends NotificationSyncService {
  _NoopNotificationSync(AppDriftDatabase database)
    : super(ReminderRepository(database), TaskRepository(database));

  @override
  Future<void> enterForeground() async {}
}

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
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MaterialApp(home: SettingsScreen()),
    );
  }

  group('Checkpoint 5.3 — Honest Settings & Version Presentation (F13)', () {
    testWidgets('accent selection persists and can return to system colors', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accent color'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blue'));
      await tester.pumpAndSettle();
      expect(
        SettingsLocalSource(prefs).getHighlightColor(),
        const Color(0xFF405F91),
      );
      expect(find.text('Blue'), findsOneWidget);
      await tester.tap(find.text('Accent color'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('System or brand'));
      await tester.pumpAndSettle();
      expect(SettingsLocalSource(prefs).getHighlightColor(), isNull);
      expect(SettingsLocalSource(prefs).getUseDynamicColor(), isFalse);
    });

    testWidgets('Misleading placeholder actions are completely eliminated', (
      tester,
    ) async {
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

    testWidgets('Honest Backup & Storage section is presented clearly', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Encrypted Workspace Backup'),
        200,
      );
      expect(find.text('Encrypted Workspace Backup'), findsOneWidget);
      expect(find.text('Export Single Note'), findsOneWidget);
      expect(find.text('Restore from File'), findsOneWidget);
      expect(find.text('Local Storage'), findsOneWidget);

      // Misleading "Auto Backup: Unavailable" is replaced
      expect(find.text('Auto Backup'), findsNothing);
    });

    testWidgets('App version dynamically loads from PackageInfo', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('App Version'), 200);
      expect(find.text('App Version'), findsOneWidget);
      expect(find.text('2.5.0+42'), findsOneWidget);

      // Old hardcoded Phase 3 preview string must not exist
      expect(find.text('1.0.0 (1) · Phase 3 preview'), findsNothing);
    });

    testWidgets('Theme and appearance options remain accessible', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Font Family'), findsOneWidget);
      expect(find.text('Font Size'), findsOneWidget);
      expect(find.text('Notification Center'), findsOneWidget);
    });

    testWidgets('Production App theme transition respects reduced motion', (
      tester,
    ) async {
      final database = AppDriftDatabase();
      final sync = _NoopNotificationSync(database);
      addTearDown(() async {
        sync.dispose();
        await database.close();
      });
      final settingsVm = AppSettingsViewModel(SettingsLocalSource(prefs));

      Widget app({required bool disableAnimations}) => MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appSettingsProvider.overrideWith((ref) => settingsVm),
            notificationSyncServiceProvider.overrideWithValue(sync),
          ],
          child: const App(home: SizedBox.shrink()),
        ),
      );

      await tester.pumpWidget(app(disableAnimations: true));
      await tester.pump();
      final reducedMotionApp = tester.widget<MaterialApp>(
        find.byType(MaterialApp).first,
      );
      expect(reducedMotionApp.themeAnimationDuration, Duration.zero);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(app(disableAnimations: false));
      await tester.pump();
      final regularMotionApp = tester.widget<MaterialApp>(
        find.byType(MaterialApp).first,
      );
      expect(
        regularMotionApp.themeAnimationDuration,
        const Duration(milliseconds: 200),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Palette and theme choices remain explicit and persistent', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      expect(find.text('Use Material You colors'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).value,
        isFalse,
        reason: 'New installs default to NoteHaven Obsidian Mint.',
      );
      expect(
        find.text('Use your saved accent or NoteHaven Obsidian Mint'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Use Material You colors'));
      await tester.tap(find.text('Use Material You colors'));
      await tester.pumpAndSettle();
      expect(prefs.getBool('use_dynamic_color'), isTrue);
      expect(
        find.text('Match Android wallpaper colors when available'),
        findsOneWidget,
      );

      await tester.tap(find.text('Dark').last);
      await tester.pumpAndSettle();
      expect(prefs.getInt('theme_mode'), ThemeMode.dark.index);
      expect(find.text('Dark'), findsOneWidget);
    });

    testWidgets('Font size and enabled auto-lock values are shown accurately', (
      tester,
    ) async {
      setViewport(tester);
      await prefs.setDouble('font_size_scale', 1.25);
      await prefs.setBool('biometric_enabled', true);
      await prefs.setInt('auto_lock_minutes', 10);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.text('125%'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Auto-lock Timer'), 200);
      expect(find.text('10 min'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Disabled auto-lock explains its App Lock dependency', (
      tester,
    ) async {
      setViewport(tester);
      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Auto-lock Timer'), 200);
      expect(find.text('Disabled'), findsOneWidget);
      expect(find.text('Requires App Lock to be enabled'), findsOneWidget);
      await tester.tap(find.text('Auto-lock Timer'));
      await tester.pump();
      expect(
        find.text('Enable App Lock to activate the auto-lock timer.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
