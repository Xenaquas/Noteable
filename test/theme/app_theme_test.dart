import 'package:digital_memory/core/themes/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppTheme — Quiet Journal Design Tokens & Fallbacks', () {
    test('Light theme defaults to Quiet Journal warm alabaster and pine teal', () {
      final theme = AppTheme.light();

      // Surface tokens
      expect(theme.colorScheme.surface, const Color(0xFFF7F6F2));
      expect(theme.colorScheme.surfaceContainerLow, const Color(0xFFF5F2EB));
      expect(theme.colorScheme.surfaceContainer, const Color(0xFFEFECE5));
      expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFFE9E6DF));
      expect(theme.colorScheme.surfaceContainerHighest, const Color(0xFFE3DFD8));

      // Text tokens
      expect(theme.colorScheme.onSurface, const Color(0xFF202A28));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF524C46));

      // Brand accent tokens
      expect(theme.colorScheme.primary, const Color(0xFF276863));
      expect(theme.colorScheme.onPrimary, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.primaryContainer, const Color(0xFFD5E8E4));
      expect(theme.colorScheme.onPrimaryContainer, const Color(0xFF04201F));

      // Outline tokens
      expect(theme.colorScheme.outlineVariant, const Color(0xFFD8D2C9));

      // Unified component shapes
      expect(
        theme.bottomSheetTheme.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        ),
      );
      expect(
        theme.cardTheme.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      );
      expect(
        theme.dialogTheme.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.xl)),
      );

      // QuietJournalTokens extension registered
      final tokens = theme.extension<QuietJournalTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.warmPaperSurface, const Color(0xFFF7F6F2));
      expect(tokens.cardRadiusList, AppRadii.lg);
      expect(tokens.cardRadiusGrid, AppRadii.xl);
      expect(tokens.bottomSheetRadius, AppRadii.sheet);
    });

    test('Dark theme defaults to Quiet Journal carbon obsidian and sage accent', () {
      final theme = AppTheme.dark();

      // Surface tokens
      expect(theme.colorScheme.surface, const Color(0xFF191C1B));
      expect(theme.colorScheme.surfaceContainerLow, const Color(0xFF1F2221));
      expect(theme.colorScheme.surfaceContainer, const Color(0xFF252827));
      expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFF2B2E2D));
      expect(theme.colorScheme.surfaceContainerHighest, const Color(0xFF363938));

      // Text tokens
      expect(theme.colorScheme.onSurface, const Color(0xFFE8E4DE));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFFA8A39C));

      // Brand accent tokens
      expect(theme.colorScheme.primary, const Color(0xFF95D4CE));
      expect(theme.colorScheme.onPrimary, const Color(0xFF003737));
      expect(theme.colorScheme.primaryContainer, const Color(0xFF164E4E));
      expect(theme.colorScheme.onPrimaryContainer, const Color(0xFFB0EFE9));

      // Extension registered
      final tokens = theme.extension<QuietJournalTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.warmPaperSurface, const Color(0xFF191C1B));
    });

    test('Dynamic Color (Material You) palette is preserved when provided', () {
      const dynamicScheme = ColorScheme.light(
        primary: Color(0xFF123456),
        surface: Color(0xFFFAFAFA),
      );

      final theme = AppTheme.light(colorScheme: dynamicScheme);
      expect(theme.colorScheme.primary, const Color(0xFF123456));
      expect(theme.colorScheme.surface, const Color(0xFFFAFAFA));
    });

    test('Selected built-in font is applied to the rendered body text theme', () {
      final theme = AppTheme.light(fontFamily: 'Roboto');
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Roboto');
    });

    test('Quiet Journal semantic text pairs meet WCAG AA contrast', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final scheme = theme.colorScheme;
        expect(_contrast(scheme.onSurface, scheme.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onSurfaceVariant, scheme.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onPrimary, scheme.primary), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onPrimaryContainer, scheme.primaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onError, scheme.error), greaterThanOrEqualTo(4.5));
      }
    });

    test('User appearance customizations (canvas, highlight, font) overlay cleanly', () {
      const customHighlight = Color(0xFFFF5722);
      const customCanvas = Color(0xFFFFF8E1);
      const customText = Color(0xFF212121);

      final theme = AppTheme.light(
        highlightColor: customHighlight,
        canvasColor: customCanvas,
        textColor: customText,
        fontSizeScale: 1.25,
      );

      expect(theme.scaffoldBackgroundColor, customCanvas);
      expect(
        theme.colorScheme.primary,
        ColorScheme.fromSeed(seedColor: customHighlight).primary,
      );
      // Font size scaled
      expect(theme.textTheme.bodyMedium?.fontSize, closeTo(14.0 * 1.25, 0.01));
    });

    test('QuietJournalTokens copyWith and lerp operate correctly', () {
      final tokensA = AppTheme.light().extension<QuietJournalTokens>()!;
      final tokensB = AppTheme.dark().extension<QuietJournalTokens>()!;

      final lerped = tokensA.lerp(tokensB, 0.5);
      expect(lerped.cardRadiusList, AppRadii.lg);

      final copied = tokensA.copyWith(cardRadiusList: 18.0);
      expect(copied.cardRadiusList, 18.0);
      expect(copied.cardRadiusGrid, AppRadii.xl);
    });
  });
}

double _contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
