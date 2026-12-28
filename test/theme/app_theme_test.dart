import 'package:notehaven/core/themes/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppTheme — Quiet Journal V1 Design Tokens & Fallbacks', () {
    test('Light theme defaults to Warm Linen surface and Botanical Ink primary', () {
      final theme = AppTheme.light();

      // Surface tokens
      expect(theme.colorScheme.surface, const Color(0xFFFAF8F4));
      expect(theme.colorScheme.surfaceDim, const Color(0xFFEAE4DA));
      expect(theme.colorScheme.surfaceBright, const Color(0xFFFDFCF9));
      expect(theme.colorScheme.surfaceContainerLowest, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.surfaceContainerLow, const Color(0xFFF4F0E8));
      expect(theme.colorScheme.surfaceContainer, const Color(0xFFEEE9DF));
      expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFFE7E1D5));
      expect(theme.colorScheme.surfaceContainerHighest, const Color(0xFFDFD8CA));

      // Text tokens
      expect(theme.colorScheme.onSurface, const Color(0xFF1C1B18));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF4F4C44));

      // Brand accent tokens
      expect(theme.colorScheme.primary, const Color(0xFF26594A));
      expect(theme.colorScheme.onPrimary, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.primaryContainer, const Color(0xFFCFE9DF));
      expect(theme.colorScheme.onPrimaryContainer, const Color(0xFF0D352A));
      expect(theme.colorScheme.tertiary, const Color(0xFF8F4E29));

      // Outline tokens
      expect(theme.colorScheme.outline, const Color(0xFF767166));
      expect(theme.colorScheme.outlineVariant, const Color(0xFFCFC8BA));

      // Unified component shapes
      expect(
        theme.bottomSheetTheme.shape,
        const RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius),
      );
      expect(
        theme.cardTheme.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      );
      expect(
        theme.dialogTheme.shape,
        const RoundedRectangleBorder(borderRadius: AppRadii.dialogRadius),
      );

      // QuietJournalTokens extension registered
      final tokens = theme.extension<QuietJournalTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.warmPaperSurface, const Color(0xFFFAF8F4));
      expect(tokens.cardBorderWidth, 1.0);
      expect(tokens.cardRadiusList, AppRadii.lg);
      expect(tokens.cardRadiusGrid, AppRadii.lg);
      expect(tokens.bottomSheetRadius, AppRadii.sheet);

      // NoteHavenSemanticColors extension registered
      final semantics = theme.extension<NoteHavenSemanticColors>();
      expect(semantics, isNotNull);
      expect(semantics!.success, const Color(0xFF2C6639));
      expect(semantics.warning, const Color(0xFF8A5300));
      expect(semantics.info, const Color(0xFF28587A));
      expect(semantics.vault, const Color(0xFF3B4A78));
      expect(semantics.archivalPaperTints, hasLength(5));
    });

    test('Dark theme defaults to Warm Charcoal surface and Botanical Mint primary', () {
      final theme = AppTheme.dark();

      // Surface tokens
      expect(theme.colorScheme.surface, const Color(0xFF141311));
      expect(theme.colorScheme.surfaceDim, const Color(0xFF11100E));
      expect(theme.colorScheme.surfaceBright, const Color(0xFF36332D));
      expect(theme.colorScheme.surfaceContainerLowest, const Color(0xFF0E0D0B));
      expect(theme.colorScheme.surfaceContainerLow, const Color(0xFF1C1A17));
      expect(theme.colorScheme.surfaceContainer, const Color(0xFF22201C));
      expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFF2C2924));
      expect(theme.colorScheme.surfaceContainerHighest, const Color(0xFF37342E));

      // Text tokens
      expect(theme.colorScheme.onSurface, const Color(0xFFEDE8E0));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFFBDB6AA));

      // Brand accent tokens
      expect(theme.colorScheme.primary, const Color(0xFF8EC9B5));
      expect(theme.colorScheme.onPrimary, const Color(0xFF0A3328));
      expect(theme.colorScheme.primaryContainer, const Color(0xFF1C493C));
      expect(theme.colorScheme.onPrimaryContainer, const Color(0xFFD6EFE5));
      expect(theme.colorScheme.tertiary, const Color(0xFFE8AA84));

      // Extensions registered
      final tokens = theme.extension<QuietJournalTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.warmPaperSurface, const Color(0xFF141311));
      expect(tokens.cardBorderWidth, 1.0);

      final semantics = theme.extension<NoteHavenSemanticColors>();
      expect(semantics, isNotNull);
      expect(semantics!.vault, const Color(0xFFABB9EA));
      expect(semantics.vaultContainer, const Color(0xFF2B375E));
    });

    test('High-contrast Light and Dark themes enforce AAA ink and 1.5dp borders', () {
      final hcLight = AppTheme.highContrastLight();
      expect(hcLight.colorScheme.surface, const Color(0xFFFDFBF7));
      expect(hcLight.colorScheme.onSurface, const Color(0xFF000000));
      expect(hcLight.colorScheme.primary, const Color(0xFF144235));
      expect(hcLight.colorScheme.outline, const Color(0xFF4F4B42));
      expect(hcLight.extension<QuietJournalTokens>()!.cardBorderWidth, 1.5);
      expect(
        hcLight.extension<QuietJournalTokens>()!.cardBorderColor,
        const Color(0xFF4F4B42),
      );

      final hcDark = AppTheme.highContrastDark();
      expect(hcDark.colorScheme.surface, const Color(0xFF0A0A09));
      expect(hcDark.colorScheme.onSurface, const Color(0xFFFFFFFF));
      expect(hcDark.colorScheme.primary, const Color(0xFFB0E3D1));
      expect(hcDark.colorScheme.outline, const Color(0xFFB5AFA3));
      expect(hcDark.extension<QuietJournalTokens>()!.cardBorderWidth, 1.5);
      expect(
        hcDark.extension<QuietJournalTokens>()!.cardBorderColor,
        const Color(0xFFB5AFA3),
      );
    });

    test('Dynamic Color (Material You) palette is preserved when provided', () {
      const dynamicScheme = ColorScheme.light(
        primary: Color(0xFF123456),
        surface: Color(0xFFFAFAFA),
      );

      final theme = AppTheme.light(colorScheme: dynamicScheme);
      expect(theme.colorScheme.primary, const Color(0xFF123456));
      expect(theme.colorScheme.surface, const Color(0xFFFAFAFA));
      expect(theme.extension<NoteHavenSemanticColors>(), isNotNull);
    });

    test('Offline typography families apply cleanly without runtime fetches', () {
      final defaultTheme = AppTheme.light();
      expect(defaultTheme.textTheme.bodyMedium?.fontFamily, AppTypography.uiSans);
      expect(defaultTheme.textTheme.bodyLarge?.height, closeTo(1.60, 0.001));

      final robotoTheme = AppTheme.light(fontFamily: 'Roboto');
      expect(robotoTheme.textTheme.bodyMedium?.fontFamily, 'Roboto');

      final serifTheme = AppTheme.light(fontFamily: AppTypography.editorialSerif);
      expect(
        serifTheme.textTheme.bodyMedium?.fontFamily,
        AppTypography.editorialSerif,
      );

      // Legacy saved Google Fonts names resolve cleanly offline
      final legacySerif = AppTheme.light(fontFamily: 'Merriweather');
      expect(
        legacySerif.textTheme.bodyMedium?.fontFamily,
        AppTypography.editorialSerif,
      );
      final legacySans = AppTheme.light(fontFamily: 'Open Sans');
      expect(
        legacySans.textTheme.bodyMedium?.fontFamily,
        AppTypography.uiSans,
      );
    });

    test('Quiet Journal semantic text pairs meet WCAG AA contrast', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final scheme = theme.colorScheme;
        expect(_contrast(scheme.onSurface, scheme.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onSurfaceVariant, scheme.surface), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onPrimary, scheme.primary), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onPrimaryContainer, scheme.primaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onSecondary, scheme.secondary), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onSecondaryContainer, scheme.secondaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onTertiary, scheme.tertiary), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onTertiaryContainer, scheme.tertiaryContainer), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onError, scheme.error), greaterThanOrEqualTo(4.5));
        expect(_contrast(scheme.onErrorContainer, scheme.errorContainer), greaterThanOrEqualTo(4.5));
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

    test('QuietJournalTokens and NoteHavenSemanticColors copyWith and lerp operate correctly', () {
      final tokensA = AppTheme.light().extension<QuietJournalTokens>()!;
      final tokensB = AppTheme.highContrastDark().extension<QuietJournalTokens>()!;

      final lerped = tokensA.lerp(tokensB, 0.5);
      expect(lerped.cardRadiusList, AppRadii.lg);
      expect(lerped.cardBorderWidth, closeTo(1.25, 0.001));

      final copied = tokensA.copyWith(cardRadiusList: 18.0, cardBorderWidth: 1.5);
      expect(copied.cardRadiusList, 18.0);
      expect(copied.cardBorderWidth, 1.5);

      final semA = NoteHavenSemanticColors.light();
      final semB = NoteHavenSemanticColors.dark();
      final semLerped = semA.lerp(semB, 0.5);
      expect(semLerped.vault, isNot(semA.vault));
      final semCopied = semA.copyWith(success: const Color(0xFF112233));
      expect(semCopied.success, const Color(0xFF112233));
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
