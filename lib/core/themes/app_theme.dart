import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';

export '../constants/app_tokens.dart';

/// NoteHaven Quiet Journal V1 Canonical Theme (`docs/DESIGN_SYSTEM.md`).
///
/// Palette precedence:
/// 1. Explicit user custom accent (`highlightColor != null`)
/// 2. Opt-in Android 12+ Material You (`colorScheme != null`)
/// 3. Quiet Journal default — Warm Linen & Botanical Forest Ink
///
/// High-contrast variants (`highContrast: true` or `highContrastLight`/`Dark`)
/// thicken card borders to `1.5dp outline` and enforce WCAG AAA contrast.
class AppTheme {
  /// NoteHaven Botanical Forest Ink primary brand seed (`DESIGN_SYSTEM.md` §3.1).
  static const Color botanicalInkSeed = Color(0xFF26594A);

  /// Backward-compatible alias for [botanicalInkSeed].
  static const Color pineTealSeed = botanicalInkSeed;

  static ThemeData light({
    String fontFamily = AppTypography.uiSans,
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
    bool highContrast = false,
  }) {
    final scheme = _resolveAppearance(
      _buildScheme(
        brightness: Brightness.light,
        baseScheme: colorScheme,
        highlightColor: highlightColor,
        highContrast: highContrast,
      ),
      canvasColor,
      textColor,
    );
    final surface = scheme.surface;
    final resolvedFamily = AppTypography.resolveFontFamily(fontFamily);

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: resolvedFamily,
      fontFamilyFallback: AppTypography.fallbacksFor(resolvedFamily),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: [
        QuietJournalTokens.fromScheme(scheme, highContrast: highContrast),
        NoteHavenSemanticColors.light(),
      ],
    );

    return _applyCustomizations(base, resolvedFamily, fontSizeScale, surface);
  }

  static ThemeData dark({
    String fontFamily = AppTypography.uiSans,
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
    bool highContrast = false,
  }) {
    final scheme = _resolveAppearance(
      _buildScheme(
        brightness: Brightness.dark,
        baseScheme: colorScheme,
        highlightColor: highlightColor,
        highContrast: highContrast,
      ),
      canvasColor,
      textColor,
    );
    final surface = scheme.surface;
    final resolvedFamily = AppTypography.resolveFontFamily(fontFamily);

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: resolvedFamily,
      fontFamilyFallback: AppTypography.fallbacksFor(resolvedFamily),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: [
        QuietJournalTokens.fromScheme(scheme, highContrast: highContrast),
        NoteHavenSemanticColors.dark(),
      ],
    );

    return _applyCustomizations(base, resolvedFamily, fontSizeScale, surface);
  }

  /// High-contrast Light theme (`DESIGN_SYSTEM.md` §2.4).
  static ThemeData highContrastLight({
    String fontFamily = AppTypography.uiSans,
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) => light(
    fontFamily: fontFamily,
    fontSizeScale: fontSizeScale,
    canvasColor: canvasColor,
    textColor: textColor,
    highlightColor: highlightColor,
    colorScheme: colorScheme,
    highContrast: true,
  );

  /// High-contrast Dark theme (`DESIGN_SYSTEM.md` §2.4).
  static ThemeData highContrastDark({
    String fontFamily = AppTypography.uiSans,
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) => dark(
    fontFamily: fontFamily,
    fontSizeScale: fontSizeScale,
    canvasColor: canvasColor,
    textColor: textColor,
    highlightColor: highlightColor,
    colorScheme: colorScheme,
    highContrast: true,
  );

  static ThemeData _applyCustomizations(
    ThemeData base,
    String fontFamily,
    double fontSizeScale,
    Color surface,
  ) {
    final familyTheme = _fontTheme(
      base.typography.englishLike.merge(base.textTheme),
      fontFamily,
    );
    final textTheme = familyTheme
        .copyWith(
          bodyLarge: familyTheme.bodyLarge?.copyWith(height: 1.60),
          bodyMedium: familyTheme.bodyMedium?.copyWith(height: 1.50),
        )
        .apply(fontSizeFactor: fontSizeScale);
    final effectiveOnSurface = base.colorScheme.onSurface;

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: _fontTheme(
        base.typography.englishLike.merge(base.primaryTextTheme),
        fontFamily,
      ).apply(fontSizeFactor: fontSizeScale),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: surface,
        foregroundColor: effectiveOnSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: effectiveOnSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
      drawerTheme: base.drawerTheme.copyWith(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: base.colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTopRadius,
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: base.colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.dialogRadius,
        ),
      ),
      cardTheme: base.cardTheme.copyWith(
        elevation: 0,
        color: base.colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        elevation: 2,
        backgroundColor: base.colorScheme.primaryContainer,
        foregroundColor: base.colorScheme.onPrimaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      tabBarTheme: base.tabBarTheme.copyWith(
        splashBorderRadius: AppRadii.fullRadius,
        labelColor: base.colorScheme.primary,
        unselectedLabelColor: base.colorScheme.onSurfaceVariant,
        indicatorColor: base.colorScheme.primary,
        dividerColor: Colors.transparent,
      ),
      pageTransitionsTheme: _quietJournalPageTransitionsTheme,
      dividerTheme: base.dividerTheme.copyWith(
        color: base.colorScheme.outlineVariant.withValues(alpha: 0.6),
        thickness: 1,
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        backgroundColor: base.colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: base.colorScheme.onInverseSurface,
        ),
        actionTextColor: base.colorScheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: effectiveOnSurface.withValues(alpha: 0.9),
        textColor: effectiveOnSurface,
      ),
      iconTheme: base.iconTheme.copyWith(color: effectiveOnSurface),
      popupMenuTheme: base.popupMenuTheme.copyWith(
        color: base.colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium?.copyWith(color: effectiveOnSurface),
      ),
    );
  }

  static ColorScheme _buildScheme({
    required Brightness brightness,
    ColorScheme? baseScheme,
    Color? highlightColor,
    bool highContrast = false,
  }) {
    // 1. Explicit user-selected accent
    if (highlightColor != null) {
      final userScheme = ColorScheme.fromSeed(
        seedColor: highlightColor,
        brightness: brightness,
      );
      return highContrast ? _applyHighContrast(userScheme) : userScheme;
    }

    // 2. Platform dynamic palette (opt-in Material You on Android 12+)
    if (baseScheme != null) {
      return highContrast ? _applyHighContrast(baseScheme) : baseScheme;
    }

    // 3. Quiet Journal V1 Canonical palette (Warm Linen & Botanical Forest Ink)
    final seed = ColorScheme.fromSeed(
      seedColor: botanicalInkSeed,
      brightness: brightness,
    );

    final ColorScheme quietJournal;
    if (brightness == Brightness.light) {
      quietJournal = seed.copyWith(
        surface: const Color(0xFFFAF8F4),
        surfaceDim: const Color(0xFFEAE4DA),
        surfaceBright: const Color(0xFFFDFCF9),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF4F0E8),
        surfaceContainer: const Color(0xFFEEE9DF),
        surfaceContainerHigh: const Color(0xFFE7E1D5),
        surfaceContainerHighest: const Color(0xFFDFD8CA),
        onSurface: const Color(0xFF1C1B18),
        onSurfaceVariant: const Color(0xFF4F4C44),
        outline: const Color(0xFF767166),
        outlineVariant: const Color(0xFFCFC8BA),
        primary: botanicalInkSeed,
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFCFE9DF),
        onPrimaryContainer: const Color(0xFF0D352A),
        secondary: const Color(0xFF4D5E57),
        onSecondary: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFD9E5DF),
        onSecondaryContainer: const Color(0xFF1F2E28),
        tertiary: const Color(0xFF8F4E29),
        onTertiary: const Color(0xFFFFFFFF),
        tertiaryContainer: const Color(0xFFF9DFCE),
        onTertiaryContainer: const Color(0xFF381B09),
        error: const Color(0xFFAC3232),
        onError: const Color(0xFFFFFFFF),
        errorContainer: const Color(0xFFFADCD9),
        onErrorContainer: const Color(0xFF410E0B),
        inverseSurface: const Color(0xFF2E2C28),
        onInverseSurface: const Color(0xFFF5F1EA),
        inversePrimary: const Color(0xFF8EC9B5),
        scrim: const Color(0xFF000000),
        shadow: const Color(0xFF000000),
      );
    } else {
      quietJournal = seed.copyWith(
        surface: const Color(0xFF141311),
        surfaceDim: const Color(0xFF11100E),
        surfaceBright: const Color(0xFF36332D),
        surfaceContainerLowest: const Color(0xFF0E0D0B),
        surfaceContainerLow: const Color(0xFF1C1A17),
        surfaceContainer: const Color(0xFF22201C),
        surfaceContainerHigh: const Color(0xFF2C2924),
        surfaceContainerHighest: const Color(0xFF37342E),
        onSurface: const Color(0xFFEDE8E0),
        onSurfaceVariant: const Color(0xFFBDB6AA),
        outline: const Color(0xFF8E877B),
        outlineVariant: const Color(0xFF45413A),
        primary: const Color(0xFF8EC9B5),
        onPrimary: const Color(0xFF0A3328),
        primaryContainer: const Color(0xFF1C493C),
        onPrimaryContainer: const Color(0xFFD6EFE5),
        secondary: const Color(0xFFB6C7BF),
        onSecondary: const Color(0xFF22312B),
        secondaryContainer: const Color(0xFF364640),
        onSecondaryContainer: const Color(0xFFDCE8E2),
        tertiary: const Color(0xFFE8AA84),
        onTertiary: const Color(0xFF462009),
        tertiaryContainer: const Color(0xFF633214),
        onTertiaryContainer: const Color(0xFFFCE3D2),
        error: const Color(0xFFF29B96),
        onError: const Color(0xFF561111),
        errorContainer: const Color(0xFF74201E),
        onErrorContainer: const Color(0xFFFCE0DD),
        inverseSurface: const Color(0xFFEAE5DC),
        onInverseSurface: const Color(0xFF23211E),
        inversePrimary: botanicalInkSeed,
        scrim: const Color(0xFF000000),
        shadow: const Color(0xFF000000),
      );
    }

    return highContrast ? _applyHighContrast(quietJournal) : quietJournal;
  }

  /// High-contrast overrides (`DESIGN_SYSTEM.md` §2.4).
  static ColorScheme _applyHighContrast(ColorScheme scheme) {
    if (scheme.brightness == Brightness.light) {
      return scheme.copyWith(
        surface: const Color(0xFFFDFBF7),
        onSurface: const Color(0xFF000000),
        onSurfaceVariant: const Color(0xFF2E2C28),
        primary: const Color(0xFF144235),
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFB8DDD0),
        onPrimaryContainer: const Color(0xFF06211A),
        outline: const Color(0xFF4F4B42),
        outlineVariant: const Color(0xFF767166),
      );
    }
    return scheme.copyWith(
      surface: const Color(0xFF0A0A09),
      onSurface: const Color(0xFFFFFFFF),
      onSurfaceVariant: const Color(0xFFDED9CE),
      primary: const Color(0xFFB0E3D1),
      onPrimary: const Color(0xFF042119),
      primaryContainer: const Color(0xFF245B4B),
      onPrimaryContainer: const Color(0xFFFFFFFF),
      outline: const Color(0xFFB5AFA3),
      outlineVariant: const Color(0xFF8E877B),
    );
  }

  /// Offline-only font theme application (zero runtime network fetches).
  static TextTheme _fontTheme(TextTheme textTheme, String family) {
    final resolved = AppTypography.resolveFontFamily(family);
    return textTheme.apply(
      fontFamily: resolved,
      fontFamilyFallback: AppTypography.fallbacksFor(resolved),
    );
  }

  /// Resolve display safety without rewriting any stored user selection.
  static ColorScheme _resolveAppearance(
    ColorScheme scheme,
    Color? canvas,
    Color? text,
  ) {
    if (canvas != null &&
        canvas.a == 1 &&
        ThemeData.estimateBrightnessForColor(canvas) == scheme.brightness &&
        _contrast(canvas, scheme.onSurface) >= 4.5 &&
        _contrast(canvas, scheme.onSurfaceVariant) >= 4.5) {
      scheme = scheme.copyWith(surface: canvas);
    }
    final surfaces = [
      scheme.surface,
      scheme.surfaceContainerLowest,
      scheme.surfaceContainerLow,
      scheme.surfaceContainer,
      scheme.surfaceContainerHigh,
      scheme.surfaceContainerHighest,
    ];
    if (text != null &&
        text.a == 1 &&
        surfaces.every((surface) => _contrast(surface, text) >= 4.5)) {
      scheme = scheme.copyWith(onSurface: text);
    }
    return scheme;
  }

  static double _contrast(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    return first > second
        ? (first + 0.05) / (second + 0.05)
        : (second + 0.05) / (first + 0.05);
  }
}

final PageTransitionsTheme _quietJournalPageTransitionsTheme =
    _createReducedMotionPageTransitionsTheme(ThemeData().pageTransitionsTheme);

PageTransitionsTheme _createReducedMotionPageTransitionsTheme(
  PageTransitionsTheme defaults,
) {
  return PageTransitionsTheme(
    builders: {
      for (final platform in TargetPlatform.values)
        platform: _ReducedMotionPageTransitionsBuilder(
          defaults.builders[platform] ?? const ZoomPageTransitionsBuilder(),
        ),
    },
  );
}

class _ReducedMotionPageTransitionsBuilder extends PageTransitionsBuilder {
  const _ReducedMotionPageTransitionsBuilder(this.delegate);

  final PageTransitionsBuilder delegate;

  @override
  Duration get transitionDuration => delegate.transitionDuration;

  @override
  Duration get reverseTransitionDuration => delegate.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final transition = delegate.delegatedTransition;
    if (transition == null) return null;
    return (context, animation, secondaryAnimation, allowSnapshotting, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return transition(
        context,
        animation,
        secondaryAnimation,
        allowSnapshotting,
        child,
      );
    };
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return delegate.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
