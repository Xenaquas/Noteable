import 'dart:convert';
import 'dart:io';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file/open_file.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/services/note_share_archive.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:video_player/video_player.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../../core/services/capture_protection_service.dart';
import '../../../core/services/note_authorization.dart';
import '../../view_models/di.dart';
import '../../view_models/tasks_vm.dart';
import '../../widgets/motion_aware_pickers.dart';
import '../note_editor/note_editor_screen.dart';
import '../tasks/task_editor_screen.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../../core/constants/app_tokens.dart';

class NotePreviewScreen extends ConsumerStatefulWidget {
  const NotePreviewScreen({super.key, required this.noteId, this.heroTag});

  final int noteId;
  final String? heroTag;

  static void clearSensitiveCaches() {
    _ThumbCache.clear();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  @visibleForTesting
  static int get debugThumbnailCacheLength => _ThumbCache.debugLength;

  @visibleForTesting
  static int get debugThumbnailCacheBytes => _ThumbCache.debugBytes;

  @visibleForTesting
  static Future<Uint8List?> debugGetThumbnail(
    String path, {
    required NoteAuthorization authorization,
    required int noteId,
    required bool isLocked,
    Future<Uint8List?> Function(String path)? loader,
  }) => _ThumbCache.get(
    path,
    authorization: authorization,
    noteId: noteId,
    isLocked: isLocked,
    loader: loader,
  );

  @override
  ConsumerState<NotePreviewScreen> createState() => _NotePreviewScreenState();
}

class _NotePreviewScreenState extends ConsumerState<NotePreviewScreen> {
  bool _loading = true;
  bool _convertingToTask = false;
  bool _updatingMeta = false;
  NoteEntity? _note;
  List<AttachmentEntity> _attachments = const [];
  quill.QuillController? _controller;
  final FocusNode _readOnlyFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late final CaptureProtectionService _captureProtection;
  late final NoteAuthorization _authorization;

  String get _captureScope => 'private_note_preview_${widget.noteId}';

  @override
  void initState() {
    super.initState();
    _captureProtection = ref.read(captureProtectionProvider);
    _authorization = ref.read(noteAuthorizationProvider);
    _authorization.addListener(_onAuthorizationChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _onAuthorizationChanged() {
    final note = _note;
    if (note == null || !note.isLocked) return;
    if (!_authorization.allows(widget.noteId, NoteOperation.read)) {
      _ThumbCache.clearForGeneration(_authorization.generation - 1);
      for (final a in _attachments) {
        PaintingBinding.instance.imageCache.evict(FileImage(File(a.localPath)));
      }
      if (mounted) {
        setState(() {
          _note = null;
          _attachments = const [];
          _controller?.dispose();
          _controller = null;
        });
      }
      _captureProtection.releaseScope(_captureScope);
    }
  }

  @override
  void dispose() {
    _authorization.removeListener(_onAuthorizationChanged);
    _captureProtection.releaseScope(_captureScope);
    _controller?.dispose();
    _readOnlyFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(noteRepoProvider);
    final authorized = await ref
        .read(lockServiceProvider)
        .authorizeNote(context: context, noteId: widget.noteId);
    if (!authorized) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final note = await repo.getNote(widget.noteId);

    if (!mounted) return;
    if (note == null) {
      setState(() => _loading = false);
      return;
    }

    if (note.isLocked) {
      await _captureProtection.acquireScope(_captureScope);
      if (!mounted) return;
    }

    final attachments = await repo.listAttachments(note.id!);
    final doc = await _decodeDocument(note.contentJson);
    final controller = quill.QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );

    if (!mounted) return;
    setState(() {
      _note = note;
      _attachments = attachments;
      _controller?.dispose();
      _controller = controller;
      _loading = false;
    });
  }

  Future<quill.Document> _decodeDocument(String? json) async {
    return compute(_decodeDoc, json);
  }

  static quill.Document _decodeDoc(String? json) {
    try {
      if (json == null || json.isEmpty) {
        return quill.Document();
      }
      return quill.Document.fromJson(jsonDecode(json));
    } catch (_) {
      return quill.Document()..insert(0, '');
    }
  }

  Future<void> _share() async {
    if (_note == null) return;
    await _shareOptions();
  }

  Future<void> _print() async {
    if (_note == null) return;
    if (!await _authorize(NoteOperation.export)) return;
    await Printing.layoutPdf(
      onLayout: (format) async {
        if (!await _authorize(NoteOperation.export)) throw NoteAccessDenied();
        final doc = pw.Document();
        doc.addPage(
          pw.Page(
            build: (context) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _note!.title,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(_note!.contentPlain),
              ],
            ),
          ),
        );
        return doc.save();
      },
    );
  }

  Future<void> _openEditor() async {
    if (_note == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            NoteEditorScreen(noteId: _note!.id, heroTag: widget.heroTag),
      ),
    );
    if (changed == true && mounted) {
      await _load();
    }
  }

  Future<void> _setReminder() async {
    final note = _note;
    if (note == null || note.id == null) return;
    final fireAt = await _pickReminderDateTime();
    if (fireAt == null) return;
    if (fireAt.isBefore(DateTime.now())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder time must be in the future.')),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
      return;
    }
    await _cancelNoteReminders(note.id!);
    final reminderId = await ref
        .read(reminderRepoProvider)
        .insert(
          ownerType: 'note',
          ownerId: note.id!,
          fireAtUtc: fireAt.toUtc(),
        );
    final sync = ref.read(notificationSyncServiceProvider);
    try {
      await sync.scheduleReminder(
        Reminder(
          id: reminderId,
          ownerType: 'note',
          ownerId: note.id!,
          fireAt: fireAt.toUtc(),
          status: kReminderScheduled,
          notificationId: null,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        ),
        title: 'Note reminder',
        body: 'A note reminder is due. Open the app to view it.',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Reminder saved; notification synchronization needs retry in Notification Center.',
            ),
          ),
          snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
        );
      }
      return;
    }
    if (!mounted) return;
    final label =
        '${fireAt.month}/${fireAt.day} ${TimeOfDay.fromDateTime(fireAt).format(context)}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(sync.issue.value ?? 'Reminder saved for $label.')),
      snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
    );
  }

  Future<DateTime?> _pickReminderDateTime() async {
    final now = DateTime.now();
    final date = await showMotionAwareDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (date == null) return null;
    if (!mounted) return null;
    final time = await showMotionAwareTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _cancelNoteReminders(int noteId) async {
    final reminders = await ref
        .read(reminderRepoProvider)
        .forOwner(ownerType: 'note', ownerId: noteId);
    for (final r in reminders) {
      final idInt = int.tryParse(r.notificationId ?? '') ?? r.id;
      await ref.read(notificationSyncServiceProvider).cancelReminder(idInt);
      await ref.read(reminderRepoProvider).delete(r.id);
    }
  }

  Future<void> _shareOptions() async {
    if (_note == null) return;
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Share as PDF (content only)'),
              onTap: () async {
                Navigator.pop(ctx);
                final file = await _buildPdf();
                if (file != null &&
                    mounted &&
                    await _authorize(NoteOperation.share)) {
                  // ignore: deprecated_member_use
                  await Share.shareXFiles([
                    XFile(file.path),
                  ], subject: _note!.title);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: const Text('Share with attachments (ZIP)'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final file = await _buildZip();
                  if (file != null &&
                      mounted &&
                      await _authorize(NoteOperation.share)) {
                    // ignore: deprecated_member_use
                    await Share.shareXFiles([
                      XFile(file.path),
                    ], subject: _note!.title);
                  }
                } catch (_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Sharing failed. Check that all attachments are available.',
                        ),
                      ),
                      snackBarAnimationStyle: AppMotion.reducedMotionOverride(
                        context,
                      ),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<File?> _buildPdf() async {
    if (_note == null) return null;
    if (!await _authorize(NoteOperation.share)) return null;
    final pdf = pw.Document();
    final text = _note!.contentPlain.trim().isEmpty
        ? 'No content'
        : _note!.contentPlain.trim();
    final updatedLabel =
        '${_note!.updatedAt.year}-${_note!.updatedAt.month.toString().padLeft(2, '0')}-${_note!.updatedAt.day.toString().padLeft(2, '0')}';
    pdf.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              _note!.title.isEmpty ? 'Untitled note' : _note!.title,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text('Category: ${_note!.category}'),
            pw.Text('Updated: $updatedLabel'),
            pw.SizedBox(height: 16),
            pw.Text(text),
          ],
        ),
      ),
    );
    final dir = await getTemporaryDirectory();
    if (!await _authorize(NoteOperation.share)) return null;
    final nameSafe = (_note!.title.isEmpty ? 'note' : _note!.title).replaceAll(
      RegExp(r'[^a-zA-Z0-9-_ ]'),
      '_',
    );
    final file = File('${dir.path}/$nameSafe.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<File?> _buildZip() async {
    if (_note == null) return null;
    final pdfFile = await _buildPdf();
    if (pdfFile == null) return null;
    final dir = await getTemporaryDirectory();
    if (!await _authorize(NoteOperation.share)) return null;
    final nameSafe = (_note!.title.isEmpty ? 'note' : _note!.title).replaceAll(
      RegExp(r'[^a-zA-Z0-9-_ ]'),
      '_',
    );
    final zipFile = await NoteShareArchive.create(
      pdf: pdfFile,
      attachments: [
        for (final a in _attachments) (path: a.localPath, name: a.name),
      ],
      destination: File(
        '${dir.path}/$nameSafe-${DateTime.now().millisecondsSinceEpoch}.zip',
      ),
    );
    if (!await _authorize(NoteOperation.share)) {
      await zipFile.delete();
      return null;
    }
    return zipFile;
  }

  Future<bool> _authorize(NoteOperation operation) => ref
      .read(lockServiceProvider)
      .authorizeNote(
        context: context,
        noteId: widget.noteId,
        operation: operation,
      );

  Future<void> _togglePin() async {
    final note = _note;
    if (note == null || note.id == null || _updatingMeta) return;
    setState(() => _updatingMeta = true);
    try {
      if (!await _authorize(NoteOperation.edit) || !mounted) return;
      final updated = note.copyWith(
        isPinned: !note.isPinned,
        updatedAt: DateTime.now(),
      );
      await ref
          .read(noteRepoProvider)
          .saveNoteWithAttachments(updated, _attachments);
      if (!mounted) return;
      setState(() => _note = updated);
    } finally {
      if (mounted) setState(() => _updatingMeta = false);
    }
  }

  Future<void> _toggleLock() async {
    final note = _note;
    if (note == null || note.id == null || _updatingMeta) return;
    setState(() => _updatingMeta = true);
    try {
      if (!await _authorize(NoteOperation.changeLock) || !mounted) return;
      final updated = note.copyWith(
        isLocked: !note.isLocked,
        updatedAt: DateTime.now(),
      );
      await ref
          .read(noteRepoProvider)
          .saveNoteWithAttachments(updated, _attachments);
      if (!mounted) return;
      setState(() => _note = updated);
    } finally {
      if (mounted) setState(() => _updatingMeta = false);
    }
  }

  Future<void> _convertToTask() async {
    final note = _note;
    if (note == null || _convertingToTask) return;
    if (note.isLocked) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Locked notes cannot be converted to unprotected tasks.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
          snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
        );
      }
      return;
    }

    setState(() => _convertingToTask = true);
    try {
      if (!await _authorize(NoteOperation.read) || !mounted) return;
      final noteId = note.id;
      if (noteId == null || noteId <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Note must be saved before converting to a task.'),
              behavior: SnackBarBehavior.floating,
            ),
            snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
          );
        }
        return;
      }

      final plainText = note.contentPlain.trim();
      final titleText = note.title.trim();
      final taskTitle = titleText.isNotEmpty
          ? titleText
          : (plainText.isNotEmpty
              ? plainText.split('\n').first.trim()
              : 'Untitled note task');
      final taskDescription =
          plainText.isNotEmpty && plainText != taskTitle ? plainText : null;

      final taskId = await ref
          .read(tasksVmProvider)
          .saveTask(
            title: taskTitle,
            description: taskDescription,
            noteId: noteId,
          );
      final createdTask = await ref.read(taskRepoProvider).getTask(taskId);
      if (createdTask == null) {
        throw StateError('Created task could not be loaded.');
      }

      if (!mounted) return;
      HapticFeedback.lightImpact();
      final navigator = Navigator.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Converted to task'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Edit',
            onPressed: () {
              navigator.push(
                MaterialPageRoute(
                  builder: (_) => TaskEditorScreen(task: createdTask),
                ),
              );
            },
          ),
        ),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Could not convert note to task. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(label: 'Retry', onPressed: _convertToTask),
        ),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
    } finally {
      if (mounted) setState(() => _convertingToTask = false);
    }
  }

  Future<void> _deleteNote() async {
    final note = _note;
    if (note == null || note.id == null) return;
    final confirmed =
        await showDialog<bool>(
          context: context,
          animationStyle: AppMotion.reducedMotionOverride(context),
          builder: (ctx) => AlertDialog(
            title: const Text('Delete note?'),
            content: const Text(
              'This note and its attachments will be permanently deleted.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    if (!await _authorize(NoteOperation.delete) || !mounted) return;
    await ref.read(noteRepoProvider).deleteNote(note.id!);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _showPreviewOptions() async {
    if (_note == null) return;
    final theme = Theme.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) {
        final sheetTheme = Theme.of(ctx);
        var dispatched = false;
        void popAction(String value) {
          if (dispatched) return;
          dispatched = true;
          Navigator.pop(ctx, value);
        }

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom:
                MediaQuery.viewInsetsOf(ctx).bottom +
                MediaQuery.paddingOf(ctx).bottom +
                16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 2,
                ),
                title: Text(
                  'Note options',
                  style: sheetTheme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: sheetTheme.colorScheme.onSurface,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Close note options',
                  onPressed: () {
                    if (dispatched) return;
                    dispatched = true;
                    Navigator.pop(ctx);
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () => popAction('edit'),
              ),
              ListTile(
                leading: const Icon(Icons.ios_share_outlined),
                title: const Text('Share'),
                onTap: () => popAction('share'),
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('Export PDF'),
                onTap: () => popAction('print'),
              ),
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Reminder'),
                onTap: () => popAction('reminder'),
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: sheetTheme.colorScheme.error,
                ),
                title: Text(
                  'Delete',
                  style: TextStyle(color: sheetTheme.colorScheme.error),
                ),
                onTap: () => popAction('delete'),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    if (action == 'edit') await _openEditor();
    if (action == 'share') await _share();
    if (action == 'print') await _print();
    if (action == 'reminder') await _setReminder();
    if (action == 'delete') await _deleteNote();
  }

  Future<void> _openAttachment(AttachmentEntity a) async {
    if (a.noteId != widget.noteId ||
        !await _authorize(NoteOperation.attachment) ||
        !mounted) {
      return;
    }
    final path = a.localPath;
    if (path.isEmpty || !File(path).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File not found')),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
      return;
    }
    final ext = a.extension.toLowerCase();
    if (_isImage(ext)) {
      _openImage(path, tag: 'att-${a.id}');
      return;
    }
    if (ext == 'pdf') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _PdfViewerScreen(path: path, title: a.name),
        ),
      );
      return;
    }
    if (_isVideo(ext)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _VideoPlayerPage(path: path, title: a.name),
        ),
      );
      return;
    }
    if (_isAudio(ext)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _AudioPlayerPage(path: path, title: a.name),
        ),
      );
      return;
    }
    OpenFile.open(path);
  }

  void _openImage(String path, {String? tag}) {
    showGeneralDialog(
      context: context,
      transitionDuration: AppMotion.effective(
        context,
        const Duration(milliseconds: 150),
      ),
      barrierLabel: 'image',
      barrierDismissible: true,
      pageBuilder: (_, __, ___) {
        return GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            color: Colors.black.withValues(alpha: 0.85),
            alignment: Alignment.center,
            child: Hero(
              tag: tag ?? path,
              child: InteractiveViewer(child: Image.file(File(path))),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          IconButton(
            tooltip: (_note?.isPinned ?? false) ? 'Unpin note' : 'Pin note',
            icon: Icon(
              (_note?.isPinned ?? false)
                  ? Icons.push_pin
                  : Icons.push_pin_outlined,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _note == null || _loading || _updatingMeta
                ? null
                : _togglePin,
          ),
          IconButton(
            tooltip: (_note?.isLocked ?? false) ? 'Unlock' : 'Lock',
            icon: Icon(
              (_note?.isLocked ?? false) ? Icons.lock : Icons.lock_open,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _note == null || _loading || _updatingMeta
                ? null
                : _toggleLock,
          ),
          IconButton(
            tooltip: (_note?.isLocked ?? false)
                ? 'Locked notes cannot be converted to tasks'
                : 'Convert to task',
            icon: const Icon(Icons.add_task_outlined),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _note == null ||
                    _loading ||
                    (_note?.isLocked ?? false) ||
                    _convertingToTask
                ? null
                : _convertToTask,
          ),
          IconButton(
            tooltip: 'Note options',
            icon: const Icon(Icons.more_vert),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _note == null || _loading ? null : _showPreviewOptions,
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: _note == null || _loading
          ? null
          : FloatingActionButton(
              onPressed: _openEditor,
              tooltip: 'Edit note',
              child: const Icon(Icons.edit),
            ),
      body: SafeArea(
        child: _loading
            ? const _PreviewSkeleton()
            : _note == null
            ? const Center(child: Text('Note not found'))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.heroTag != null)
                      Hero(
                        tag: widget.heroTag!,
                        flightShuttleBuilder: (_, animation, __, ___, ____) {
                          return FadeTransition(
                            opacity: animation.drive(
                              CurveTween(curve: Curves.easeInOut),
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                        child: _PreviewShell(
                          note: _note!,
                          attachments: _attachments,
                          controller: _controller!,
                          onAttachmentTap: _openAttachment,
                          focusNode: _readOnlyFocus,
                          scrollController: _scrollController,
                        ),
                      )
                    else
                      _PreviewShell(
                        note: _note!,
                        attachments: _attachments,
                        controller: _controller!,
                        onAttachmentTap: _openAttachment,
                        focusNode: _readOnlyFocus,
                        scrollController: _scrollController,
                      ),
                    if (_attachments.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _AttachmentPreviewList(
                        attachments: _attachments,
                        isLocked: _note!.isLocked,
                        onOpen: _openAttachment,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'Read-only mode. Tap Edit to modify this note.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  static bool _isImage(String ext) =>
      const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext);
  static bool _isVideo(String ext) =>
      const {'mp4', 'mov', 'avi', 'mkv'}.contains(ext);
  static bool _isAudio(String ext) =>
      const {'mp3', 'wav', 'm4a', 'aac'}.contains(ext);
}

class _ThumbCache {
  _ThumbCache._();

  static const int _maxEntries = 24;
  static const int _maxBytes = 8 * 1024 * 1024;
  static final Map<(String, int, int, int), Future<Uint8List?>> _cache = {};
  static final Map<(String, int, int, int), int> _sizes = {};
  static int _totalBytes = 0;

  static int get debugLength => _cache.length;
  static int get debugBytes => _totalBytes;

  static void _evictKey((String, int, int, int) key) {
    _cache.remove(key);
    final sz = _sizes.remove(key);
    if (sz != null) {
      _totalBytes -= sz;
    }
  }

  static void clear() {
    _cache.clear();
    _sizes.clear();
    _totalBytes = 0;
  }

  static void clearForGeneration(int generation) {
    final keys = _cache.keys.where((k) => k.$2 <= generation).toList();
    for (final k in keys) {
      _evictKey(k);
    }
  }

  static Future<Uint8List?> get(
    String path, {
    required NoteAuthorization authorization,
    required int noteId,
    required bool isLocked,
    Future<Uint8List?> Function(String path)? loader,
  }) {
    final file = File(path);
    if (!file.existsSync()) return Future.value(null);
    final stat = file.statSync();
    final gen = authorization.generation;
    final key = (path, gen, stat.modified.millisecondsSinceEpoch, stat.size);
    if (_cache.containsKey(key)) {
      final existing = _cache.remove(key)!;
      _cache[key] = existing;
      return existing;
    }
    while (_cache.length >= _maxEntries && _cache.isNotEmpty) {
      _evictKey(_cache.keys.first);
    }
    late final Future<Uint8List?> future;
    future = () async {
      if (!file.existsSync()) {
        _evictKey(key);
        return null;
      }
      if (isLocked && !authorization.allows(noteId, NoteOperation.attachment)) {
        _evictKey(key);
        return null;
      }
      final bytes = loader != null
          ? await loader(path)
          : await VideoThumbnail.thumbnailData(
              video: path,
              imageFormat: ImageFormat.JPEG,
              maxHeight: 160,
              quality: 55,
            );
      if (authorization.generation != gen ||
          (isLocked && !authorization.allows(noteId, NoteOperation.attachment))) {
        _evictKey(key);
        return null;
      }
      if (bytes != null) {
        if (bytes.length > _maxBytes) {
          _evictKey(key);
          return bytes;
        }
        if (_cache.containsKey(key)) {
          _sizes[key] = bytes.length;
          _totalBytes += bytes.length;
          while (_totalBytes > _maxBytes && _cache.length > 1) {
            final oldest = _cache.keys.first;
            if (oldest == key) break;
            _evictKey(oldest);
          }
        }
      }
      return bytes;
    }();
    _cache[key] = future;
    return future;
  }
}

class _PreviewShell extends StatelessWidget {
  const _PreviewShell({
    required this.note,
    required this.attachments,
    required this.controller,
    required this.onAttachmentTap,
    required this.focusNode,
    required this.scrollController,
  });

  final NoteEntity note;
  final List<AttachmentEntity> attachments;
  final quill.QuillController controller;
  final void Function(AttachmentEntity) onAttachmentTap;
  final FocusNode focusNode;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dateLabel =
        '${note.updatedAt.year}-${note.updatedAt.month.toString().padLeft(2, '0')}-${note.updatedAt.day.toString().padLeft(2, '0')}';

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  note.title.isEmpty ? 'Untitled' : note.title,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  note.category,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.lock_outline,
                size: 16,
                color: note.isLocked ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                note.isLocked ? 'Locked' : 'Unlocked',
                style: textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.schedule, size: 16, color: colors.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  dateLabel,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (attachments.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, chipConstraints) {
                final maxChipWidth = chipConstraints.maxWidth
                    .clamp(120.0, AppLayout.attachmentChipMaxWidth);
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: attachments
                      .map(
                        (a) => ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxChipWidth),
                          child: ActionChip(
                            label: Text(
                              _attachmentLabel(a),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                            avatar: Icon(
                              _attachmentIcon(a),
                              size: 18,
                              color: colors.primary,
                            ),
                            onPressed: () => onAttachmentTap(a),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 14),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: AbsorbPointer(
                child: quill.QuillEditor.basic(
                  focusNode: focusNode,
                  controller: controller,
                  scrollController: scrollController,
                  config: const quill.QuillEditorConfig(
                    padding: EdgeInsets.zero,
                    autoFocus: false,
                    expands: false,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _attachmentIcon(AttachmentEntity a) {
    final ext = a.extension.toLowerCase();
    if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext)) {
      return Icons.image_outlined;
    }
    if (ext == 'pdf') return Icons.picture_as_pdf_outlined;
    if (ext == 'mp3' || ext == 'wav' || ext == 'm4a') return Icons.audiotrack;
    if (ext == 'mp4' || ext == 'mov' || ext == 'avi') return Icons.videocam;
    return Icons.insert_drive_file_outlined;
  }

  String _attachmentLabel(AttachmentEntity a) {
    final ext = a.extension.toLowerCase();
    if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext)) {
      return 'Image';
    }
    if (ext == 'pdf') return 'PDF';
    if (ext == 'mp3' || ext == 'wav' || ext == 'm4a') return 'Audio';
    if (ext == 'mp4' || ext == 'mov' || ext == 'avi') return 'Video';
    return 'File';
  }
}

class _PdfViewerScreen extends StatelessWidget {
  const _PdfViewerScreen({required this.path, required this.title});

  final String path;
  final String title;

  Future<void> _openExternally(BuildContext context) async {
    final result = await OpenFile.open(path);
    if (!context.mounted) return;
    if (result.type != ResultType.done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message.isNotEmpty
                ? result.message
                : 'No PDF viewer app available on this device.',
          ),
        ),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: 0.55),
                    borderRadius: AppRadii.lgRadius,
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 36,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'PDF documents open safely in your device PDF viewer to keep NoteHaven lightweight and offline.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton.icon(
                  onPressed: () => _openExternally(context),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Open PDF'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, AppLayout.minTouchTarget),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoPlayerPage extends StatefulWidget {
  const _VideoPlayerPage({required this.path, required this.title});

  final String path;
  final String title;

  @override
  State<_VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<_VideoPlayerPage> {
  late final VideoPlayerController _controller;
  ChewieController? _chewie;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        _chewie = ChewieController(videoPlayerController: _controller);
        if (mounted) setState(() => _ready = true);
      });
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: _ready && _chewie != null
            ? Chewie(controller: _chewie!)
            : const CircularProgressIndicator(),
      ),
    );
  }
}

class _AudioPlayerPage extends StatelessWidget {
  const _AudioPlayerPage({required this.path, required this.title});

  final String path;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _AudioPreview(path: path, title: title),
      ),
    );
  }
}

class _AttachmentPreviewList extends StatelessWidget {
  const _AttachmentPreviewList({
    required this.attachments,
    required this.isLocked,
    required this.onOpen,
  });

  final List<AttachmentEntity> attachments;
  final bool isLocked;
  final void Function(AttachmentEntity) onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Attachments',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Column(
          children: attachments
              .map(
                (a) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _AttachmentCard(
                    entity: a,
                    isLocked: isLocked,
                    colors: colors,
                    onOpen: onOpen,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.entity,
    required this.isLocked,
    required this.colors,
    required this.onOpen,
  });

  final AttachmentEntity entity;
  final bool isLocked;
  final ColorScheme colors;
  final void Function(AttachmentEntity) onOpen;

  @override
  Widget build(BuildContext context) {
    final ext = entity.extension.toLowerCase();
    final isImage = const {'png', 'jpg', 'jpeg', 'gif', 'webp'}.contains(ext);
    final isVideo = const {'mp4', 'mov', 'avi'}.contains(ext);
    final isAudio = const {'mp3', 'wav', 'm4a'}.contains(ext);
    final isPdf = ext == 'pdf';

    Widget preview;
    if (isImage && File(entity.localPath).existsSync()) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(entity.localPath),
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      );
    } else if (isVideo && File(entity.localPath).existsSync()) {
      preview = FutureBuilder<Uint8List?>(
        future: _ThumbCache.get(
          entity.localPath,
          authorization: ProviderScope.containerOf(context).read(noteAuthorizationProvider),
          noteId: entity.noteId,
          isLocked: isLocked,
        ),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const AspectRatio(
              aspectRatio: 16 / 9,
              child: ShimmerSkeleton(),
            );
          }
          return Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  snap.data!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(12),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ],
          );
        },
      );
    } else if (isAudio) {
      preview = _AudioPreview(path: entity.localPath, title: entity.name);
    } else {
      preview = Container(
        height: 72,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              isPdf
                  ? Icons.picture_as_pdf_outlined
                  : isVideo
                  ? Icons.videocam_outlined
                  : isImage
                  ? Icons.image_outlined
                  : isAudio
                  ? Icons.audiotrack_outlined
                  : Icons.insert_drive_file_outlined,
              color: colors.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                entity.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      );
    }

    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onOpen(entity),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: preview,
              ),
              const SizedBox(height: 10),
              Text(
                entity.name,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                ext.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioPreview extends StatefulWidget {
  const _AudioPreview({required this.path, required this.title});

  final String path;
  final String title;

  @override
  State<_AudioPreview> createState() => _AudioPreviewState();
}

class _AudioPreviewState extends State<_AudioPreview> {
  late final AudioPlayer _player;
  bool _ready = false;
  bool _playing = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _init();
  }

  Future<void> _init() async {
    await _player.setSourceDeviceFile(widget.path);
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playing = state == PlayerState.playing);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.4)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _playing ? Icons.pause_circle : Icons.play_circle,
                  size: 34,
                  color: colors.primary,
                ),
                onPressed: !_ready
                    ? null
                    : () async {
                        if (_playing) {
                          await _player.pause();
                        } else {
                          await _player.resume();
                        }
                      },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Slider(
                  value: _duration.inMilliseconds == 0
                      ? 0.0
                      : (_position.inMilliseconds / _duration.inMilliseconds)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                  onChanged: !_ready || _duration.inMilliseconds == 0
                      ? null
                      : (v) => _player.seek(
                          Duration(
                            milliseconds: (_duration.inMilliseconds * v)
                                .round(),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewSkeleton extends StatelessWidget {
  const _PreviewSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerSkeleton(width: 160, height: 18),
            const SizedBox(height: 10),
            const ShimmerSkeleton(width: 80, height: 14),
            const SizedBox(height: 18),
            Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerSkeleton(width: 120, height: 16),
                  const SizedBox(height: 8),
                  const ShimmerSkeleton(width: 200, height: 14),
                  const SizedBox(height: 16),
                  const ShimmerSkeleton(height: 80),
                  const Spacer(),
                  const ShimmerSkeleton(width: 140, height: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
