import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notehaven/core/themes/app_theme.dart';
import 'package:notehaven/presentation/shell/adaptive_navigation.dart';
import 'package:notehaven/presentation/shell/app_destinations.dart';
import 'package:notehaven/presentation/shell/radial_quick_create.dart';
import 'package:notehaven/presentation/views/home/widgets/schedule_workspace_components.dart';
import 'package:notehaven/presentation/widgets/quiet_journal_illustration.dart';

void main() {
  testWidgets(
    'Quiet Journal brand mark and all 5 illustrations render in light and dark mode',
    (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            themeAnimationDuration: Duration.zero,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    const NoteHavenBrandMark(size: 48),
                    for (final asset in QuietJournalAsset.values)
                      QuietJournalIllustration(asset: asset, size: 96),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(Image), findsNWidgets(6));
        if (mode == ThemeMode.dark) {
          // Every illustration must sit inside a warm ivory stationery card in Dark mode.
          final frames = find.byWidgetPredicate((widget) {
            if (widget is! Container) return false;
            final decoration = widget.decoration;
            return decoration is BoxDecoration &&
                decoration.color == const Color(0xFFF4F0E8);
          });
          expect(frames, findsNWidgets(QuietJournalAsset.values.length));
        }
      }
    },
  );

  testWidgets(
    'ScheduleAgendaCard keeps time labels single-line without wrapping at 320dp and 2.0x text',
    (tester) async {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    child: ScheduleAgendaCard(
                      title: 'Morning planning review',
                      timeLabel: '08:30 AM',
                      categoryLabel: 'EVENT',
                      categoryColor: const Color(0xFF26594A),
                      icon: Icons.event_outlined,
                      iconColor: const Color(0xFF26594A),
                      iconBackgroundColor: const Color(0xFFE3ECE7),
                      metadataText: 'Conference room B',
                      onTap: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final timeWidget = tester.widget<Text>(find.text('08:30 AM'));
        expect(timeWidget.maxLines, 1);
        expect(timeWidget.softWrap, isFalse);
        expect(timeWidget.overflow, TextOverflow.ellipsis);
        final timeRect = tester.getRect(find.text('08:30 AM'));
        final titleRect = tester.getRect(find.text('Morning planning review'));
        if (scale >= 1.5) {
          // Stacks vertically above the title at large text scales.
          expect(timeRect.bottom, lessThanOrEqualTo(titleRect.top + 1));
        } else {
          expect(timeRect.right, lessThanOrEqualTo(titleRect.left));
        }
      }
    },
  );

  testWidgets(
    'NoteHavenBottomNavigation shows all 4 labels with zero NavigationRail at 320dp 2.0x',
    (tester) async {
      AppTab selected = AppTab.notes;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                bottomNavigationBar: NoteHavenBottomNavigation(
                  selectedTab: selected,
                  onSelected: (tab) => setState(() => selected = tab),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(NavigationRail), findsNothing);
      for (final tab in AppTab.values) {
        expect(find.text(tab.label), findsOneWidget);
        expect(find.byKey(ValueKey('shell-nav-${tab.index}')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('shell-nav-2')));
      await tester.pump();
      expect(selected, AppTab.tasks);
    },
  );

  testWidgets(
    'RadialQuickCreate uses 1-tap primary action when enabled and long-press expands menu',
    (tester) async {
      var primaryCalls = 0;
      var expanded = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: RadialQuickCreate(
                    expanded: expanded,
                    directPrimaryOnTap: true,
                    primaryLabel: 'New note',
                    primaryIcon: Icons.edit_outlined,
                    onPrimary: () async => primaryCalls++,
                    onExpandedChanged: (v) => setState(() => expanded = v),
                    onCreateNote: () async {},
                    onCreateTask: () async {},
                    onCreateEvent: () async {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('quick-create-fab')));
      await tester.pump();
      expect(primaryCalls, 1);
      expect(expanded, isFalse);

      await tester.longPress(find.byKey(const ValueKey('quick-create-fab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(expanded, isTrue);
      expect(find.byKey(const ValueKey('quick-create-note')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick-create-task')), findsOneWidget);
      expect(find.byKey(const ValueKey('quick-create-schedule')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
