import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notehaven/core/themes/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double contrast(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  group('Quiet Journal V1 — WCAG 2.2 AA/AAA Contrast Matrix', () {
    test('Core Light and Dark M3 color pairs pass WCAG AA (>= 4.5:1 text, >= 3.0:1 UI)', () {
      for (final entry in [
        ('Light', AppTheme.light()),
        ('Dark', AppTheme.dark()),
      ]) {
        final label = entry.$1;
        final scheme = entry.$2.colorScheme;

        expect(
          contrast(scheme.onSurface, scheme.surface),
          greaterThanOrEqualTo(12.0),
          reason: '$label onSurface/surface must exceed AAA',
        );
        expect(
          contrast(scheme.onSurface, scheme.surfaceContainerLowest),
          greaterThanOrEqualTo(12.0),
          reason: '$label onSurface/surfaceContainerLowest',
        );
        expect(
          contrast(scheme.onSurface, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(10.0),
          reason: '$label onSurface/surfaceContainerLow',
        );
        expect(
          contrast(scheme.onSurfaceVariant, scheme.surface),
          greaterThanOrEqualTo(7.0),
          reason: '$label onSurfaceVariant/surface must meet AAA',
        );
        expect(
          contrast(scheme.onSurfaceVariant, scheme.surfaceContainer),
          greaterThanOrEqualTo(6.0),
          reason: '$label onSurfaceVariant/surfaceContainer',
        );
        expect(
          contrast(scheme.outline, scheme.surface),
          greaterThanOrEqualTo(4.5),
          reason: '$label outline/surface must exceed 3:1 UI floor',
        );
        expect(
          contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(7.0),
          reason: '$label onPrimary/primary',
        );
        expect(
          contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(7.0),
          reason: '$label onPrimaryContainer/primaryContainer',
        );
        expect(
          contrast(scheme.onSecondary, scheme.secondary),
          greaterThanOrEqualTo(6.0),
          reason: '$label onSecondary/secondary',
        );
        expect(
          contrast(scheme.onSecondaryContainer, scheme.secondaryContainer),
          greaterThanOrEqualTo(7.0),
          reason: '$label onSecondaryContainer/secondaryContainer',
        );
        expect(
          contrast(scheme.onTertiary, scheme.tertiary),
          greaterThanOrEqualTo(6.0),
          reason: '$label onTertiary/tertiary',
        );
        expect(
          contrast(scheme.onTertiaryContainer, scheme.tertiaryContainer),
          greaterThanOrEqualTo(7.0),
          reason: '$label onTertiaryContainer/tertiaryContainer',
        );
        expect(
          contrast(scheme.onError, scheme.error),
          greaterThanOrEqualTo(5.5),
          reason: '$label onError/error',
        );
        expect(
          contrast(scheme.onErrorContainer, scheme.errorContainer),
          greaterThanOrEqualTo(7.0),
          reason: '$label onErrorContainer/errorContainer',
        );
        expect(
          contrast(scheme.onInverseSurface, scheme.inverseSurface),
          greaterThanOrEqualTo(10.0),
          reason: '$label onInverseSurface/inverseSurface',
        );
      }
    });

    test('NoteHavenSemanticColors (success, warning, info, vault, paper tints) pass WCAG AA', () {
      for (final entry in [
        ('Light', AppTheme.light()),
        ('Dark', AppTheme.dark()),
      ]) {
        final label = entry.$1;
        final theme = entry.$2;
        final scheme = theme.colorScheme;
        final sem = theme.extension<NoteHavenSemanticColors>()!;

        expect(contrast(sem.onSuccess, sem.success), greaterThanOrEqualTo(6.0), reason: '$label success');
        expect(contrast(sem.onSuccessContainer, sem.successContainer), greaterThanOrEqualTo(7.0), reason: '$label successContainer');
        expect(contrast(sem.onWarning, sem.warning), greaterThanOrEqualTo(6.0), reason: '$label warning');
        expect(contrast(sem.onWarningContainer, sem.warningContainer), greaterThanOrEqualTo(7.0), reason: '$label warningContainer');
        expect(contrast(sem.onInfo, sem.info), greaterThanOrEqualTo(6.0), reason: '$label info');
        expect(contrast(sem.onInfoContainer, sem.infoContainer), greaterThanOrEqualTo(7.0), reason: '$label infoContainer');
        expect(contrast(sem.onVault, sem.vault), greaterThanOrEqualTo(7.0), reason: '$label vault');
        expect(contrast(sem.onVaultContainer, sem.vaultContainer), greaterThanOrEqualTo(7.0), reason: '$label vaultContainer');

        for (final tint in sem.archivalPaperTints) {
          expect(
            contrast(scheme.onSurface, tint),
            greaterThanOrEqualTo(10.0),
            reason: '$label archival paper tint $tint vs onSurface',
          );
          expect(
            contrast(scheme.onSurfaceVariant, tint),
            greaterThanOrEqualTo(5.5),
            reason: '$label archival paper tint $tint vs onSurfaceVariant',
          );
        }
      }
    });

    test('High-contrast Light and Dark themes exceed WCAG AAA targets', () {
      final hcLight = AppTheme.highContrastLight();
      expect(
        contrast(hcLight.colorScheme.onSurface, hcLight.colorScheme.surface),
        greaterThanOrEqualTo(20.0),
      );
      expect(
        contrast(hcLight.colorScheme.primary, hcLight.colorScheme.surface),
        greaterThanOrEqualTo(10.5),
      );
      expect(
        contrast(hcLight.colorScheme.outline, hcLight.colorScheme.surface),
        greaterThanOrEqualTo(8.0),
      );

      final hcDark = AppTheme.highContrastDark();
      expect(
        contrast(hcDark.colorScheme.onSurface, hcDark.colorScheme.surface),
        greaterThanOrEqualTo(19.5),
      );
      expect(
        contrast(hcDark.colorScheme.primary, hcDark.colorScheme.surface),
        greaterThanOrEqualTo(13.5),
      );
      expect(
        contrast(hcDark.colorScheme.outline, hcDark.colorScheme.surface),
        greaterThanOrEqualTo(8.5),
      );
    });

    testWidgets('AppMotion respects MediaQuery.disableAnimationsOf', (tester) async {
      late Duration reduced;
      late Duration normal;
      AnimationStyle? reducedStyle;
      AnimationStyle? normalStyle;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.effective(context, AppMotion.medium);
              reducedStyle = AppMotion.reducedMotionOverride(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, Duration.zero);
      expect(reducedStyle, AnimationStyle.noAnimation);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              normal = AppMotion.effective(context, AppMotion.medium);
              normalStyle = AppMotion.reducedMotionOverride(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(normal, AppMotion.medium);
      expect(normalStyle, isNull);
    });
  });
}
