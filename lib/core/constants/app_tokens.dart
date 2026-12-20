import 'package:flutter/material.dart';

/// Reusable layout, spacing, geometry, and motion tokens for NoteHaven.
abstract final class AppSpacing {
  /// 4dp micro-spacing (icon-to-label gaps, tight chip padding).
  static const double xs = 4.0;

  /// 8dp standard spacing step (chip margins, compact card paddings).
  static const double sm = 8.0;

  /// 12dp medium spacing (thumbnail gaps, list item vertical paddings).
  static const double md = 12.0;

  /// 16dp standard gutter (screen edges, card internal padding).
  static const double lg = 16.0;

  /// 20dp expanded spacing.
  static const double xl = 20.0;

  /// 24dp wide gutter (tablet screen margins, section breaks).
  static const double xxl = 24.0;

  /// 32dp hero spacing.
  static const double xxxl = 32.0;
}

/// Scroll clearance for content that may pass behind the shared create FAB.
abstract final class AppShellInsets {
  /// Keeps the last scrollable control above the shell's end-aligned FAB.
  ///
  /// The default extended FAB is 56dp tall. At larger text scales, reserve a
  /// little more for its scaled label, then include the Scaffold's 16dp float
  /// margin and a 12dp visual gap. SafeArea already accounts for system bars.
  static double floatingActionContentClearance(BuildContext context) {
    final scaledLabelHeight = MediaQuery.textScalerOf(context).scale(14) + 32;
    final fabHeight = scaledLabelHeight > 56 ? scaledLabelHeight : 56.0;
    return fabHeight + AppSpacing.lg + AppSpacing.md;
  }

  /// Places floating snackbars above the shared create control and bottom
  /// navigation instead of letting a shell overlay cover either one.
  static EdgeInsets floatingActionSnackBarMargin(BuildContext context) {
    return EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      floatingActionContentClearance(context),
    );
  }
}

/// Unified corner radius scale for NoteHaven components.
abstract final class AppRadii {
  /// 4dp (Status indicator pills, scroll thumb indicators).
  static const double xs = 4.0;

  /// 8dp (Category chips, tag badges).
  static const double sm = 8.0;

  /// 12dp (Media attachments, image preview tiles, subtask rows).
  static const double md = 12.0;

  /// 16dp (Note cards in List View, search input containers, snackbars).
  static const double lg = 16.0;

  /// 20dp (Note cards in Masonry Grid View, system dialogs).
  static const double xl = 20.0;

  /// 24dp (Unified Modal Bottom Sheets: Insert, Options, Sort).
  static const double sheet = 24.0;

  /// 9999dp (Pill buttons, circular action buttons, Extended FAB).
  static const double full = 9999.0;

  /// Helper BorderRadius instances.
  static const BorderRadius xsRadius = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius smRadius = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdRadius = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgRadius = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlRadius = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius dialogRadius = BorderRadius.all(
    Radius.circular(xl),
  );
  static const BorderRadius sheetTopRadius = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius fullRadius = BorderRadius.all(
    Radius.circular(full),
  );
}

/// Purposeful motion and transition timing tokens.
abstract final class AppMotion {
  /// Fast micro-interactions: 180ms.
  static const Duration fast = Duration(milliseconds: 180);

  /// Standard element transitions: 200ms.
  static const Duration medium = Duration(milliseconds: 200);

  /// FAB slide and fade: 220ms.
  static const Duration fab = Duration(milliseconds: 220);

  /// Modal bottom sheet transitions: 250ms.
  static const Duration sheet = Duration(milliseconds: 250);

  /// Standard cubic easing curve.
  static const Curve curveDefault = Curves.easeOutCubic;

  /// Smooth sheet presentation curve.
  static const Curve curveSheet = Curves.easeOutQuad;

  /// Returns effective duration honoring accessibility motion preference.
  static Duration effective(BuildContext context, Duration standard) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : standard;
  }

  /// Returns the Material override used by route and overlay transitions.
  static AnimationStyle? reducedMotionOverride(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null;
  }
}

/// ThemeExtension for Quiet Journal styling that Material 3 cannot adequately express.
@immutable
class QuietJournalTokens extends ThemeExtension<QuietJournalTokens> {
  const QuietJournalTokens({
    required this.warmPaperSurface,
    required this.cardBorderColor,
    required this.ambientShadowColor,
    required this.cardRadiusList,
    required this.cardRadiusGrid,
    required this.bottomSheetRadius,
  });

  /// The atmospheric warm off-white reading canvas (light) or deep carbon obsidian (dark).
  final Color warmPaperSurface;

  /// Soft 1px card boundary stroke.
  final Color cardBorderColor;

  /// Ambient diffused card shadow color.
  final Color ambientShadowColor;

  /// Note card corner radius in List View.
  final double cardRadiusList;

  /// Note card corner radius in Masonry Grid View.
  final double cardRadiusGrid;

  /// Unified modal bottom sheet top corner radius.
  final double bottomSheetRadius;

  /// Soft 1px card boundary stroke.
  Border get cardBorder => Border.all(color: cardBorderColor, width: 1.0);

  /// Ambient diffused card shadow.
  List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: ambientShadowColor,
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  /// Derive decorative depth from the resolved palette, including user colors.
  factory QuietJournalTokens.fromScheme(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return QuietJournalTokens(
      warmPaperSurface: scheme.surface,
      cardBorderColor: scheme.outlineVariant.withValues(
        alpha: dark ? 0.4 : 0.35,
      ),
      ambientShadowColor: dark
          ? Colors.transparent
          : scheme.onSurface.withValues(alpha: 0.05),
      cardRadiusList: AppRadii.lg,
      cardRadiusGrid: AppRadii.xl,
      bottomSheetRadius: AppRadii.sheet,
    );
  }

  @override
  QuietJournalTokens copyWith({
    Color? warmPaperSurface,
    Color? cardBorderColor,
    Color? ambientShadowColor,
    double? cardRadiusList,
    double? cardRadiusGrid,
    double? bottomSheetRadius,
  }) {
    return QuietJournalTokens(
      warmPaperSurface: warmPaperSurface ?? this.warmPaperSurface,
      cardBorderColor: cardBorderColor ?? this.cardBorderColor,
      ambientShadowColor: ambientShadowColor ?? this.ambientShadowColor,
      cardRadiusList: cardRadiusList ?? this.cardRadiusList,
      cardRadiusGrid: cardRadiusGrid ?? this.cardRadiusGrid,
      bottomSheetRadius: bottomSheetRadius ?? this.bottomSheetRadius,
    );
  }

  @override
  QuietJournalTokens lerp(ThemeExtension<QuietJournalTokens>? other, double t) {
    if (other is! QuietJournalTokens) return this;
    return QuietJournalTokens(
      warmPaperSurface:
          Color.lerp(warmPaperSurface, other.warmPaperSurface, t) ??
          warmPaperSurface,
      cardBorderColor:
          Color.lerp(cardBorderColor, other.cardBorderColor, t) ??
          cardBorderColor,
      ambientShadowColor:
          Color.lerp(ambientShadowColor, other.ambientShadowColor, t) ??
          ambientShadowColor,
      cardRadiusList:
          cardRadiusList + (other.cardRadiusList - cardRadiusList) * t,
      cardRadiusGrid:
          cardRadiusGrid + (other.cardRadiusGrid - cardRadiusGrid) * t,
      bottomSheetRadius:
          bottomSheetRadius + (other.bottomSheetRadius - bottomSheetRadius) * t,
    );
  }
}
