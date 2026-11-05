import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_tokens.dart';
import '../../domain/entities/attachment_entity.dart';
import '../../domain/entities/note_entity.dart';

class NoteCard extends StatelessWidget {
  final NoteEntity note;
  final List<AttachmentEntity> attachments;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String category;
  final DateTime updatedAt;
  final bool isList;
  final String? heroTag;
  final String? backgroundImagePath;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.category,
    required this.updatedAt,
    this.attachments = const [],
    this.onLongPress,
    this.isList = false,
    this.heroTag,
    this.backgroundImagePath,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = note.title.trim().isEmpty ? 'Untitled' : note.title.trim();
    final preview = note.contentPlain.trim().isEmpty
        ? 'Start writing...'
        : note.contentPlain.trim();
    final accent = theme.colorScheme.primary;
    final locked = note.isLocked;
    final borderRadius = isList ? AppRadii.lgRadius : AppRadii.xlRadius;
    final colors = theme.colorScheme;
    final cardColor = note.isPinned ? colors.surfaceContainerLow : colors.surfaceContainer;
    final QuietJournalTokens tokens = theme.extension<QuietJournalTokens>() ??
        QuietJournalTokens.fromScheme(colors);
    final borderColor = note.isPinned
        ? colors.primary.withValues(alpha: 0.5)
        : tokens.cardBorderColor;
    final shadows = tokens.cardShadow;

    final hasImage = !locked && backgroundImagePath != null && backgroundImagePath!.isNotEmpty;
    final imageFile = hasImage ? File(backgroundImagePath!) : null;
    final dateLabel = DateFormat('MMM d').format(updatedAt);

    // List view layout - horizontal compact design
    final content = locked
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: isList
                ? Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.lock_outline, size: 20, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Locked Note',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to unlock',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (note.isPinned) Icon(Icons.push_pin, size: 18, color: accent),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.lock_outline, size: 20, color: accent),
                          ),
                          const Spacer(),
                          if (note.isPinned) Icon(Icons.push_pin, size: 18, color: accent),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Locked Note',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap to authenticate',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
          )
        : isList
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Reserve media space only when there is an image.
                if (hasImage && imageFile != null)
                  ClipRRect(
                    borderRadius: AppRadii.mdRadius,
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainer,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.image_not_supported_outlined,
                          color: colors.onSurfaceVariant,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                if (hasImage) const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (note.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Icon(Icons.push_pin, size: 16, color: accent),
                            ),
                        ],
                      ),
                      if (preview.isNotEmpty && preview != 'Start writing...') ...[
                        const SizedBox(height: 4),
                        Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _CategoryChip(label: category, compact: true),
                          Text(
                            dateLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      if (attachments.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _AttachmentRow(
                          attachments: attachments,
                          updatedAt: updatedAt,
                          showDate: false,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          )
        // Grid view layout - vertical card design
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (note.isPinned)
                      Icon(Icons.push_pin, size: 18, color: accent),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  preview,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ),
              if (attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _AttachmentStrip(attachments: attachments),
                ),
              ],
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _CategoryChip(label: category, compact: false),
                    Text(dateLabel, style: theme.textTheme.labelMedium
                        ?.copyWith(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          );

    final card = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: borderRadius,
        splashColor: colors.primary.withValues(alpha: 0.1),
        highlightColor: colors.primary.withValues(alpha: 0.05),
        child: Stack(
          children: [
            AnimatedContainer(
              duration: AppMotion.effective(
                context,
                const Duration(milliseconds: 160),
              ),
              curve: Curves.easeInOut,
              decoration: BoxDecoration(
                color: hasImage && !isList ? Colors.black : cardColor,
                borderRadius: borderRadius,
                border: Border.all(color: borderColor, width: 1.0),
                boxShadow: shadows,
                image: imageFile != null && !isList
                    ? DecorationImage(
                        image: FileImage(imageFile),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(
                          Colors.black.withValues(
                            alpha:
                                theme.brightness == Brightness.dark ? 0.55 : 0.35,
                          ),
                          BlendMode.darken,
                        ),
                      )
                    : null,
              ),
              child: content,
            ),
          ],
        ),
      ),
    );

    if (heroTag == null) return card;

    return Hero(
      tag: heroTag!,
      flightShuttleBuilder: (
        _,
        animation,
        direction,
        fromContext,
        toContext,
      ) {
        return FadeTransition(
          opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
          child: toContext.widget,
        );
      },
      child: card,
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: AppRadii.smRadius,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.onSecondaryContainer,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({
    required this.attachments,
    required this.updatedAt,
    this.showDate = true,
  });

  final List<AttachmentEntity> attachments;
  final DateTime updatedAt;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('MMM d').format(updatedAt);
    final colors = Theme.of(context).colorScheme;
    final grouped = _groupByType(attachments);
    final visible = grouped.entries.toList().take(4).toList();
    final extra = grouped.length - visible.length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (attachments.isNotEmpty) Wrap(spacing: 8, runSpacing: 6, children: [
        for (final entry in visible) _AttachmentBadge(label: entry.key, count: entry.value),
        if (extra > 0) _MorePill(count: extra),
      ]),
      if (showDate) ...[
        const SizedBox(height: 4),
        Text(dateLabel, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
      ],
    ]);
  }

  static Map<String, int> _groupByType(List<AttachmentEntity> attachments) {
    final map = <String, int>{};
    for (final a in attachments) {
      final label = _AttachmentPill._labelForExt(a.extension);
      map.update(label, (value) => value + 1, ifAbsent: () => 1);
    }
    return map;
  }
}

class _AttachmentBadge extends StatelessWidget {
  const _AttachmentBadge({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final icon = _AttachmentPill._iconForLabel(label);
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppRadii.smRadius,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 4),
          Flexible(child: Text(
            count > 1 ? '$label ($count)' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          )),
        ],
      ),
    );
  }
}

class _AttachmentStrip extends StatelessWidget {
  const _AttachmentStrip({required this.attachments});

  final List<AttachmentEntity> attachments;

  @override
  Widget build(BuildContext context) {
    final grouped = _AttachmentRow._groupByType(attachments);
    final visible = grouped.entries.toList().take(4).toList();
    final extra = grouped.length - visible.length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in visible)
          _AttachmentPill(label: e.key, count: e.value),
        if (extra > 0) _MorePill(count: extra),
      ],
    );
  }
}

class _AttachmentPill extends StatelessWidget {
  const _AttachmentPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final icon = _iconForLabel(label);
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppRadii.smRadius,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colors.primary),
          const SizedBox(width: 6),
          Flexible(child: Text(
            count > 1 ? '$label ($count)' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          )),
        ],
      ),
    );
  }

  static IconData _iconForLabel(String label) {
    switch (label) {
      case 'Image':
        return Icons.image_outlined;
      case 'PDF':
        return Icons.picture_as_pdf_outlined;
      case 'Audio':
        return Icons.audiotrack_outlined;
      case 'Video':
        return Icons.videocam_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  static String _labelForExt(String ext) {
    final lower = ext.toLowerCase();
    if (_isImage(lower)) return 'Image';
    if (lower == 'pdf') return 'PDF';
    if (lower == 'mp3' || lower == 'wav' || lower == 'm4a') return 'Audio';
    if (lower == 'mp4' || lower == 'mov' || lower == 'avi') return 'Video';
    return 'File';
  }

  static bool _isImage(String ext) =>
      const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext);
}

class _MorePill extends StatelessWidget {
  const _MorePill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadii.smRadius,
      ),
      child: Text('+$count more', style: Theme.of(context).textTheme.labelMedium),
    );
  }
}
