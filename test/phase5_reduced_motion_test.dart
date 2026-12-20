import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:digital_memory/presentation/widgets/motion_aware_pickers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Material sheets and dialogs skip transitions when motion is disabled',
    (tester) async {
      final observer = _RouteCaptureObserver();

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      sheetAnimationStyle: AppMotion.reducedMotionOverride(
                        context,
                      ),
                      builder: (sheetContext) => TextButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Close sheet'),
                      ),
                    ),
                    child: const Text('Open sheet'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      animationStyle: AppMotion.reducedMotionOverride(context),
                      builder: (dialogContext) => AlertDialog(
                        content: const Text('Dialog body'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Close dialog'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Open dialog'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pump();
      final sheetRoute = observer.lastPushedRoute! as TransitionRoute<dynamic>;
      expect(sheetRoute, isA<ModalBottomSheetRoute<void>>());
      expect(sheetRoute.transitionDuration, Duration.zero);
      await tester.tap(find.text('Close sheet'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open dialog'));
      await tester.pump();
      final dialogRoute = observer.lastPushedRoute! as TransitionRoute<dynamic>;
      expect(dialogRoute, isA<DialogRoute<void>>());
      expect(dialogRoute.transitionDuration, Duration.zero);
      expect(find.text('Dialog body'), findsOneWidget);
    },
  );

  testWidgets(
    'Material page transitions are immediate when motion is disabled',
    (tester) async {
      const destinationKey = ValueKey('destination-page');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const Material(
                      child: SizedBox.expand(key: destinationKey),
                    ),
                  ),
                ),
                child: const Text('Open destination'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open destination'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final earlyBounds = tester.getRect(find.byKey(destinationKey));
      await tester.pump(const Duration(milliseconds: 320));

      expect(tester.getRect(find.byKey(destinationKey)), earlyBounds);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('overlay override disables motion only when requested', (
    tester,
  ) async {
    late AnimationStyle? reduced;
    late AnimationStyle? standard;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.reducedMotionOverride(context);
              return child!;
            },
          ),
        ),
        home: const SizedBox.shrink(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            standard = AppMotion.reducedMotionOverride(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(standard, isNull);
    expect(reduced?.duration, Duration.zero);
    expect(reduced?.reverseDuration, Duration.zero);
  });

  testWidgets('date and time pickers remain available with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => showMotionAwareDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 11, 5),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  ),
                  child: const Text('Pick date'),
                ),
                TextButton(
                  onPressed: () => showMotionAwareTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 9, minute: 30),
                  ),
                  child: const Text('Pick time'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pick date'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pick time'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
  });
}

class _RouteCaptureObserver extends NavigatorObserver {
  Route<dynamic>? lastPushedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushedRoute = route;
    super.didPush(route, previousRoute);
  }
}
