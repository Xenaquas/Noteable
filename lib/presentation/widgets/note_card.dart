import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/services/note_authorization.dart';
import '../../domain/entities/attachment_entity.dart';
import '../../domain/entities/note_entity.dart';

/// One reusable note surface for the Notes Library.
///
/// The card deliberately uses only data that exists on [NoteEntity] and the
/// real attachment list. It never invents thumbnails, categories or counts.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.category,
    required this.updatedAt,
    this.attachments = const [],
    this.onLongPress,
    this.onMore,
    this.isList = false,
    this.heroTag,
    this.backgroundImagePath,
    this.privateAuthorization,
  });

  final NoteEntity note;
  final List<AttachmentEntity> attachments;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Visible, accessible entry point for the same contextual action sheet
  /// opened by long-press or secondary click.
  final VoidCallback? onMore;
  final String category;
  final DateTime updatedAt;
  final bool isList;
  final String? heroTag;
  final String? backgroundImagePath;
  final NoteAuthorization? privateAuthorization;

  bool get _locked =>
      note.isLocked &&
      (note.id == null ||
          !(privateAuthorization?.allows(note.id!, NoteOperation.read) ??
              false));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens =
        theme.extension<QuietJournalTokens>() ??
        QuietJournalTokens.fromScheme(colors);

    final title = note.title.trim().isEmpty ? 'Untitled' : note.title.trim();
    final rawPreview = note.contentPlain.trim().replaceAll(RegExp(r'\s+'), ' ');
    final preview = rawPreview.isEmpty ? 'Start writing...' : rawPreview;
    final hasCategory =
        category.trim().isNotEmpty && category.trim().toLowerCase() != 'note';
    final categoryLabel = category.trim();
    final dateLabel = _formatDate(context, updatedAt);

    final hasImage =
        !_locked &&
        backgroundImagePath != null &&
        backgroundImagePath!.isNotEmpty;
    final imageFile = hasImage ? File(backgroundImagePath!) : null;

    final borderRadius = isList ? AppRadii.lgRadius : AppRadii.xlRadius;
    final cardColor = note.isPinned
        ? colors.surfaceContainerLow
        : colors.surfaceContainerLowest;
    final borderColor = note.isPinned
        ? colors.primary.withValues(alpha: 0.42)
        : tokens.cardBorderColor;

    final content = _locked
        ? _buildLockedContent(context)
        : isList
        ? _buildListContent(
            context,
            title: title,
            preview: preview,
            hasCategory: hasCategory,
            categoryLabel: categoryLabel,
            dateLabel: dateLabel,
            imageFile: imageFile,
          )
        : _buildGridContent(
            context,
            title: title,
            preview: preview,
            hasCategory: hasCategory,
            categoryLabel: categoryLabel,
            dateLabel: dateLabel,
            hasImage: hasImage,
          );

    final card = AnimatedContainer(
      duration: AppMotion.effective(context, const Duration(milliseconds: 160)),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: hasImage && !isList ? Colors.black : cardColor,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: tokens.cardShadow,
        image: imageFile != null && !isList
            ? DecorationImage(
                image: ResizeImage(FileImage(imageFile), width: 900),
                fit: BoxFit.cover,
                onError: (_, __) {},
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.55 : 0.35,
                  ),
                  BlendMode.darken,
                ),
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          mouseCursor: SystemMouseCursors.click,
          borderRadius: borderRadius,
          splashColor: colors.primary.withValues(alpha: 0.08),
          highlightColor: colors.primary.withValues(alpha: 0.05),
          hoverColor: colors.primary.withValues(alpha: 0.04),
          focusColor: colors.primary.withValues(alpha: 0.12),
          child: content,
        ),
      ),
    );

    if (heroTag == null) return card;

    return Hero(
      tag: heroTag!,
      flightShuttleBuilder: (_, animation, direction, fromContext, toContext) {
        return FadeTransition(
          opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
          child: toContext.widget,
        );
      },
      child: card,
    );
  }

  Widget _buildLockedContent(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final lockTile = Container(
      width: isList ? 54 : 44,
      height: isList ? 54 : 44,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: AppRadii.mdRadius,
      ),
      child: Icon(
        Icons.lock_outline_rounded,
        size: isList ? 25 : 22,
        color: colors.primary,
      ),
    );

    final heading = Text(
      'Locked note',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    );

    final support = Text(
      'Tap to authenticate',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );

    final trailing = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (note.isPinned) _PinnedGlyph(color: colors.primary),
        if (onMore != null) _MoreButton(onMore: onMore!, noteId: note.id),
      ],
    );

    if (isList) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        child: Row(
          children: [
            lockTile,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [heading, const SizedBox(height: 3), support],
              ),
            ),
            trailing,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [lockTile, const Spacer(), trailing]),
          const SizedBox(height: 14),
          heading,
          const SizedBox(height: 3),
          support,
        ],
      ),
    );
  }

  Widget _buildListContent(
    BuildContext context, {
    required String title,
    required String preview,
    required bool hasCategory,
    required String categoryLabel,
    required String dateLabel,
    required File? imageFile,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final showPreview = preview != 'Start writing...';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LeadingVisual(
            imageFile: imageFile,
            category: categoryLabel,
            title: title,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    if (note.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, top: 2),
                        child: _PinnedGlyph(color: colors.primary),
                      ),
                    if (onMore != null)
                      _MoreButton(onMore: onMore!, noteId: note.id),
                  ],
                ),
                if (showPreview) ...[
                  const SizedBox(height: 3),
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
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (hasCategory) ...[
                      _CategoryChip(label: categoryLabel),
                      Text(
                        '·',
                        style: TextStyle(
                          color: colors.onSurfaceVariant.withValues(
                            alpha: 0.65,
                          ),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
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
                  _AttachmentRow(attachments: attachments),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridContent(
    BuildContext context, {
    required String title,
    required String preview,
    required bool hasCategory,
    required String categoryLabel,
    required String dateLabel,
    required bool hasImage,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = hasImage ? Colors.white : colors.onSurface;
    final secondaryForeground = hasImage
        ? Colors.white.withValues(alpha: 0.78)
        : colors.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 4),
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
                    height: 1.25,
                    color: foreground,
                  ),
                ),
              ),
              if (note.isPinned)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 2),
                  child: _PinnedGlyph(
                    color: hasImage ? Colors.white : colors.primary,
                  ),
                ),
              if (onMore != null)
                _MoreButton(
                  onMore: onMore!,
                  noteId: note.id,
                  foreground: foreground,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            preview,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: secondaryForeground,
              height: 1.45,
            ),
          ),
        ),
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _AttachmentStrip(attachments: attachments),
          ),
        ],
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasCategory) ...[
                _CategoryChip(label: categoryLabel),
                Text(
                  '·',
                  style: TextStyle(
                    color: secondaryForeground.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
              Text(
                dateLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: secondaryForeground,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDate(BuildContext context, DateTime value) {
    final local = value.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final medium = localizations.formatMediumDate(local);
    final year = local.year.toString();
    return medium.contains(year) ? medium : '$medium, $year';
  }
}

class _LeadingVisual extends StatelessWidget {
  const _LeadingVisual({
    required this.imageFile,
    this.category = '',
    this.title = '',
  });

  final File? imageFile;
  final String category;
  final String title;

  IconData _iconForContext() {
    final text = '$category $title'.toLowerCase();

    if (text.contains('read') || text.contains('book')) {
      return Icons.menu_book_outlined;
    }
    if (text.contains('task') ||
        text.contains('todo') ||
        text.contains('remember') ||
        text.contains('grocer') ||
        text.contains('check')) {
      return Icons.checklist_rounded;
    }
    if (text.contains('work') ||
        text.contains('project') ||
        text.contains('outline') ||
        text.contains('doc') ||
        text.contains('spec') ||
        text.contains('research')) {
      return Icons.description_outlined;
    }
    if (text.contains('journal') ||
        text.contains('diary') ||
        text.contains('reflect') ||
        text.contains('thought') ||
        text.contains('daily')) {
      return Icons.draw_rounded;
    }
    if (text.contains('idea') || text.contains('light')) {
      return Icons.lightbulb_outline_rounded;
    }
    return Icons.sticky_note_2_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (imageFile != null) {
      return ClipRRect(
        borderRadius: AppRadii.mdRadius,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: Image.file(
            imageFile!,
            fit: BoxFit.cover,
            cacheWidth: 400,
            errorBuilder: (_, __, ___) => Icon(
              Icons.image_not_supported_outlined,
              color: colors.onSurfaceVariant,
              size: 24,
            ),
          ),
        ),
      );
    }

    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: colors.primary.withValues(alpha: 0.15)),
      ),
      child: Icon(_iconForContext(), size: 24, color: colors.primary),
    );
  }
}

class _PinnedGlyph extends StatelessWidget {
  const _PinnedGlyph({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pinned note',
      child: Icon(Icons.push_pin_rounded, size: 15, color: color),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({
    required this.onMore,
    required this.noteId,
    this.foreground,
  });

  final VoidCallback onMore;
  final int? noteId;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        key: noteId == null ? null : ValueKey('note-more-$noteId'),
        tooltip: 'Note actions',
        onPressed: onMore,
        icon: Icon(
          Icons.more_vert_rounded,
          size: 19,
          color: foreground ?? colors.onSurfaceVariant,
        ),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        style: IconButton.styleFrom(
          foregroundColor: foreground ?? colors.onSurfaceVariant,
          minimumSize: const Size(48, 48),
          fixedSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: AppRadii.smRadius,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.onSecondaryContainer,
            fontWeight: FontWeight.w600,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.attachments});

  final List<AttachmentEntity> attachments;

  @override
  Widget build(BuildContext context) {
    final grouped = _groupByType(attachments);
    final visible = grouped.entries.toList().take(4).toList();
    final extra = grouped.length - visible.length;

    return Wrap(
      spacing: 6,
      runSpacing: 5,
      children: [
        for (final entry in visible)
          _AttachmentBadge(label: entry.key, count: entry.value),
        if (extra > 0) _MorePill(count: extra),
      ],
    );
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
    final text = count > 1 ? '$label ($count)' : label;
    final semanticLabel = count > 1
        ? '$label, $count attachments'
        : '$label attachment';

    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppRadii.smRadius,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: colors.primary),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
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
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in visible) _AttachmentPill(label: e.key, count: e.value),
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
    final text = count > 1 ? '$label ($count)' : label;

    return Semantics(
      container: true,
      label: count > 1 ? '$label, $count attachments' : '$label attachment',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppRadii.smRadius,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: colors.primary),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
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
    return Semantics(
      label: '$count more attachment types',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: AppRadii.smRadius,
        ),
        child: Text(
          '+$count more',
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    );
  }
}
