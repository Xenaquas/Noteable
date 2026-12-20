import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_tokens.dart';

export '../constants/app_tokens.dart';

class AppTheme {
  /// NoteHaven Pine Teal primary brand seed.
  static const Color pineTealSeed = Color(0xFF276863);

  static ThemeData light({
    String fontFamily = 'Roboto',
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) {
    final scheme = _resolveAppearance(
      _buildScheme(
        brightness: Brightness.light,
        baseScheme: colorScheme,
        highlightColor: highlightColor,
      ),
      canvasColor,
      textColor,
    );
    final surface = scheme.surface;

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: [QuietJournalTokens.fromScheme(scheme)],
    );

    return _applyCustomizations(base, fontFamily, fontSizeScale, surface);
  }

  static ThemeData dark({
    String fontFamily = 'Roboto',
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) {
    final scheme = _resolveAppearance(
      _buildScheme(
        brightness: Brightness.dark,
        baseScheme: colorScheme,
        highlightColor: highlightColor,
      ),
      canvasColor,
      textColor,
    );
    final surface = scheme.surface;

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: [QuietJournalTokens.fromScheme(scheme)],
    );

    return _applyCustomizations(base, fontFamily, fontSizeScale, surface);
  }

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
          bodyLarge: familyTheme.bodyLarge?.copyWith(height: 1.56),
          bodyMedium: familyTheme.bodyMedium?.copyWith(height: 1.5),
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
        backgroundColor: base.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: base.colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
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
        color: base.colorScheme.outlineVariant.withValues(alpha: 0.35),
        thickness: 1,
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        backgroundColor: base.colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: base.colorScheme.onInverseSurface,
        ),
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
        color: base.colorScheme.surfaceContainerHighest,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium?.copyWith(color: effectiveOnSurface),
      ),
    );
  }

  static ColorScheme _buildScheme({
    required Brightness brightness,
    ColorScheme? baseScheme,
    Color? highlightColor,
  }) {
    // 1. Explicit user-selected accent
    if (highlightColor != null) {
      return ColorScheme.fromSeed(
        seedColor: highlightColor,
        brightness: brightness,
      );
    }

    // 2. Platform dynamic palette (Material You on Android 12+)
    if (baseScheme != null) {
      return baseScheme;
    }

    // 3. NoteHaven Obsidian Mint seed fallback palette
    final seed = ColorScheme.fromSeed(
      seedColor: pineTealSeed,
      brightness: brightness,
    );

    if (brightness == Brightness.light) {
      return seed.copyWith(
        surface: const Color(0xFFF7FAF9),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF0F5F4),
        surfaceContainer: const Color(0xFFEAF1EF),
        surfaceContainerHigh: const Color(0xFFE4ECEA),
        surfaceContainerHighest: const Color(0xFFDEE6E4),
        onSurface: const Color(0xFF171D1C),
        onSurfaceVariant: const Color(0xFF3F4947),
        outline: const Color(0xFF6F7977),
        outlineVariant: const Color(0xFFBEC9C6),
        primary: pineTealSeed,
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFF95D4CE),
        onPrimaryContainer: const Color(0xFF04201F),
        secondary: const Color(0xFF3E6561),
        onSecondary: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFCDE8E4),
        onSecondaryContainer: const Color(0xFF0A2624),
        error: const Color(0xFFBA1A1A),
        onError: const Color(0xFFFFFFFF),
      );
    } else {
      return seed.copyWith(
        surface: const Color(0xFF0F1413),
        surfaceContainerLowest: const Color(0xFF0A0E0D),
        surfaceContainerLow: const Color(0xFF151B1A),
        surfaceContainer: const Color(0xFF1B2120),
        surfaceContainerHigh: const Color(0xFF252C2A),
        surfaceContainerHighest: const Color(0xFF303735),
        onSurface: const Color(0xFFE2ECEA),
        onSurfaceVariant: const Color(0xFFA3B1AE),
        outline: const Color(0xFF6F7C79),
        outlineVariant: const Color(0xFF3B4543),
        primary: const Color(0xFF95D4CE),
        onPrimary: const Color(0xFF003737),
        primaryContainer: pineTealSeed,
        onPrimaryContainer: const Color(0xFFE0F4F2),
        secondary: const Color(0xFFAAD2CE),
        onSecondary: const Color(0xFF0B3532),
        secondaryContainer: const Color(0xFF1F4B47),
        onSecondaryContainer: const Color(0xFFCDE8E4),
        error: const Color(0xFFFFB4AB),
        onError: const Color(0xFF690005),
      );
    }
  }

  static TextTheme _fontTheme(TextTheme textTheme, String family) {
    if (family.isEmpty || family == 'Roboto') {
      return textTheme.apply(fontFamily: 'Roboto');
    }
    try {
      return GoogleFonts.getTextTheme(family, textTheme);
    } catch (_) {
      return textTheme.apply(fontFamily: family);
    }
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
