import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';

/// Supplied NoteHaven Honey Notepad brand mark (`assets/images/notehaven_logo.png`,
/// rasterized from `assets/notehaven-logo.svg`).
class NoteHavenBrandMark extends StatelessWidget {
  const NoteHavenBrandMark({
    super.key,
    this.size = 44,
    this.borderRadius = AppRadii.md,
  });

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.45),
            width: 0.75,
          ),
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Image.asset(
          'assets/images/notehaven_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'NoteHaven logo',
        ),
      ),
    );
  }
}

/// The five supplied Quiet Journal Honey & Ivory spot illustrations.
enum QuietJournalAsset {
  emptyNotes('assets/illustrations/empty_notes.png'),
  emptyTasks('assets/illustrations/empty_tasks.png'),
  emptySchedule('assets/illustrations/empty_schedule.png'),
  emptyAttachments('assets/illustrations/empty_attachments.png'),
  backupSuccess('assets/illustrations/backup_success.png');

  const QuietJournalAsset(this.path);
  final String path;
}

/// Displays a supplied Warm Ivory & Honey illustration with seamless Light-mode
/// canvas integration and a calm stationery card frame in Dark mode so the
/// warm off-white artwork never flashes as a harsh white sticker.
class QuietJournalIllustration extends StatelessWidget {
  const QuietJournalIllustration({
    super.key,
    required this.asset,
    required this.size,
    this.semanticLabel,
  });

  final QuietJournalAsset asset;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final image = Image.asset(
      asset.path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: semanticLabel == null,
      semanticLabel: semanticLabel,
    );

    if (!isDark) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: image,
      );
    }

    return Container(
      width: size + 12,
      height: size + 12,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F0E8),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: image,
      ),
    );
  }
}
