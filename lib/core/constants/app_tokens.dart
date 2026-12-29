import 'package:flutter/material.dart';

/// Reusable layout, spacing, geometry, typography, and motion tokens for NoteHaven.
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

/// Canonical layout & ergonomic sizing constants (Quiet Journal V1).
abstract final class AppLayout {
  /// Max Quill writing container width (576dp inner measure with 24dp padding).
  static const double editorMaxContainerWidth = 624.0;

  /// Minimum trailing scroll clearance above a 56dp floating action button.
  static const double fabScrollClearance = 88.0;

  /// Minimum interactive touch target size (WCAG 2.2 / Material 3).
  static const double minTouchTarget = 48.0;

  /// Fixed non-wrapping leading time rail width in Agenda / Upcoming Schedule.
  static const double agendaTimeRailWidth = 80.0;

  /// Maximum width of a single attachment chip before single-line ellipsis.
  static const double attachmentChipMaxWidth = 220.0;

  /// Max centered content column width on wide screens.
  static const double wideContentMaxWidth = 840.0;
}

/// Offline-safe Quiet Journal typography tokens and fallback chains.
///
/// Zero runtime network fetches: every family resolves locally with platform
/// fallbacks for Latin, Devanagari (`hi`), and CJK (`zh`) scripts.
abstract final class AppTypography {
  /// Primary UI & body sans voice (Inter v4 when bundled, Roboto/Noto fallback).
  static const String uiSans = 'Inter';

  /// Editorial serif voice for titles and optional serif reading (Newsreader).
  static const String editorialSerif = 'Newsreader';

  /// System sans voice preserved for existing user preferences.
  static const String systemSans = 'Roboto';

  /// Monospace voice for code blocks, `.nblbackup` paths, and SHA-256 digests.
  static const String mono = 'JetBrains Mono';

  /// Offline-safe choices surfaced in Settings.
  static const List<String> supportedFamilies = [
    uiSans,
    editorialSerif,
    systemSans,
    mono,
  ];

  /// Tabular lining numerals for timestamps, schedules, and counters.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// Maps legacy saved Google Fonts names cleanly to offline-safe voices so
  /// existing preferences never trigger network requests or throw.
  static String resolveFontFamily(String requested) {
    final trimmed = requested.trim();
    if (trimmed.isEmpty) return uiSans;
    return switch (trimmed) {
      uiSans || editorialSerif || systemSans || mono => trimmed,
      'Merriweather' => editorialSerif,
      'Open Sans' || 'Lato' || 'Montserrat' || 'Poppins' => uiSans,
      _ => trimmed,
    };
  }

  /// Platform fallback chain for a resolved font family.
  static List<String> fallbacksFor(String family) {
    final resolved = resolveFontFamily(family);
    return switch (resolved) {
      editorialSerif => const ['Noto Serif', 'Georgia', 'serif'],
      mono => const ['Roboto Mono', 'monospace'],
      systemSans => const ['Noto Sans', 'sans-serif'],
      _ => const ['Roboto', 'Noto Sans', 'sans-serif'],
    };
  }

  /// Human-readable label for Settings typography picker.
  static String displayLabelFor(String family) {
    return switch (resolveFontFamily(family)) {
      uiSans => 'Inter (Clean Sans)',
      editorialSerif => 'Newsreader (Editorial Serif)',
      systemSans => 'Roboto (System Sans)',
      mono => 'JetBrains Mono (Monospace)',
      final other => other,
    };
  }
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
    final clearance = fabHeight + AppSpacing.lg + AppSpacing.md;
    return clearance < AppLayout.fabScrollClearance
        ? AppLayout.fabScrollClearance
        : clearance;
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

/// Unified corner radius scale for NoteHaven components (Quiet Journal V1).
abstract final class AppRadii {
  /// 4dp (Inline code, status indicator pills, scroll thumb indicators).
  static const double xs = 4.0;

  /// 8dp (Category chips, tag badges, thumbnails).
  static const double sm = 8.0;

  /// 12dp (Fields, menus, SnackBars, media tiles, subtask rows).
  static const double md = 12.0;

  /// 16dp (Note cards, standard FAB, search input containers).
  static const double lg = 16.0;

  /// 20dp (Home & Vault module cards).
  static const double xl = 20.0;

  /// 28dp (Unified Modal Bottom Sheets top corners & system dialogs).
  static const double sheet = 28.0;

  /// 28dp (System dialogs).
  static const double dialog = 28.0;

  /// 9999dp (Pill buttons, circular action buttons, Extended FAB).
  static const double full = 9999.0;

  /// Helper BorderRadius instances.
  static const BorderRadius xsRadius = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius smRadius = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdRadius = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgRadius = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlRadius = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius dialogRadius = BorderRadius.all(
    Radius.circular(dialog),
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

/// WCAG-verified semantic color roles and archival paper tints (`DESIGN_SYSTEM.md` §3.2).
///
/// Always pair semantic colors with an icon and concise text label (CVD dual-coding).
@immutable
class NoteHavenSemanticColors
    extends ThemeExtension<NoteHavenSemanticColors> {
  const NoteHavenSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.vault,
    required this.onVault,
    required this.vaultContainer,
    required this.onVaultContainer,
    required this.paperSage,
    required this.paperLinen,
    required this.paperClay,
    required this.paperMist,
    required this.paperAsh,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  final Color vault;
  final Color onVault;
  final Color vaultContainer;
  final Color onVaultContainer;

  /// Optional calm archival note card washes.
  final Color paperSage;
  final Color paperLinen;
  final Color paperClay;
  final Color paperMist;
  final Color paperAsh;

  /// Ordered list of the 5 archival note paper tints.
  List<Color> get archivalPaperTints => [
    paperSage,
    paperLinen,
    paperClay,
    paperMist,
    paperAsh,
  ];

  /// Canonical Light semantic tokens (WCAG 2.2 AA/AAA verified).
  factory NoteHavenSemanticColors.light() {
    return const NoteHavenSemanticColors(
      success: Color(0xFF2C6639),
      onSuccess: Color(0xFFFFFFFF),
      successContainer: Color(0xFFD8EEDB),
      onSuccessContainer: Color(0xFF0E3117),
      warning: Color(0xFF8A5300),
      onWarning: Color(0xFFFFFFFF),
      warningContainer: Color(0xFFFCEAC6),
      onWarningContainer: Color(0xFF341D00),
      info: Color(0xFF28587A),
      onInfo: Color(0xFFFFFFFF),
      infoContainer: Color(0xFFD7E9F7),
      onInfoContainer: Color(0xFF0D263A),
      vault: Color(0xFF3B4A78),
      onVault: Color(0xFFFFFFFF),
      vaultContainer: Color(0xFFDDE3F6),
      onVaultContainer: Color(0xFF141D3C),
      paperSage: Color(0xFFECF3EE),
      paperLinen: Color(0xFFF6EFE2),
      paperClay: Color(0xFFF7ECE6),
      paperMist: Color(0xFFEAEFF4),
      paperAsh: Color(0xFFEFEBF3),
    );
  }

  /// Canonical Dark semantic tokens (WCAG 2.2 AA/AAA verified).
  factory NoteHavenSemanticColors.dark() {
    return const NoteHavenSemanticColors(
      success: Color(0xFF8FCF97),
      onSuccess: Color(0xFF0E3516),
      successContainer: Color(0xFF204A28),
      onSuccessContainer: Color(0xFFDCF2DF),
      warning: Color(0xFFF0BE5C),
      onWarning: Color(0xFF3D2300),
      warningContainer: Color(0xFF543500),
      onWarningContainer: Color(0xFFFDECC9),
      info: Color(0xFF91C3E6),
      onInfo: Color(0xFF0C2B42),
      infoContainer: Color(0xFF1D425E),
      onInfoContainer: Color(0xFFDCECF9),
      vault: Color(0xFFABB9EA),
      onVault: Color(0xFF162142),
      vaultContainer: Color(0xFF2B375E),
      onVaultContainer: Color(0xFFE1E6F9),
      paperSage: Color(0xFF1C2621),
      paperLinen: Color(0xFF26221B),
      paperClay: Color(0xFF281F1C),
      paperMist: Color(0xFF1B2229),
      paperAsh: Color(0xFF221E28),
    );
  }

  /// Resolves semantic colors from [BuildContext] with safe brightness fallback.
  static NoteHavenSemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<NoteHavenSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? NoteHavenSemanticColors.dark()
            : NoteHavenSemanticColors.light());
  }

  @override
  NoteHavenSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? vault,
    Color? onVault,
    Color? vaultContainer,
    Color? onVaultContainer,
    Color? paperSage,
    Color? paperLinen,
    Color? paperClay,
    Color? paperMist,
    Color? paperAsh,
  }) {
    return NoteHavenSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      vault: vault ?? this.vault,
      onVault: onVault ?? this.onVault,
      vaultContainer: vaultContainer ?? this.vaultContainer,
      onVaultContainer: onVaultContainer ?? this.onVaultContainer,
      paperSage: paperSage ?? this.paperSage,
      paperLinen: paperLinen ?? this.paperLinen,
      paperClay: paperClay ?? this.paperClay,
      paperMist: paperMist ?? this.paperMist,
      paperAsh: paperAsh ?? this.paperAsh,
    );
  }

  @override
  NoteHavenSemanticColors lerp(
    ThemeExtension<NoteHavenSemanticColors>? other,
    double t,
  ) {
    if (other is! NoteHavenSemanticColors) return this;
    return NoteHavenSemanticColors(
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t) ??
          successContainer,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t) ??
          onSuccessContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      onWarning: Color.lerp(onWarning, other.onWarning, t) ?? onWarning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
          warningContainer,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t) ??
          onWarningContainer,
      info: Color.lerp(info, other.info, t) ?? info,
      onInfo: Color.lerp(onInfo, other.onInfo, t) ?? onInfo,
      infoContainer:
          Color.lerp(infoContainer, other.infoContainer, t) ?? infoContainer,
      onInfoContainer:
          Color.lerp(onInfoContainer, other.onInfoContainer, t) ??
          onInfoContainer,
      vault: Color.lerp(vault, other.vault, t) ?? vault,
      onVault: Color.lerp(onVault, other.onVault, t) ?? onVault,
      vaultContainer:
          Color.lerp(vaultContainer, other.vaultContainer, t) ?? vaultContainer,
      onVaultContainer:
          Color.lerp(onVaultContainer, other.onVaultContainer, t) ??
          onVaultContainer,
      paperSage: Color.lerp(paperSage, other.paperSage, t) ?? paperSage,
      paperLinen: Color.lerp(paperLinen, other.paperLinen, t) ?? paperLinen,
      paperClay: Color.lerp(paperClay, other.paperClay, t) ?? paperClay,
      paperMist: Color.lerp(paperMist, other.paperMist, t) ?? paperMist,
      paperAsh: Color.lerp(paperAsh, other.paperAsh, t) ?? paperAsh,
    );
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
    this.cardBorderWidth = 1.0,
  });

  /// The atmospheric Warm Linen reading canvas (light) or Warm Charcoal (dark).
  final Color warmPaperSurface;

  /// Card boundary stroke color (`outlineVariant` standard, `outline` high-contrast).
  final Color cardBorderColor;

  /// Card boundary stroke width (`1.0dp` standard, `1.5dp` high-contrast).
  final double cardBorderWidth;

  /// Ambient diffused card shadow color.
  final Color ambientShadowColor;

  /// Note card corner radius in List View.
  final double cardRadiusList;

  /// Note card corner radius in Grid View.
  final double cardRadiusGrid;

  /// Unified modal bottom sheet top corner radius.
  final double bottomSheetRadius;

  /// Card boundary stroke (`1.0dp` standard, `1.5dp` high-contrast).
  Border get cardBorder =>
      Border.all(color: cardBorderColor, width: cardBorderWidth);

  /// Ambient diffused card shadow.
  List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: ambientShadowColor,
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  /// Derive decorative depth from the resolved palette, including user colors.
  factory QuietJournalTokens.fromScheme(
    ColorScheme scheme, {
    bool highContrast = false,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    return QuietJournalTokens(
      warmPaperSurface: scheme.surface,
      cardBorderColor: highContrast
          ? scheme.outline
          : scheme.outlineVariant.withValues(alpha: dark ? 0.6 : 0.7),
      cardBorderWidth: highContrast ? 1.5 : 1.0,
      ambientShadowColor: dark
          ? Colors.transparent
          : scheme.onSurface.withValues(alpha: 0.04),
      cardRadiusList: AppRadii.lg,
      cardRadiusGrid: AppRadii.lg,
      bottomSheetRadius: AppRadii.sheet,
    );
  }

  @override
  QuietJournalTokens copyWith({
    Color? warmPaperSurface,
    Color? cardBorderColor,
    double? cardBorderWidth,
    Color? ambientShadowColor,
    double? cardRadiusList,
    double? cardRadiusGrid,
    double? bottomSheetRadius,
  }) {
    return QuietJournalTokens(
      warmPaperSurface: warmPaperSurface ?? this.warmPaperSurface,
      cardBorderColor: cardBorderColor ?? this.cardBorderColor,
      cardBorderWidth: cardBorderWidth ?? this.cardBorderWidth,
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
      cardBorderWidth:
          cardBorderWidth + (other.cardBorderWidth - cardBorderWidth) * t,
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
