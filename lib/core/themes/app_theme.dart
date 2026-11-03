import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_tokens.dart';

export '../constants/app_tokens.dart';

class AppTheme {
  /// NoteHaven Pine Teal primary brand seed.
  static const Color pineTealSeed = Color(0xFF2D6A6A);

  static ThemeData light({
    String fontFamily = 'Roboto',
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) {
    final scheme = _buildScheme(
      brightness: Brightness.light,
      baseScheme: colorScheme,
      highlightColor: highlightColor,
    );
    final surface = (canvasColor != null &&
            ThemeData.estimateBrightnessForColor(canvasColor) == Brightness.dark)
        ? scheme.surface
        : (canvasColor ?? scheme.surface);

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme.copyWith(surface: surface),
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: const [
        QuietJournalTokens.light(),
      ],
    );

    return _applyCustomizations(
      base,
      fontFamily,
      fontSizeScale,
      textColor,
      surface,
    );
  }

  static ThemeData dark({
    String fontFamily = 'Roboto',
    double fontSizeScale = 1.0,
    Color? canvasColor,
    Color? textColor,
    Color? highlightColor,
    ColorScheme? colorScheme,
  }) {
    final scheme = _buildScheme(
      brightness: Brightness.dark,
      baseScheme: colorScheme,
      highlightColor: highlightColor,
    );
    final surface = (canvasColor != null &&
            ThemeData.estimateBrightnessForColor(canvasColor) == Brightness.light)
        ? scheme.surface
        : (canvasColor ?? scheme.surface);

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme.copyWith(surface: surface),
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: surface,
      extensions: const [
        QuietJournalTokens.dark(),
      ],
    );

    return _applyCustomizations(
      base,
      fontFamily,
      fontSizeScale,
      textColor,
      surface,
    );
  }

  static ThemeData _applyCustomizations(
    ThemeData base,
    String fontFamily,
    double fontSizeScale,
    Color? textColor,
    Color surface,
  ) {
    TextTheme textTheme;
    if (fontFamily == 'Roboto' || fontFamily.isEmpty) {
      textTheme = base.textTheme;
    } else {
      try {
        textTheme = GoogleFonts.getTextTheme(fontFamily, base.textTheme);
      } catch (_) {
        textTheme = base.textTheme.apply(fontFamily: fontFamily);
      }
    }

    if (fontSizeScale != 1.0) {
      textTheme = textTheme.copyWith(
        displayLarge: _scaleTextStyle(textTheme.displayLarge, fontSizeScale),
        displayMedium: _scaleTextStyle(textTheme.displayMedium, fontSizeScale),
        displaySmall: _scaleTextStyle(textTheme.displaySmall, fontSizeScale),
        headlineLarge: _scaleTextStyle(textTheme.headlineLarge, fontSizeScale),
        headlineMedium: _scaleTextStyle(
          textTheme.headlineMedium,
          fontSizeScale,
        ),
        headlineSmall: _scaleTextStyle(textTheme.headlineSmall, fontSizeScale),
        titleLarge: _scaleTextStyle(textTheme.titleLarge, fontSizeScale),
        titleMedium: _scaleTextStyle(textTheme.titleMedium, fontSizeScale),
        titleSmall: _scaleTextStyle(textTheme.titleSmall, fontSizeScale),
        bodyLarge: _scaleTextStyle(textTheme.bodyLarge, fontSizeScale),
        bodyMedium: _scaleTextStyle(textTheme.bodyMedium, fontSizeScale),
        bodySmall: _scaleTextStyle(textTheme.bodySmall, fontSizeScale),
        labelLarge: _scaleTextStyle(textTheme.labelLarge, fontSizeScale),
        labelMedium: _scaleTextStyle(textTheme.labelMedium, fontSizeScale),
        labelSmall: _scaleTextStyle(textTheme.labelSmall, fontSizeScale),
      );
    }

    final effectiveOnSurface = (base.brightness == Brightness.dark &&
            textColor != null &&
            ThemeData.estimateBrightnessForColor(textColor) == Brightness.dark)
        ? base.colorScheme.onSurface
        : (textColor ?? base.colorScheme.onSurface);

    if (textColor != null && effectiveOnSurface == textColor) {
      textTheme = textTheme.apply(
        bodyColor: textColor,
        displayColor: textColor,
      );
    }

    return base.copyWith(
      textTheme: textTheme,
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: base.colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.xl)),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: base.colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      ),
      tabBarTheme: base.tabBarTheme.copyWith(
        labelColor: base.colorScheme.primary,
        unselectedLabelColor: base.colorScheme.onSurfaceVariant,
        indicatorColor: base.colorScheme.primary,
        dividerColor: Colors.transparent,
      ),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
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

    // 3. NoteHaven Quiet Journal seed fallback palette
    final seed = ColorScheme.fromSeed(
      seedColor: pineTealSeed,
      brightness: brightness,
    );

    if (brightness == Brightness.light) {
      return seed.copyWith(
        surface: const Color(0xFFFBF9F5),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF5F2EB),
        surfaceContainer: const Color(0xFFEFECE5),
        surfaceContainerHigh: const Color(0xFFE9E6DF),
        surfaceContainerHighest: const Color(0xFFE3DFD8),
        onSurface: const Color(0xFF1D1C1A),
        onSurfaceVariant: const Color(0xFF524C46),
        outline: const Color(0xFF857F78),
        outlineVariant: const Color(0xFFD8D2C9),
        primary: const Color(0xFF2D6A6A),
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFD5E8E4),
        onPrimaryContainer: const Color(0xFF04201F),
        error: const Color(0xFFBA1A1A),
        onError: const Color(0xFFFFFFFF),
      );
    } else {
      return seed.copyWith(
        surface: const Color(0xFF191C1B),
        surfaceContainerLowest: const Color(0xFF141716),
        surfaceContainerLow: const Color(0xFF1F2221),
        surfaceContainer: const Color(0xFF252827),
        surfaceContainerHigh: const Color(0xFF2B2E2D),
        surfaceContainerHighest: const Color(0xFF363938),
        onSurface: const Color(0xFFE8E4DE),
        onSurfaceVariant: const Color(0xFFA8A39C),
        outline: const Color(0xFF857F78),
        outlineVariant: const Color(0xFF484540),
        primary: const Color(0xFF94D3CD),
        onPrimary: const Color(0xFF003737),
        primaryContainer: const Color(0xFF164E4E),
        onPrimaryContainer: const Color(0xFFB0EFE9),
        error: const Color(0xFFFFB4AB),
        onError: const Color(0xFF690005),
      );
    }
  }

  static TextStyle? _scaleTextStyle(TextStyle? style, double scale) {
    if (style == null) return null;
    return style.copyWith(fontSize: (style.fontSize ?? 14) * scale);
  }
}
