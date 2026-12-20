import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/services/capture_protection_service.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../../core/services/note_authorization.dart';
import '../../view_models/home_vm.dart';
import '../../widgets/note_card.dart';
import '../note_editor/note_editor_screen.dart';
import '../note_preview/note_preview_screen.dart';
import '../../view_models/di.dart';
import 'widgets/locked_vault.dart';

class LockedNotesPage extends ConsumerStatefulWidget {
  const LockedNotesPage({
    super.key,
    required this.notes,
    required this.attachmentsFor,
    required this.vaultSession,
  });

  final List<NoteEntity> notes;
  final List<AttachmentEntity> Function(int?) attachmentsFor;
  final VaultSession vaultSession;

  @override
  ConsumerState<LockedNotesPage> createState() => _LockedNotesPageState();
}

class _LockedNotesPageState extends ConsumerState<LockedNotesPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  SortOption _sort = SortOption.updated;
  bool _showPinnedOnly = false;
  bool _isGrid = false;
  late List<NoteEntity> _notes;
  late final CaptureProtectionService _captureProtection;
  bool _loadFailed = false;
  int _refreshSequence = 0;

  @override
  void initState() {
    super.initState();
    _captureProtection = ref.read(captureProtectionProvider);
    _captureProtection.acquireScope('locked_notes_page');
    _notes = widget.vaultSession.unlocked ? List.of(widget.notes) : <NoteEntity>[];
    widget.vaultSession.addListener(_sessionChanged);
    if (widget.vaultSession.unlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  void _sessionChanged() {
    if (!mounted) return;
    if (!widget.vaultSession.unlocked) {
      _refreshSequence++;
      _notes.clear();
      _searchCtrl.clear();
    } else {
      _refresh();
    }
    setState(() {});
  }

  Future<void> _refresh() async {
    if (!widget.vaultSession.unlocked) return;
    final repo = ref.read(noteRepoProvider);
    final authorization = ref.read(noteAuthorizationProvider);
    final generation = authorization.generation;
    final sequence = ++_refreshSequence;
    bool current() =>
        mounted &&
        widget.vaultSession.unlocked &&
        authorization.generation == generation &&
        _refreshSequence == sequence;
    try {
      final summaries = await repo.listNotes();
      final updated = <NoteEntity>[];
      for (final summary in summaries.where((note) => note.isLocked)) {
        if (!current()) return;
        try {
          final note = await repo.getNote(summary.id!);
          if (note != null) updated.add(note);
        } on NoteAccessDenied {
          // Skip locked note not authorized in this session
        } catch (_) {
          // Skip corrupt or unreadable note
        }
      }
      if (current()) {
        setState(() {
          _notes = updated;
          _loadFailed = false;
        });
      }
    } on NoteAccessDenied {
      // Revocation during a refresh must never publish the partial result.
    } catch (_) {
      if (current()) {
        setState(() {
          _notes.clear();
          _loadFailed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _captureProtection.releaseScope('locked_notes_page');
    widget.vaultSession.removeListener(_sessionChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<NoteEntity> _filtered() {
    var list = [..._notes];
    if (_showPinnedOnly) {
      list = list.where((n) => n.isPinned).toList();
    }
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (n) =>
                n.title.toLowerCase().contains(q) ||
                n.contentPlain.toLowerCase().contains(q),
          )
          .toList();
    }
    list.sort((a, b) {
      switch (_sort) {
        case SortOption.updated:
          return b.updatedAt.compareTo(a.updatedAt);
        case SortOption.created:
          return b.createdAt.compareTo(a.createdAt);
        case SortOption.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (!widget.vaultSession.unlocked) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Private Notes'),
          leading: Navigator.canPop(context)
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).pop(),
                )
              : null,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.22),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.shield_outlined,
                      size: 42,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Private Notes are locked',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your personal, sensitive notes are protected and only accessible to you.\nA quiet, protected space for your confidential reflections, sensitive journal entries, and private attachments.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.45,
                        ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => widget.vaultSession.ensureUnlocked(
                      context,
                      ref.read(lockServiceProvider),
                    ),
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Unlock'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Use PIN or Biometrics',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final items = _filtered();
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final pinned = items.where((n) => n.isPinned).toList();
    final unpinned = items.where((n) => !n.isPinned).toList();
    final hasSections = pinned.isNotEmpty &&
        unpinned.isNotEmpty &&
        !_showPinnedOnly &&
        _searchCtrl.text.trim().isEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _searchCtrl,
          focusNode: _searchFocus,
          decoration: InputDecoration(
            hintText: 'Search locked notes...',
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
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 10,
              horizontal: 12,
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          IconButton(
            tooltip: _isGrid ? 'Switch to list' : 'Switch to grid',
            icon: Icon(
              _isGrid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
            ),
            onPressed: () => setState(() => _isGrid = !_isGrid),
          ),
          IconButton(
            tooltip: _showPinnedOnly ? 'Show all' : 'Only pinned',
            icon: Icon(
              _showPinnedOnly ? Icons.push_pin : Icons.push_pin_outlined,
            ),
            onPressed: () => setState(() => _showPinnedOnly = !_showPinnedOnly),
          ),
          PopupMenuButton<SortOption>(
            tooltip: 'Sort options',
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: SortOption.updated,
                child: Text('Last updated'),
              ),
              PopupMenuItem(
                value: SortOption.created,
                child: Text('Created date'),
              ),
              PopupMenuItem(value: SortOption.title, child: Text('Title')),
            ],
          ),
          IconButton(
            tooltip: 'Lock private notes',
            icon: const Icon(Icons.lock_outline),
            onPressed: widget.vaultSession.relock,
          ),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Locked notes',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Your protected and personal notes.',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${items.length} items',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          selected: !_showPinnedOnly && _sort != SortOption.created,
                          label: const Text('All'),
                          onSelected: (_) {
                            setState(() {
                              _showPinnedOnly = false;
                              _sort = SortOption.updated;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: _showPinnedOnly,
                          label: const Text('Pinned'),
                          onSelected: (val) {
                            setState(() {
                              _showPinnedOnly = val;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: !_showPinnedOnly && _sort == SortOption.created,
                          label: const Text('Recent'),
                          onSelected: (_) {
                            setState(() {
                              _showPinnedOnly = false;
                              _sort = SortOption.created;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loadFailed)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: const Text('Unable to load private notes. Try again.'),
                ),
              ),
            )
          else if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _notes.isEmpty
                  ? _LockedEmpty(onCreateNote: _createPrivateNote)
                  : const Center(child: Text('No matching private notes')),
            )
          else if (hasSections) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Icon(Icons.push_pin, size: 14, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      'PINNED',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${pinned.length}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _isGrid
                ? SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isTablet ? 3 : 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.88,
                      ),
                      itemCount: pinned.length,
                      itemBuilder: (context, index) {
                        final note = pinned[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return OpenContainerWrapper(
                          note: note,
                          attachments: attachments,
                          heroTag: heroTag,
                          isList: false,
                          onChanged: _refresh,
                        );
                      },
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    sliver: SliverList.builder(
                      itemCount: pinned.length,
                      itemBuilder: (context, index) {
                        final note = pinned[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: OpenContainerWrapper(
                            note: note,
                            attachments: attachments,
                            heroTag: heroTag,
                            isList: true,
                            onChanged: _refresh,
                          ),
                        );
                      },
                    ),
                  ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      'ALL PRIVATE NOTES',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${unpinned.length}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _isGrid
                ? SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isTablet ? 3 : 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.88,
                      ),
                      itemCount: unpinned.length,
                      itemBuilder: (context, index) {
                        final note = unpinned[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return OpenContainerWrapper(
                          note: note,
                          attachments: attachments,
                          heroTag: heroTag,
                          isList: false,
                          onChanged: _refresh,
                        );
                      },
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    sliver: SliverList.builder(
                      itemCount: unpinned.length,
                      itemBuilder: (context, index) {
                        final note = unpinned[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: OpenContainerWrapper(
                            note: note,
                            attachments: attachments,
                            heroTag: heroTag,
                            isList: true,
                            onChanged: _refresh,
                          ),
                        );
                      },
                    ),
                  ),
          ] else ...[
            _isGrid
                ? SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isTablet ? 3 : 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.88,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final note = items[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return OpenContainerWrapper(
                          note: note,
                          attachments: attachments,
                          heroTag: heroTag,
                          isList: false,
                          onChanged: _refresh,
                        );
                      },
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                    sliver: SliverList.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final note = items[index];
                        final attachments = widget.attachmentsFor(note.id);
                        final heroTag = note.id == null
                            ? null
                            : 'locked-note-${note.id}';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: OpenContainerWrapper(
                            note: note,
                            attachments: attachments,
                            heroTag: heroTag,
                            isList: true,
                            onChanged: _refresh,
                          ),
                        );
                      },
                    ),
                  ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-create-private-note',
        onPressed: _createPrivateNote,
        icon: const Icon(Icons.add),
        label: const Text('New private note'),
      ),
    );
  }

  Future<void> _createPrivateNote() async {
    final repo = ref.read(noteRepoProvider);
    final id = await repo.createEmptyNote();
    if (!mounted) return;
    final ok = await ref.read(lockServiceProvider).authorizeNote(
      context: context,
      noteId: id,
      operation: NoteOperation.changeLock,
    );
    if (!ok) {
      await repo.deleteNote(id);
      return;
    }
    final note = await repo.getNote(id, operation: NoteOperation.changeLock);
    if (note == null) return;
    await repo.upsert(note.copyWith(isLocked: true));
    await ref.read(homeVmProvider).loadNotes();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteEditorScreen(noteId: id),
      ),
    );
    if (mounted) {
      await _refresh();
    }
  }
}

class OpenContainerWrapper extends ConsumerWidget {
  const OpenContainerWrapper({
    super.key,
    required this.note,
    required this.attachments,
    required this.heroTag,
    required this.onChanged,
    this.isList = true,
  });

  final NoteEntity note;
  final List<AttachmentEntity> attachments;
  final String? heroTag;
  final Future<void> Function() onChanged;
  final bool isList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bgPath = _firstImagePath(attachments);
    return NoteCard(
      note: note,
      category: note.category,
      updatedAt: note.updatedAt,
      attachments: attachments,
      heroTag: heroTag,
      backgroundImagePath: bgPath,
      privateAuthorization: ref.read(noteAuthorizationProvider),
      isList: isList,
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                NotePreviewScreen(noteId: note.id!, heroTag: heroTag),
          ),
        );
        await onChanged();
      },
      onLongPress: () async {
        final repo = ref.read(noteRepoProvider);
        if (!await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: context,
              noteId: note.id!,
              operation: NoteOperation.edit,
            )) {
          return;
        }
        final updated = note.copyWith(isPinned: !note.isPinned);
        await repo.upsert(updated);
        await ref.read(homeVmProvider).loadNotes();
        await onChanged();
      },
      onMore: () => _showPrivateNoteMenu(context, ref),
    );
  }

  Future<void> _showPrivateNoteMenu(BuildContext context, WidgetRef ref) async {
    final colors = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit note'),
              onTap: () async {
                Navigator.pop(ctx);
                if (!await ref.read(lockServiceProvider).authorizeNote(
                      context: context,
                      noteId: note.id!,
                      operation: NoteOperation.edit,
                    )) {
                  return;
                }
                if (!context.mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NoteEditorScreen(noteId: note.id!),
                  ),
                );
                await onChanged();
              },
            ),
            ListTile(
              leading: Icon(
                note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              ),
              title: Text(note.isPinned ? 'Unpin note' : 'Pin note'),
              onTap: () async {
                Navigator.pop(ctx);
                final repo = ref.read(noteRepoProvider);
                if (!await ref.read(lockServiceProvider).authorizeNote(
                      context: context,
                      noteId: note.id!,
                      operation: NoteOperation.edit,
                    )) {
                  return;
                }
                final updated = note.copyWith(isPinned: !note.isPinned);
                await repo.upsert(updated);
                await ref.read(homeVmProvider).loadNotes();
                await onChanged();
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Share note'),
              subtitle: const Text('Requires explicit authorization'),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await ref.read(lockServiceProvider).authorizeNote(
                      context: context,
                      noteId: note.id!,
                      operation: NoteOperation.share,
                    );
                if (!ok || !context.mounted) return;
                final text = note.title.isNotEmpty
                    ? '${note.title}\n\n${note.contentPlain}'
                    : note.contentPlain;
                await SharePlus.instance.share(
                  ShareParams(
                    text: text,
                    subject: note.title.isNotEmpty ? note.title : 'Private Note',
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_open_rounded),
              title: const Text('Move to Notes Library'),
              subtitle: const Text('Unlock and return to regular notes'),
              onTap: () async {
                Navigator.pop(ctx);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dlgCtx) => AlertDialog(
                    title: const Text('Move to Notes Library?'),
                    content: const Text(
                      'This note will no longer be locked or require PIN/biometrics to view.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dlgCtx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dlgCtx, true),
                        child: const Text('Move to Library'),
                      ),
                    ],
                  ),
                );
                if (confirmed != true || !context.mounted) return;
                final repo = ref.read(noteRepoProvider);
                final ok = await ref.read(lockServiceProvider).authorizeNote(
                      context: context,
                      noteId: note.id!,
                      operation: NoteOperation.changeLock,
                    );
                if (!ok || !context.mounted) return;
                final current = await repo.getNote(
                  note.id!,
                  operation: NoteOperation.changeLock,
                );
                if (current == null) return;
                await repo.upsert(current.copyWith(isLocked: false));
                await ref.read(homeVmProvider).loadNotes();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Note moved to Notes Library'),
                    ),
                  );
                }
                await onChanged();
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: colors.error),
              title: Text('Delete note', style: TextStyle(color: colors.error)),
              onTap: () async {
                Navigator.pop(ctx);
                final messenger = ScaffoldMessenger.of(context);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dlgCtx) => AlertDialog(
                    title: const Text('Delete private note?'),
                    content: const Text(
                      'This will permanently remove the note and all its attachments.',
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
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                final repo = ref.read(noteRepoProvider);
                if (context.mounted) {
                  final ok = await ref.read(lockServiceProvider).authorizeNote(
                        context: context,
                        noteId: note.id!,
                        operation: NoteOperation.delete,
                      );
                  if (!ok) return;
                }
                await repo.deleteNote(note.id!);
                try {
                  await ref.read(homeVmProvider).loadNotes();
                } catch (_) {}
                if (messenger.mounted) {
                  messenger.clearSnackBars();
                  messenger.showSnackBar(
                    SnackBar(
                      content: const Text('Private note deleted'),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () async {
                          await repo.restoreDeletedNote(note.id!);
                          try {
                            await ref.read(homeVmProvider).loadNotes();
                          } catch (_) {}
                          await onChanged();
                        },
                      ),
                    ),
                  );
                }
                await onChanged();
              },
            ),
          ],
        ),
      ),
    ),
  );
  }
}

class _LockedEmpty extends StatelessWidget {
  const _LockedEmpty({this.onCreateNote});

  final VoidCallback? onCreateNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.18),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 36,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  'Your vault is empty',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Lock private notes from the editor to keep them protected behind biometric security or PIN.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              if (onCreateNote != null) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onCreateNote,
                  icon: const Icon(Icons.add),
                  label: const Text('Create private note'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String? _firstImagePath(List<AttachmentEntity> attachments) {
  for (final a in attachments) {
    final ext = a.extension.toLowerCase();
    if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext)) {
      return a.localPath;
    }
  }
  return null;
}
