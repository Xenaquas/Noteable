import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/attachments_vm.dart';
import '../../widgets/quiet_journal_illustration.dart';
import '../note_preview/note_preview_screen.dart';

class AttachmentsScreen extends ConsumerStatefulWidget {
  const AttachmentsScreen({super.key});

  @override
  ConsumerState<AttachmentsScreen> createState() => _AttachmentsScreenState();
}

class _AttachmentsScreenState extends ConsumerState<AttachmentsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(attachmentsVmProvider);
    final items = vm.items;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attachments'),
        actions: [
          PopupMenuButton<AttachmentSort>(
            tooltip: 'Sort attachments',
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            icon: const Icon(Icons.sort_rounded),
            initialValue: vm.sort,
            onSelected: ref.read(attachmentsVmProvider).setSort,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: AttachmentSort.newest,
                child: Text('Newest'),
              ),
              PopupMenuItem(
                value: AttachmentSort.oldest,
                child: Text('Oldest'),
              ),
              PopupMenuItem(
                value: AttachmentSort.nameAz,
                child: Text('Name A-Z'),
              ),
              PopupMenuItem(
                value: AttachmentSort.nameZa,
                child: Text('Name Z-A'),
              ),
              PopupMenuItem(
                value: AttachmentSort.sizeDesc,
                child: Text('Size (Largest)'),
              ),
              PopupMenuItem(
                value: AttachmentSort.sizeAsc,
                child: Text('Size (Smallest)'),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(attachmentsVmProvider).load(),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  decoration: InputDecoration(
                    hintText: 'Search attachments...',
                    filled: true,
                    fillColor: colors.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: AppRadii.fullRadius,
                      borderSide: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadii.fullRadius,
                      borderSide: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadii.fullRadius,
                      borderSide: BorderSide(color: colors.primary, width: 1.5),
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchCtrl.clear();
                              ref.read(attachmentsVmProvider).setSearchQuery('');
                              setState(() {});
                            },
                          ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 14,
                    ),
                  ),
                  onChanged: (text) {
                    ref.read(attachmentsVmProvider).setSearchQuery(text);
                    setState(() {});
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      AttachmentFilter.all,
                      AttachmentFilter.images,
                      AttachmentFilter.documents,
                      AttachmentFilter.audio,
                      AttachmentFilter.video,
                      AttachmentFilter.other,
                    ].map((f) {
                      final selected = vm.filter == f;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          materialTapTargetSize:
                              MaterialTapTargetSize.padded,
                          avatar: Icon(_filterIcon(f), size: 16),
                          label: Text(_filterLabel(f)),
                          selected: selected,
                          onSelected: (_) =>
                              ref.read(attachmentsVmProvider).setFilter(f),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      PopupMenuButton<AttachmentSort>(
                        tooltip: 'Sort attachments',
                        initialValue: vm.sort,
                        onSelected: ref.read(attachmentsVmProvider).setSort,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Sort by: ',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                                Flexible(
                                  child: Text(
                                    vm.sort.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colors.onSurface,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                        itemBuilder: (_) => AttachmentSort.values
                            .map(
                              (s) => PopupMenuItem(
                                value: s,
                                child: Text(s.label),
                              ),
                            )
                            .toList(),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'List view',
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            icon: Icon(
                              Icons.format_list_bulleted_rounded,
                              size: 20,
                              color: !vm.isGrid
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            onPressed: vm.isGrid
                                ? () => ref
                                    .read(attachmentsVmProvider)
                                    .setViewMode(isGrid: false)
                                : null,
                          ),
                          IconButton(
                            tooltip: 'Grid view',
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            icon: Icon(
                              Icons.grid_view_rounded,
                              size: 20,
                              color: vm.isGrid
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            onPressed: !vm.isGrid
                                ? () => ref
                                    .read(attachmentsVmProvider)
                                    .setViewMode(isGrid: true)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (vm.isLoading)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, _) {
                    const skeleton = _AttachmentSkeleton();
                    if (MediaQuery.disableAnimationsOf(context)) {
                      return skeleton;
                    }
                    return skeleton
                        .animate(onPlay: (controller) => controller.repeat())
                        .shimmer(duration: 1200.ms);
                  }, childCount: 6),
                ),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: vm.searchQuery.isNotEmpty || vm.filter != AttachmentFilter.all
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 56,
                                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No matching attachments',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Try clearing your search or choosing another filter.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  final provider = ref.read(attachmentsVmProvider);
                                  provider.setSearchQuery('');
                                  provider.setFilter(AttachmentFilter.all);
                                  setState(() {});
                                },
                                icon: const Icon(Icons.clear_all_rounded),
                                label: const Text('Reset filters'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const _AttachmentEmpty(),
              )
            else if (vm.isGrid)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 1000
                        ? 4
                        : (MediaQuery.sizeOf(context).width >= 600 ? 3 : 2),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: (0.84 /
                            MediaQuery.textScalerOf(context)
                                .scale(1.0)
                                .clamp(1.0, 2.0))
                        .clamp(0.45, 0.84),
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final attachment = items[index];
                    final note = vm.noteFor(attachment.noteId);
                    return _AttachmentGridCard(
                      attachment: attachment,
                      note: note,
                      vm: vm,
                      onOpenNote: note == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => NotePreviewScreen(
                                    noteId: note.id!,
                                    heroTag: 'attachment-note-${note.id}',
                                  ),
                                ),
                              ),
                    );
                  }, childCount: items.length),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final attachment = items[index];
                    final note = vm.noteFor(attachment.noteId);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: _AttachmentTile(
                        attachment: attachment,
                        note: note,
                        vm: vm,
                        onOpenNote: note == null
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => NotePreviewScreen(
                                      noteId: note.id!,
                                      heroTag: 'attachment-note-${note.id}',
                                    ),
                                  ),
                                ),
                      ),
                    );
                  }, childCount: items.length),
                ),
              ),
          ],
        ),
      ),
      backgroundColor: colors.surface,
    );
  }

  String _filterLabel(AttachmentFilter f) {
    switch (f) {
      case AttachmentFilter.all:
        return 'All';
      case AttachmentFilter.images:
        return 'Images';
      case AttachmentFilter.documents:
        return 'Documents';
      case AttachmentFilter.audio:
        return 'Audio';
      case AttachmentFilter.video:
        return 'Video';
      case AttachmentFilter.other:
        return 'Other';
    }
  }

  IconData _filterIcon(AttachmentFilter f) {
    switch (f) {
      case AttachmentFilter.all:
        return Icons.apps;
      case AttachmentFilter.images:
        return Icons.image;
      case AttachmentFilter.documents:
        return Icons.description_outlined;
      case AttachmentFilter.audio:
        return Icons.audiotrack;
      case AttachmentFilter.video:
        return Icons.videocam;
      case AttachmentFilter.other:
        return Icons.insert_drive_file;
    }
  }
}

IconData _iconForExt(String ext) {
  final lower = ext.toLowerCase();
  if (const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(lower)) {
    return Icons.image;
  }
  if (lower == 'pdf') return Icons.picture_as_pdf;
  if (const {'doc', 'docx', 'txt', 'md', 'rtf', 'odt'}.contains(lower)) {
    return Icons.description_outlined;
  }
  if (const {'mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg'}.contains(lower)) {
    return Icons.graphic_eq_rounded;
  }
  if (const {'mp4', 'mov', 'avi', 'mkv', 'webm'}.contains(lower)) {
    return Icons.videocam;
  }
  if (const {'zip', 'rar', '7z', 'tar', 'gz'}.contains(lower)) {
    return Icons.folder_zip_rounded;
  }
  return Icons.insert_drive_file;
}

Color _colorForExt(String ext, ColorScheme colors) {
  final lower = ext.toLowerCase();
  if (const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(lower)) {
    return const Color(0xFF2E7D32);
  }
  if (lower == 'pdf') return const Color(0xFFD32F2F);
  if (const {'doc', 'docx', 'txt', 'md', 'rtf', 'odt'}.contains(lower)) {
    return const Color(0xFF1976D2);
  }
  if (const {'mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg'}.contains(lower)) {
    return const Color(0xFF7B1FA2);
  }
  if (const {'mp4', 'mov', 'avi', 'mkv', 'webm'}.contains(lower)) {
    return const Color(0xFF00796B);
  }
  if (const {'zip', 'rar', '7z', 'tar', 'gz'}.contains(lower)) {
    return const Color(0xFFF57C00);
  }
  return colors.primary;
}

Color _bgColorForExt(String ext, ColorScheme colors) {
  final lower = ext.toLowerCase();
  if (const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(lower)) {
    return const Color(0xFFE8F5E9);
  }
  if (lower == 'pdf') return const Color(0xFFFFEBEE);
  if (const {'doc', 'docx', 'txt', 'md', 'rtf', 'odt'}.contains(lower)) {
    return const Color(0xFFE3F2FD);
  }
  if (const {'mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg'}.contains(lower)) {
    return const Color(0xFFEDE7F6);
  }
  if (const {'mp4', 'mov', 'avi', 'mkv', 'webm'}.contains(lower)) {
    return const Color(0xFFE0F2F1);
  }
  if (const {'zip', 'rar', '7z', 'tar', 'gz'}.contains(lower)) {
    return const Color(0xFFFFF8E1);
  }
  return colors.primary.withValues(alpha: 0.12);
}

void _handlePreview(
  BuildContext context,
  File file,
  bool exists,
  bool isImage,
  AttachmentEntity attachment,
) {
  if (!exists) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('File not found in local storage.')),
    );
    return;
  }
  if (isImage) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: InteractiveViewer(
                child: Image.file(file),
              ),
            ),
            IconButton.filled(
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  } else {
    OpenFile.open(attachment.localPath).catchError((_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open preview with external app.'),
          ),
        );
      }
      return OpenResult(type: ResultType.error, message: 'Failed');
    });
  }
}

class _AttachmentActionsMenu extends StatelessWidget {
  const _AttachmentActionsMenu({
    required this.attachment,
    required this.note,
    required this.vm,
    this.onOpenNote,
    this.onPreview,
  });

  final AttachmentEntity attachment;
  final NoteEntity? note;
  final AttachmentsViewModel vm;
  final VoidCallback? onOpenNote;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final file = File(attachment.localPath);
    final exists = file.existsSync();

    return PopupMenuButton<String>(
      tooltip: 'Attachment actions',
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      onSelected: (action) async {
        switch (action) {
          case 'preview':
            onPreview?.call();
            break;
          case 'open_note':
            onOpenNote?.call();
            break;
          case 'share':
            if (!exists) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Cannot share missing file.'),
                ),
              );
              return;
            }
            await SharePlus.instance.share(
              ShareParams(
                files: [XFile(attachment.localPath)],
                text: attachment.name,
              ),
            );
            break;
          case 'remove':
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (dlgCtx) => AlertDialog(
                title: const Text('Remove attachment?'),
                content: Text(
                  'This will unlink "${attachment.name}" from the note.\n\nNote: The original device file is not deleted.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dlgCtx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.error,
                    ),
                    onPressed: () => Navigator.pop(dlgCtx, true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            );
            if (confirmed == true && context.mounted) {
              await vm.removeAttachment(attachment);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Attachment unlinked from note'),
                  ),
                );
              }
            }
            break;
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'preview',
          child: Row(
            children: [
              Icon(Icons.visibility_outlined, size: 18),
              SizedBox(width: 8),
              Text('Preview file'),
            ],
          ),
        ),
        if (note != null)
          const PopupMenuItem(
            value: 'open_note',
            child: Row(
              children: [
                Icon(Icons.notes_rounded, size: 18),
                SizedBox(width: 8),
                Text('Open linked note'),
              ],
            ),
          ),
        const PopupMenuItem(
          value: 'share',
          child: Row(
            children: [
              Icon(Icons.share_outlined, size: 18),
              SizedBox(width: 8),
              Text('Share file'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'remove',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18, color: colors.error),
              const SizedBox(width: 8),
              Text('Remove from note',
                  style: TextStyle(color: colors.error)),
            ],
          ),
        ),
      ],
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({
    required this.attachment,
    required this.note,
    required this.vm,
    this.onOpenNote,
  });

  final AttachmentEntity attachment;
  final NoteEntity? note;
  final AttachmentsViewModel vm;
  final VoidCallback? onOpenNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final file = File(attachment.localPath);
    final exists = file.existsSync();
    final icon = _iconForExt(attachment.extension);
    final iconColor = _colorForExt(attachment.extension, colors);
    final bgColor = _bgColorForExt(attachment.extension, colors);
    final isImage = const {
      'png',
      'jpg',
      'jpeg',
      'webp',
      'gif',
      'bmp',
    }.contains(attachment.extension.toLowerCase());
    final isVideo = const {
      'mp4',
      'mov',
      'avi',
      'mkv',
      'webm',
    }.contains(attachment.extension.toLowerCase());
    final sizeBytes = vm.getFileSize(attachment);
    final sizeStr = AttachmentsViewModel.formatBytes(sizeBytes);
    final date = exists ? file.lastModifiedSync() : (note?.updatedAt ?? DateTime.now());
    final dateStr = DateFormat.yMMMd().format(date);

    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _handlePreview(context, file, exists, isImage, attachment),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 54,
                  height: 54,
                  color: isImage && exists ? colors.surfaceContainerLow : bgColor,
                  child: isImage && exists
                      ? Image.file(
                          file,
                          cacheWidth:
                              (54 * MediaQuery.devicePixelRatioOf(context))
                                  .ceil(),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Icon(icon, color: iconColor),
                        )
                      : Container(
                          color: bgColor,
                          child: Center(
                            child: Icon(
                              isVideo ? Icons.videocam : icon,
                              color: iconColor,
                              size: 26,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      attachment.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          sizeStr,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 11,
                              ),
                        ),
                        Text(
                          '•',
                          style: TextStyle(
                            color: colors.outlineVariant,
                            fontSize: 11,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            attachment.extension.toUpperCase(),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                  color: iconColor,
                                ),
                          ),
                        ),
                        Text(
                          '•',
                          style: TextStyle(
                            color: colors.outlineVariant,
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          dateStr,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 11,
                              ),
                        ),
                        if (!exists) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Missing',
                              style: TextStyle(
                                color: colors.onErrorContainer,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    InkWell(
                      onTap: onOpenNote,
                      borderRadius: BorderRadius.circular(4),
                      child: Text(
                        note == null
                            ? 'Unknown note'
                            : 'From: ${note!.title.isEmpty ? 'Untitled' : note!.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              _AttachmentActionsMenu(
                attachment: attachment,
                note: note,
                vm: vm,
                onOpenNote: onOpenNote,
                onPreview: () => _handlePreview(context, file, exists, isImage, attachment),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttachmentGridCard extends StatelessWidget {
  const _AttachmentGridCard({
    required this.attachment,
    required this.note,
    required this.vm,
    this.onOpenNote,
  });

  final AttachmentEntity attachment;
  final NoteEntity? note;
  final AttachmentsViewModel vm;
  final VoidCallback? onOpenNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final file = File(attachment.localPath);
    final exists = file.existsSync();
    final isImage = const {
      'png',
      'jpg',
      'jpeg',
      'webp',
      'gif',
      'bmp',
    }.contains(attachment.extension.toLowerCase());
    final isVideo = const {
      'mp4',
      'mov',
      'avi',
      'mkv',
      'webm',
    }.contains(attachment.extension.toLowerCase());
    final sizeBytes = vm.getFileSize(attachment);
    final sizeStr = AttachmentsViewModel.formatBytes(sizeBytes);
    final icon = _iconForExt(attachment.extension);
    final iconColor = _colorForExt(attachment.extension, colors);
    final bgColor = _bgColorForExt(attachment.extension, colors);

    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _handlePreview(context, file, exists, isImage, attachment),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                color: isImage && exists ? colors.surfaceContainerLow : bgColor,
                child: isImage && exists
                    ? Image.file(
                        file,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Center(
                          child: Icon(icon, color: iconColor, size: 36),
                        ),
                      )
                    : Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isVideo ? Icons.videocam : icon, color: iconColor, size: 38),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: iconColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  attachment.extension.toUpperCase(),
                                  style: TextStyle(
                                    color: iconColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          attachment.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      _AttachmentActionsMenu(
                        attachment: attachment,
                        note: note,
                        vm: vm,
                        onOpenNote: onOpenNote,
                        onPreview: () => _handlePreview(context, file, exists, isImage, attachment),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        sizeStr,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontSize: 11,
                            ),
                      ),
                      if (!exists)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Missing',
                            style: TextStyle(
                              color: colors.onErrorContainer,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note == null
                        ? 'Unknown note'
                        : 'From: ${note!.title.isEmpty ? 'Untitled' : note!.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentSkeleton extends StatelessWidget {
  const _AttachmentSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 78,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  height: 12,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 10,
                  width: 140,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentEmpty extends StatelessWidget {
  const _AttachmentEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            QuietJournalIllustration(
              asset: QuietJournalAsset.emptyAttachments,
              size: MediaQuery.sizeOf(context).width < 360 ||
                      MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.4
                  ? 96
                  : 136,
            ),
            const SizedBox(height: 16),
            Text(
              'No attachments found',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add files to your notes and they will show up here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
