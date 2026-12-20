import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/search/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase db;
  setUpAll(() async {
    await f.open();
    db = AppDriftDatabase.inDirectory(f.directory.path);
    final sql = await AppDatabase.instance.db;
    await sql.update('notes', {'category': 'PRIVATE TAG'}, where: 'id = 2');
    final note = (await f.repo.getNote(1))!;
    await f.repo.upsert(note.copyWith(category: 'Work', isPinned: true));
  });
  setUp(() async {
    await f.prefs.clear();
  });
  tearDownAll(() async {
    await db.close();
    await f.close();
  });

  for (final config in [
    (const Size(320, 568), 1.8),
    (const Size(320, 568), 2.0),
    (const Size(393, 852), 1.0),
  ]) {
    testWidgets(
      'discovery stays usable and private at ${config.$1} scale ${config.$2}',
      (tester) async {
        tester.view.physicalSize = config.$1;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            f.app(
              Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(config.$2)),
                  child: const HomeScreen(),
                ),
              ),
              drift: db,
            ),
          );
          await pumpUntil(
            tester,
            () => find
                .text('PUBLIC TITLE', skipOffstage: false)
                .evaluate()
                .isNotEmpty,
          );
          await tester.pump(const Duration(milliseconds: 400));
          final notesNav = tester.widget<Semantics>(
            find.byKey(const ValueKey('shell-nav-1')),
          );
          expect(notesNav.properties.selected, isTrue);
          expect(
            find.text('Your notes, captured and organized.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          void expectPrivateRedacted() {
            final tree = tester
                .getSemantics(find.byType(Scaffold).first)
                .toStringDeep();
            expect(tree.contains('PRIVATE TITLE'), isFalse);
            expect(tree.contains('PRIVATE BODY'), isFalse);
            expect(tree.contains('PRIVATE TAG'), isFalse);
            expect(tree.contains('PRIVATE FILE'), isFalse);
          }

          expectPrivateRedacted();
          final vm = ProviderScope.containerOf(
            tester.element(find.byType(HomeScreen)),
          ).read(homeVmProvider);
          await tester.runAsync(() => vm.setSort(SortOption.title));
          final order = vm.notes.map((n) => n.id).toList();
          await tester.runAsync(vm.toggleViewMode);
          await tester.pump();
          await tester.runAsync(vm.toggleViewMode);
          await tester.pump();
          expect(vm.notes.map((n) => n.id).toList(), order);
          expect(vm.sortOption, SortOption.title);
          expect(vm.notes.singleWhere((n) => n.id == 1).isPinned, isTrue);
          expectPrivateRedacted();
          await tester.tap(find.byTooltip('Search notes, tasks and schedule'));
          await pumpUntil(
            tester,
            () => find.byType(SearchScreen).evaluate().isNotEmpty,
          );
          await tester.pump(const Duration(milliseconds: 400));
          final field = find.byType(TextField);
          expect(field, findsOneWidget);
          // Search filters are content types, not invented note categories.
          expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
          expect(find.widgetWithText(ChoiceChip, 'Notes'), findsOneWidget);
          expect(find.widgetWithText(ChoiceChip, 'Tasks'), findsOneWidget);
          expect(find.widgetWithText(ChoiceChip, 'Schedule'), findsOneWidget);
          await tester.enterText(field, 'PRIVATE');
          await tester.pump(const Duration(milliseconds: 320));
          final search = ProviderScope.containerOf(
            tester.element(find.byType(SearchScreen)),
          ).read(searchVmProvider);
          await pumpUntil(tester, () => !search.loading);
          expect(search.results, isEmpty);
          expectPrivateRedacted();
          await tester.tap(find.byTooltip('Clear search'));
          await tester.pump();
          expect(search.query, isEmpty);
          expect(search.results, isEmpty);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
