import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase db;
  setUpAll(() async { await f.open(); db = AppDriftDatabase.inDirectory(f.directory.path); });
  tearDownAll(() async { await db.close(); await f.close(); });
  testWidgets('Notes landing and drawer track live tabs', (tester) async {
    await tester.pumpWidget(f.app(const HomeScreen(), drift: db));
    await pumpUntil(tester, () => find.text('PUBLIC TITLE').evaluate().isNotEmpty);
    final tabs = tester.widget<TabBar>(find.byType(TabBar));
    expect(tabs.controller!.index, 1);
    expect(find.text('Search notes'), findsOneWidget);
    await tester.tap(find.byTooltip('More creation options'));
    await tester.pumpAndSettle();
    expect(find.text('Text note'), findsOneWidget);
    expect(find.text('Schedule event'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'History'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Tasks'));
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, () => !ProviderScope.containerOf(tester.element(find.byType(HomeScreen))).read(tasksVmProvider).isLoading);
    await tester.pumpAndSettle();
    expect(tabs.controller!.index, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
