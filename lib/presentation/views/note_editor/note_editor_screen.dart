import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chewie/chewie.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_sound/flutter_sound.dart' as fs;
import 'package:image_picker/image_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/services/capture_protection_service.dart';
import '../../../core/services/note_authorization.dart';
import '../../view_models/di.dart';
import '../../view_models/app_settings_vm.dart';
import '../../view_models/tasks_vm.dart';
import '../../widgets/canvas_scaffold.dart';
import '../../widgets/motion_aware_pickers.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../tasks/task_editor_screen.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  final int? noteId;
  final String? heroTag;
  const NoteEditorScreen({super.key, this.noteId, this.heroTag});

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _titleController = TextEditingController();
  final _editorFocusNode = FocusNode();
  final _editorScrollController = ScrollController();
  String _lastTitle = '';

  late quill.QuillController _quillController;
  StreamSubscription<quill.DocChange>? _documentChanges;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocking = false;
  bool _isLocked = false;
  bool _isPinned = false;
  bool _sheetOpen = false;
  bool _convertingToTask = false;
  bool _isLoadingAttachments = false;
  bool _attachmentsReady = true;
  bool _saveFailed = false;
  bool _missingMedia = false;
  int _editRevision = 0;
  Future<void>? _saveInFlight;
  bool _dirty = false;
  bool _hydrating = false;
  DateTime? _lastSavedAt;
  Timer? _autoSaveTimer;

  final List<_AttachmentDraft> _attachments = [];
  final List<String> _categories = const ["Personal", "Work", "Ideas"];
  String _selectedCategory = "Personal";
  final ImagePicker _imagePicker = ImagePicker();
  final fs.FlutterSoundRecorder _recorder = fs.FlutterSoundRecorder();
  bool _recorderReady = false;
  bool _isRecording = false;
  final Map<String, String> _thumbnailCache = {};

  NoteEntity? _loadedNote;
  late final CaptureProtectionService _captureProtection;

  String get _captureScope => 'private_note_editor_${widget.noteId ?? hashCode}';

  @override
  void initState() {
    super.initState();
    _captureProtection = ref.read(captureProtectionProvider);
    _quillController = quill.QuillController(
      document: quill.Document(),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _documentChanges = _quillController.document.changes.listen(
      (_) => _handleEdited(),
    );
    _titleController.addListener(_handleTitleChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
    });
  }

  @override
  void dispose() {
    _captureProtection.releaseScope(_captureScope);
    _thumbnailCache.clear();
    unawaited(_documentChanges?.cancel());
    _titleController.dispose();
    _editorFocusNode.dispose();
    _editorScrollController.dispose();
    _quillController.dispose();
    _autoSaveTimer?.cancel();
    // ignore: discarded_futures
    _recorder.closeRecorder();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final repo = ref.read(noteRepoProvider);
    _hydrating = true;

    if (widget.noteId == null) {
      _loadedNote = null;
      _titleController.text = '';
      _lastTitle = '';
      _dirty = false;
      _replaceQuillController(
        quill.QuillController(
          document: quill.Document(),
          selection: const TextSelection.collapsed(offset: 0),
        ),
      );
      setState(() => _isLoading = false);
      _hydrating = false;
      return;
    }

    final authorized = await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: widget.noteId!,
          operation: NoteOperation.edit,
        );
    if (!authorized) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final note = await repo.getNote(
      widget.noteId!,
      operation: NoteOperation.edit,
    );
    if (!mounted) return;

    if (note == null) {
      _loadedNote = null;
      setState(() => _isLoading = false);
      _hydrating = false;
      return;
    }

    if (note.isLocked) {
      await _captureProtection.acquireScope(_captureScope);
      if (!mounted) return;
    }

    _loadedNote = note;
    _attachmentsReady = false;
    _titleController.text = note.title;
    _lastTitle = note.title;
    _selectedCategory = note.category.isNotEmpty ? note.category : "Personal";
    _isLocked = note.isLocked;
    _isPinned = note.isPinned;

    final doc = await _loadDocumentAsync(note.contentJson);
    if (!mounted) return;
    _replaceQuillController(
      quill.QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 0),
      ),
    );
    _dirty = false;
    _hydrating = false;

    if (!mounted) return;

    setState(() => _isLoading = false);

    // Defer attachment loading until after first paint to keep UI responsive.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAttachmentsLazy(note.id!);
    });
  }

  void _handleTitleChanged() {
    if (_hydrating || !mounted) return;
    if (_titleController.text == _lastTitle) return;
    _lastTitle = _titleController.text;
    _handleEdited();
  }

  void _handleEdited() {
    if (_hydrating || !mounted) return;
    _editRevision++;
    if (!_dirty) {
      setState(() => _dirty = true);
    }
    _queueAutoSave();
  }

  void _queueAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), () async {
      if (!mounted ||
          _isSaving ||
          _isLocking ||
          _isLocked ||
          !_dirty ||
          !_attachmentsReady) {
        return;
      }
      if (_shouldSkipAutoSave()) return;
      await _save(fromAuto: true);
    });
  }

  bool _shouldSkipAutoSave() {
    final hasTitle = _titleController.text.trim().isNotEmpty;
    final hasBody = _quillController.document.toPlainText().trim().isNotEmpty;
    return !hasTitle && !hasBody && _attachments.isEmpty;
  }

  String _formatEditedDate(BuildContext context, DateTime dt) {
    final localizations = MaterialLocalizations.of(context);
    final dateStr = localizations.formatMediumDate(dt);
    final timeStr = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(dt));
    return 'Edited $dateStr · $timeStr';
  }

  Widget _buildSaveStatus(ColorScheme colors, TextTheme textTheme) {
    String? label;
    Color? bg;
    Color? fg;
    Widget? iconWidget;

    if (_isSaving) {
      label = 'Saving...';
      bg = colors.primaryContainer.withValues(alpha: 0.7);
      fg = colors.onPrimaryContainer;
      iconWidget = SizedBox(
        width: 12,
        height: 12,
        child: CircularProgressIndicator(
          strokeWidth: 1.8,
          valueColor: AlwaysStoppedAnimation<Color>(fg),
        ),
      );
    } else if (_saveFailed) {
      label = 'Save failed';
      bg = colors.errorContainer;
      fg = colors.onErrorContainer;
      iconWidget = Icon(Icons.error_outline_rounded, size: 14, color: fg);
    } else if (_dirty) {
      label = 'Unsaved';
      bg = colors.surfaceContainerHighest.withValues(alpha: 0.6);
      fg = colors.onSurfaceVariant;
      iconWidget = Icon(Icons.edit_note_rounded, size: 15, color: fg);
    } else if (_lastSavedAt != null) {
      label = _missingMedia ? 'Saved; attachment unavailable' : 'Saved';
      bg = colors.secondaryContainer.withValues(alpha: 0.6);
      fg = colors.onSecondaryContainer;
      iconWidget = Icon(
        Icons.check_circle_outline_rounded,
        size: 14,
        color: fg,
      );
    }

    if (label == null || bg == null || fg == null || iconWidget == null) {
      return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Note status: $label',
      child: AnimatedSwitcher(
        duration: AppMotion.effective(context, AppMotion.fast),
        child: Container(
          key: ValueKey(label),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadii.xlRadius,
            border: Border.all(color: fg.withValues(alpha: 0.15), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _replaceQuillController(quill.QuillController next) {
    unawaited(_documentChanges?.cancel());
    _quillController.dispose();
    _quillController = next;
    _documentChanges = next.document.changes.listen((_) => _handleEdited());
  }

  Future<quill.Document> _loadDocumentAsync(String? contentJson) {
    // Offload JSON parsing to a background isolate to keep the UI thread smooth.
    return compute(_decodeDocument, contentJson);
  }

  static quill.Document _decodeDocument(String? contentJson) {
    try {
      if (contentJson == null || contentJson.trim().isEmpty) {
        return quill.Document();
      }
      final decoded = jsonDecode(contentJson);
      if (decoded is List) {
        return quill.Document.fromJson(decoded);
      }
      return quill.Document();
    } catch (_) {
      return quill.Document();
    }
  }

  Future<void> _loadAttachmentsLazy(int noteId) async {
    if (!mounted) return;
    setState(() => _isLoadingAttachments = true);
    final repo = ref.read(noteRepoProvider);
    try {
      final atts = await repo.listAttachments(noteId);
      if (!mounted) return;
      setState(() {
        _attachments
          ..clear()
          ..addAll(atts.map((a) => _AttachmentDraft.fromEntity(a)));
        _isLoadingAttachments = false;
        _attachmentsReady = true;
      });
      if (_dirty) _queueAutoSave();
      for (final draft in _attachments) {
        _warmThumbnail(draft);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingAttachments = false;
          _saveFailed = true;
        });
      }
    }
  }

  Future<void> _initRecorder() async {
    try {
      await _recorder.openRecorder();
      if (mounted) {
        setState(() => _recorderReady = true);
      }
    } catch (_) {
      if (mounted) setState(() => _recorderReady = false);
    }
  }

  Future<void> _addAttachmentDraft(
    _AttachmentDraft draft, {
    bool simulateUpload = false,
  }) async {
    setState(() {
      _attachments.add(draft);
      _dirty = true;
      _editRevision++;
    });
    if (draft.isVideo) {
      _warmThumbnail(draft);
    }
    if (simulateUpload) {
      _simulateUpload(draft);
    } else {
      setState(() => draft.progress = 1);
    }
    _queueAutoSave();
  }

  void _simulateUpload(_AttachmentDraft draft) {
    draft.progress = max(draft.progress, 0.08);
    draft.uploading = true;
    Timer.periodic(const Duration(milliseconds: 140), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        draft.progress = (draft.progress + 0.2).clamp(0, 1);
        if (draft.progress >= 1) {
          draft.uploading = false;
          timer.cancel();
        }
      });
    });
  }

  Future<void> _warmThumbnail(_AttachmentDraft draft) async {
    if (!draft.isVideo || draft.thumbnailPath != null) return;
    final existing = _thumbnailCache[draft.localPath];
    if (existing != null && File(existing).existsSync()) {
      setState(() => draft.thumbnailPath = existing);
      return;
    }
    if (!File(draft.localPath).existsSync()) return;
    final dir = await getTemporaryDirectory();
    final thumb = await VideoThumbnail.thumbnailFile(
      video: draft.localPath,
      imageFormat: ImageFormat.JPEG,
      maxHeight: 260,
      quality: 55,
      thumbnailPath: dir.path,
    );
    if (thumb != null && mounted) {
      _thumbnailCache[draft.localPath] = thumb;
      setState(() => draft.thumbnailPath = thumb);
    }
  }

  Future<void> _pickAttachments() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: false,
    );
    if (result == null) return;

    final files = result.files.where((f) => f.path != null).toList();
    if (files.isEmpty) return;

    for (final f in files) {
      final ext = (f.extension ?? '').toLowerCase();
      final draft = _AttachmentDraft(
        localPath: f.path!,
        name: f.name,
        extension: ext,
        type: _AttachmentDraft.inferType(ext),
        sizeBytes: f.size,
        progress: 0,
      );
      await _addAttachmentDraft(draft, simulateUpload: true);
    }
  }

  Future<_AttachmentDraft?> _draftFromXFile(
    XFile file, {
    String? typeOverride,
  }) async {
    try {
      final size = await file.length();
      final ext = file.path.split('.').last.toLowerCase();
      return _AttachmentDraft(
        localPath: file.path,
        name: file.name,
        extension: ext,
        type: typeOverride ?? _AttachmentDraft.inferType(ext),
        sizeBytes: size,
        progress: 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickImage({bool fromCamera = false}) async {
    final picked = await _imagePicker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 82,
    );
    if (picked == null) return;
    final draft = await _draftFromXFile(picked, typeOverride: 'image');
    if (draft != null) {
      await _addAttachmentDraft(draft, simulateUpload: true);
    }
  }

  Future<void> _pickVideo({bool fromCamera = false}) async {
    final picked = await _imagePicker.pickVideo(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxDuration: const Duration(minutes: 5),
    );
    if (picked == null) return;
    final draft = await _draftFromXFile(picked, typeOverride: 'video');
    if (draft != null) {
      await _addAttachmentDraft(draft, simulateUpload: true);
    }
  }

  // ignore: unused_element
  Future<void> _recordAudioFlow() async {
    if (!_recorderReady) {
      await _initRecorder();
    }
    if (!_recorderReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone unavailable')),
          snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
        );
      }
      return;
    }
    if (!mounted) return;

    String? path;
    Duration elapsed = Duration.zero;
    Timer? ticker;
    bool started = false;

    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> start() async {
              if (started) return;
              started = true;
              final dir = await getTemporaryDirectory();
              path =
                  '${dir.path}/note-audio-${DateTime.now().millisecondsSinceEpoch}.aac';
              await _recorder.startRecorder(
                toFile: path,
                codec: fs.Codec.aacADTS,
              );
              setSheetState(() => _isRecording = true);
              ticker = Timer.periodic(
                const Duration(seconds: 1),
                (_) =>
                    setSheetState(() => elapsed += const Duration(seconds: 1)),
              );
            }

            start();

            Future<void> stop() async {
              await _recorder.stopRecorder();
              ticker?.cancel();
              setSheetState(() => _isRecording = false);
              if (ctx.mounted) Navigator.pop(ctx);
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isRecording ? 'Recording...' : 'Preparing recorder',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _formatDuration(elapsed),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: stop,
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop & attach'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await _recorder.stopRecorder();
                      ticker?.cancel();
                      path = null;
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    ticker?.cancel();
    _isRecording = false;

    if (path != null && File(path!).existsSync()) {
      final size = await File(path!).length();
      final name = path!.split(Platform.pathSeparator).last;
      final draft = _AttachmentDraft(
        localPath: path!,
        name: name,
        extension: 'aac',
        type: 'audio',
        sizeBytes: size,
        progress: 0,
      );
      await _addAttachmentDraft(draft, simulateUpload: true);
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _sheetIcon({
    required BuildContext context,
    required IconData icon,
    bool enabled = true,
    bool selected = false,
  }) {
    final theme = Theme.of(context);
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final duration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 150);

    final bgColor = !enabled
        ? theme.colorScheme.surfaceContainer
        : selected
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHigh;

    final iconColor = !enabled
        ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.38)
        : selected
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.primary;

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: duration,
        child: Icon(
          icon,
          key: ValueKey('${icon.codePoint}_${enabled}_$selected'),
          size: 20,
          color: iconColor,
        ),
      ),
    );
  }

  Future<void> _showAttachmentSourceSheet() async {
    if (_sheetOpen || _isLocked) return;
    _sheetOpen = true;
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) {
        final sheetTheme = Theme.of(ctx);
        var actionDispatched = false;
        void dispatchAction(VoidCallback fn) {
          if (actionDispatched) return;
          actionDispatched = true;
          Navigator.pop(ctx);
          fn();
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
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Insert',
                      style: sheetTheme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: sheetTheme.colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'Close insert sheet',
                      onPressed: () {
                        if (actionDispatched) return;
                        actionDispatched = true;
                        Navigator.pop(ctx);
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.insert_drive_file_outlined,
                  ),
                  title: Text(
                    'Files',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'PDF, docs, zips',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () => dispatchAction(_pickAttachments),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(context: ctx, icon: Icons.photo_outlined),
                  title: Text(
                    'Photo from gallery',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Choose from device photo gallery',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () => dispatchAction(_pickImage),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.videocam_outlined,
                  ),
                  title: Text(
                    'Video from gallery',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Choose from device video library',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () => dispatchAction(_pickVideo),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.camera_alt_outlined,
                  ),
                  title: Text(
                    'Capture photo',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Take photo with camera',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () =>
                      dispatchAction(() => _pickImage(fromCamera: true)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.mic_none_outlined,
                    enabled: false,
                  ),
                  title: Text(
                    'Audio recording unavailable',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.5,
                      ),
                    ),
                  ),
                  subtitle: Text(
                    'Unavailable in this preview',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.5,
                      ),
                    ),
                  ),
                  enabled: false,
                  onTap: null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.check_box_outlined,
                  ),
                  title: Text(
                    'Checklist',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Insert an interactive checklist item',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () => dispatchAction(_toggleChecklist),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.link_rounded,
                  ),
                  title: Text(
                    'Link',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Attach a URL to selected text',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: sheetTheme.colorScheme.outlineVariant,
                  ),
                  onTap: () => dispatchAction(_addLink),
                ),
              ),
            ],
          ),
        );
      },
    );
    _sheetOpen = false;
  }

  Future<void> _toggleLock() async {
    if (_isLocking || _isSaving || _isLoading) return;
    _autoSaveTimer?.cancel();
    setState(() => _isLocking = true);
    try {
      final repo = ref.read(noteRepoProvider);
      // Allocate only an empty shell before authentication. Canceled setup never
      // persists the private draft's title, body or attachments as an open note.
      if (_loadedNote?.id == null) {
        final id = await repo.createEmptyNote(category: _selectedCategory);
        _loadedNote = await repo.getNote(id);
      }
      if (!mounted ||
          !await ref
              .read(lockServiceProvider)
              .authorizeNote(
                context: context,
                noteId: _loadedNote!.id!,
                operation: NoteOperation.changeLock,
              )) {
        return;
      }
      if (mounted) {
        setState(() {
          _isLocked = !_isLocked;
          _dirty = true;
          _editRevision++;
        });
      }
    } finally {
      if (mounted) setState(() => _isLocking = false);
    }
  }

  Future<void> _save({bool fromAuto = false}) {
    if (_saveInFlight != null) return _saveInFlight!;
    if (_isLocking || _isLoading || !_attachmentsReady) return Future.value();
    final pending = _performSave(fromAuto: fromAuto);
    _saveInFlight = pending;
    return pending.whenComplete(() {
      _saveInFlight = null;
    });
  }

  Future<void> _performSave({required bool fromAuto}) async {
    setState(() {
      _isSaving = true;
      _saveFailed = false;
    });
    try {
      if (_loadedNote?.id != null &&
          !await ref
              .read(lockServiceProvider)
              .authorizeNote(
                context: context,
                noteId: _loadedNote!.id!,
                operation: _loadedNote!.isLocked != _isLocked
                    ? NoteOperation.changeLock
                    : NoteOperation.edit,
              )) {
        return;
      }
      if (!mounted) return;
      final revision = _editRevision;
      final attachments = _attachments
          .map((draft) => draft.copyWith())
          .toList();
      final repo = ref.read(noteRepoProvider);
      final deltaJson = jsonEncode(
        _quillController.document.toDelta().toJson(),
      );
      final plain = _quillController.document.toPlainText().trim();
      final now = DateTime.now();

      final draft = (_loadedNote == null)
          ? NoteEntity(
              id: null,
              title: _titleController.text.trim(),
              category: _selectedCategory,
              isLocked: _isLocked,
              isPinned: _isPinned,
              contentJson: deltaJson,
              contentPlain: plain,
              updatedAt: now,
              createdAt: now,
            )
          : _loadedNote!.copyWith(
              title: _titleController.text.trim(),
              category: _selectedCategory,
              isLocked: _isLocked,
              isPinned: _isPinned,
              contentJson: deltaJson,
              contentPlain: plain,
              updatedAt: now,
            );

      final savedId = await repo.saveNoteWithAttachments(
        draft,
        attachments
            .asMap()
            .entries
            .map(
              (entry) => entry.value.toEntity(
                noteId: draft.id ?? 0,
                sortIndex: entry.key,
              ),
            )
            .toList(),
      );
      if (mounted) _loadedNote = draft.copyWith(id: savedId);
      final persisted = await repo.listAttachments(savedId);
      var missingMedia = false;
      for (final attachment in persisted) {
        if (!await File(attachment.localPath).exists()) missingMedia = true;
      }
      if (!mounted) return;
      // Update only paths from the committed snapshot; preserve newer edits.
      for (var i = 0; i < attachments.length && i < persisted.length; i++) {
        final current = _attachments.indexWhere(
          (a) => a.key == attachments[i].key,
        );
        if (current >= 0) {
          _attachments[current] = _attachments[current].copyWith(
            localPath: persisted[i].localPath,
          );
        }
      }

      if (!mounted) return;

      _loadedNote = draft.copyWith(id: savedId);
      _lastTitle = _titleController.text;
      setState(() {
        _dirty = revision != _editRevision;
        _lastSavedAt = DateTime.now();
        _missingMedia = missingMedia;
      });
      if (!fromAuto && !_dirty) {
        HapticFeedback.lightImpact();
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _dirty = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        if (_dirty && !_saveFailed) _queueAutoSave();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    const maxContentWidth = 760.0;
    final defaultGutter = width >= 600 ? AppSpacing.xxl : AppSpacing.lg;
    final gutter = width > (maxContentWidth + defaultGutter * 2)
        ? (width - maxContentWidth) / 2
        : defaultGutter;

    final slivers = _isLoading
        ? const [SliverToBoxAdapter(child: _EditorSkeleton())]
        : <Widget>[
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(gutter, 10, gutter, 6),
                child: Row(
                  children: _categories.map((c) {
                    final selected = c == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: selected,
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? colors.onPrimaryContainer
                              : colors.onSurfaceVariant,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        selectedColor: colors.primaryContainer,
                        backgroundColor: colors.surfaceContainerLow,
                        side: BorderSide(
                          color: selected
                              ? colors.primary.withValues(alpha: 0.2)
                              : colors.outlineVariant.withValues(alpha: 0.35),
                          width: 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.smRadius,
                        ),
                        showCheckmark: false,
                        onSelected: (_) {
                          if (_selectedCategory != c) {
                            setState(() => _selectedCategory = c);
                            _handleEdited();
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
                child: TextField(
                  controller: _titleController,
                  autofocus: widget.noteId == null,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: null,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    letterSpacing: -0.4,
                    height: 1.33,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Title',
                    hintStyle: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant.withValues(alpha: 0.45),
                      letterSpacing: -0.4,
                      height: 1.33,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                ),
              ),
            ),
            if (_loadedNote != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter, 6, gutter, 2),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 13,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.65),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _formatEditedDate(context, _loadedNote!.updatedAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.7,
                            ),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 10)),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: RepaintBoundary(
                  child: _EditorCard(
                    locked: _isLocked,
                    quillController: _quillController,
                    focusNode: _editorFocusNode,
                    scrollController: _editorScrollController,
                    fontSizeScale: settings.fontSizeScale,
                    color: colors.surface,
                    lockedContainerColor: colors.surfaceContainerLow,
                    outlineColor: colors.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Attachments',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: _showAttachmentSourceSheet,
                      icon: const Icon(Icons.attach_file, size: 18),
                      label: const Text('Add'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoadingAttachments)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: gutter,
                    vertical: 8,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Loading attachments...',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_attachments.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(gutter - 4, 4, gutter - 4, 24),
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: _attachments.length,
                    onReorderItem: (oldIndex, newIndex) {
                      setState(() {
                        final item = _attachments.removeAt(oldIndex);
                        _attachments.insert(newIndex, item);
                        _dirty = true;
                        _editRevision++;
                      });
                      HapticFeedback.selectionClick();
                      _queueAutoSave();
                    },
                    itemBuilder: (context, index) {
                      final a = _attachments[index];
                      return Dismissible(
                        key: ValueKey('att-${a.key}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          alignment: Alignment.centerRight,
                          child: Icon(
                            Icons.delete_outline,
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                        ),
                        onDismissed: (_) {
                          setState(() {
                            _attachments.removeAt(index);
                            _dirty = true;
                            _editRevision++;
                          });
                          HapticFeedback.mediumImpact();
                          _queueAutoSave();
                        },
                        child: _AttachmentTile(
                          key: ValueKey(a.key),
                          draft: a,
                          index: index,
                          onPreview: () => _openAttachmentDraft(a),
                          onLongPress: () => _showAttachmentContext(a, index),
                        ),
                      );
                    },
                  ),
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ];

    final page = CanvasScaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: _handleBackButton,
        ),
        title: _buildSaveStatus(colors, theme.textTheme),
        actions: [
          IconButton(
            tooltip: _isPinned ? 'Unpin note' : 'Pin note',
            icon: Icon(_isPinned ? Icons.push_pin : Icons.push_pin_outlined),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _isLoading || _isLocked
                ? null
                : () {
                    setState(() => _isPinned = !_isPinned);
                    _handleEdited();
                  },
          ),
          IconButton(
            tooltip: _isLocked ? 'Unlock' : 'Lock',
            icon: Icon(_isLocked ? Icons.lock : Icons.lock_open),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _toggleLock,
          ),
          IconButton(
            tooltip: _isLocked
                ? 'Locked notes cannot be converted to tasks'
                : 'Convert to task',
            icon: const Icon(Icons.add_task_outlined),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: (_isLoading || _isLocked || _convertingToTask)
                ? null
                : _convertToTask,
          ),
          IconButton(
            tooltip: 'Note options',
            icon: const Icon(Icons.more_vert),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _isLoading ? null : _showNoteOptions,
          ),
          const SizedBox(width: 4),
        ],
      ),
      slivers: slivers,
      bottomBar: _isLocked
          ? null
          : _BottomToolbar(
              controller: _quillController,
              onInsert: _showAttachmentSourceSheet,
              onLink: _addLink,
              onToggleChecklist: _toggleChecklist,
              onDismissKeyboard: () {
                FocusManager.instance.primaryFocus?.unfocus();
              },
            ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final ok = await _confirmExit();
        if (!mounted) return;
        if (ok && navigator.canPop()) {
          navigator.pop(false);
        }
      },
      child: page,
    );
  }

  Future<void> _showAttachmentContext(_AttachmentDraft draft, int index) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('Preview'),
              onTap: () {
                Navigator.pop(ctx);
                _openAttachmentDraft(draft);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () async {
                Navigator.pop(ctx);
                final next = await _promptRename(draft.name);
                if (next != null && next.trim().isNotEmpty) {
                  setState(() {
                    _attachments[index] = draft.copyWith(name: next.trim());
                    _dirty = true;
                    _editRevision++;
                  });
                  _queueAutoSave();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _attachments.removeAt(index);
                  _dirty = true;
                  _editRevision++;
                });
                _queueAutoSave();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _promptRename(String current) async {
    final controller = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      builder: (ctx) => AlertDialog(
        title: const Text('Rename attachment'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'New name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAttachmentDraft(_AttachmentDraft draft) async {
    if (_loadedNote?.id != null &&
        !await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: context,
              noteId: _loadedNote!.id!,
              operation: NoteOperation.attachment,
            )) {
      return;
    }
    if (!mounted) return;
    if (!File(draft.localPath).existsSync()) return;
    final ext = draft.extension;
    if (_AttachmentTile._isImageExt(ext)) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(draft.name)),
            backgroundColor: Colors.black,
            body: Center(
              child: InteractiveViewer(
                child: Image.file(File(draft.localPath)),
              ),
            ),
          ),
        ),
      );
    } else if (ext == 'pdf') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              _PdfAttachmentViewer(path: draft.localPath, title: draft.name),
        ),
      );
    } else if (draft.isVideo) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              _VideoPlayerScreen(path: draft.localPath, title: draft.name),
        ),
      );
    } else if (draft.isAudio) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              _AudioPlayerScreen(path: draft.localPath, title: draft.name),
        ),
      );
    } else {
      await OpenFile.open(draft.localPath);
    }
  }

  Future<void> _handleBackButton() async {
    final ok = await _confirmExit();
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (ok && navigator.canPop()) {
      navigator.pop(false);
    }
  }

  Future<bool> _confirmExit() async {
    await _saveInFlight;
    if (!mounted) return false;
    if (_dirty && !_isLocked && !_saveFailed && !_shouldSkipAutoSave()) {
      await _save(fromAuto: true);
      if (!mounted) return false;
    }
    if (_dirty && !_isSaving) {
      final decision =
          await showDialog<bool>(
            context: context,
            animationStyle: AppMotion.reducedMotionOverride(context),
            builder: (ctx) => AlertDialog(
              title: const Text('Discard changes?'),
              content: const Text(
                'You have unsaved edits. Save before leaving?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Discard'),
                ),
                FilledButton(
                  onPressed: () async {
                    Navigator.pop(ctx, false);
                    await _save();
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ) ??
          false;
      return decision;
    }
    return true;
  }

  Future<void> _addLink() async {
    final selection = _quillController.selection;
    if (selection.isCollapsed) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select text first to add a link'),
            behavior: SnackBarBehavior.floating,
          ),
          snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
        );
      }
      return;
    }

    final url = await showDialog<String>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Insert link'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'https://example.com'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (url != null && url.isNotEmpty) {
      _quillController.formatSelection(quill.LinkAttribute(url));
    }
  }

  Future<void> _showNoteOptions() async {
    if (_sheetOpen) return;
    _sheetOpen = true;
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
        var actionDispatched = false;
        void popAction(String act) {
          if (actionDispatched) return;
          actionDispatched = true;
          Navigator.pop(ctx, act);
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
                subtitle: Text(
                  _loadedNote == null
                      ? 'New note'
                      : _formatEditedDate(ctx, _loadedNote!.updatedAt),
                  style: sheetTheme.textTheme.bodySmall?.copyWith(
                    color: sheetTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Close note options',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () {
                    if (actionDispatched) return;
                    actionDispatched = true;
                    Navigator.pop(ctx);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(context: ctx, icon: Icons.check_rounded),
                  title: Text(
                    'Save',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Save current note edits to device storage',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => popAction('save'),
                ),
              ),
              if (!_isLocked)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: _sheetIcon(
                      context: ctx,
                      icon: Icons.category_outlined,
                    ),
                    title: Text(
                      'Change category',
                      style: sheetTheme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: sheetTheme.colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      _selectedCategory,
                      style: sheetTheme.textTheme.bodySmall?.copyWith(
                        color: sheetTheme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: sheetTheme.colorScheme.outlineVariant,
                    ),
                    onTap: () => popAction('category'),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: _isLocked
                        ? Icons.lock_open_outlined
                        : Icons.lock_outline,
                  ),
                  title: Text(
                    _isLocked ? 'Unlock' : 'Lock',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    _isLocked
                        ? 'Remove protection from note'
                        : 'Require biometrics or PIN to view',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => popAction('lock'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.ios_share_outlined,
                  ),
                  title: Text(
                    'Share',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Share note as text or PDF',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => popAction('share'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.picture_as_pdf_outlined,
                  ),
                  title: Text(
                    'Export PDF',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Print or save note as PDF',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => popAction('export_pdf'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: _sheetIcon(
                    context: ctx,
                    icon: Icons.notifications_outlined,
                  ),
                  title: Text(
                    'Reminder',
                    style: sheetTheme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: sheetTheme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Schedule a notification for this note',
                    style: sheetTheme.textTheme.bodySmall?.copyWith(
                      color: sheetTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () => popAction('reminder'),
                ),
              ),
              if (_loadedNote?.id != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: sheetTheme.colorScheme.errorContainer
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: sheetTheme.colorScheme.onErrorContainer,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Delete',
                      style: sheetTheme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: sheetTheme.colorScheme.error,
                      ),
                    ),
                    subtitle: Text(
                      'Permanently remove this note',
                      style: sheetTheme.textTheme.bodySmall?.copyWith(
                        color: sheetTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    onTap: () => popAction('delete'),
                  ),
                ),
            ],
          ),
        );
      },
    );
    _sheetOpen = false;
    if (!mounted) return;
    if (action == 'save') await _save(fromAuto: false);
    if (action == 'lock') await _toggleLock();
    if (action == 'share') await _shareNote();
    if (action == 'export_pdf') await _exportPdf();
    if (action == 'reminder') await _setReminder();
    if (action == 'delete') await _deleteNote();
    if (action == 'category') {
      if (!mounted) return;
      final category = await showModalBottomSheet<String>(
        context: context,
        sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: theme.colorScheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTopRadius,
        ),
        builder: (ctx) {
          final subTheme = Theme.of(ctx);
          final disableMotion = MediaQuery.disableAnimationsOf(ctx);
          final duration = disableMotion
              ? Duration.zero
              : const Duration(milliseconds: 150);
          var actionDispatched = false;
          void selectCategory(String cat) {
            if (actionDispatched) return;
            actionDispatched = true;
            Navigator.pop(ctx, cat);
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Change category',
                        style: subTheme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: subTheme.colorScheme.onSurface,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        tooltip: 'Close category selection',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () {
                          if (actionDispatched) return;
                          actionDispatched = true;
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                ),
                for (final c in _categories)
                  () {
                    final isSelected = c == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        selectedTileColor: subTheme.colorScheme.primaryContainer
                            .withValues(alpha: 0.3),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        leading: _sheetIcon(
                          context: ctx,
                          icon: Icons.folder_outlined,
                          selected: isSelected,
                        ),
                        title: Text(
                          c,
                          style: subTheme.textTheme.bodyLarge?.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: subTheme.colorScheme.onSurface,
                          ),
                        ),
                        trailing: AnimatedSwitcher(
                          duration: duration,
                          child: isSelected
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  key: const ValueKey(
                                    'category_selected_check',
                                  ),
                                  color: subTheme.colorScheme.primary,
                                  size: 22,
                                )
                              : const SizedBox(
                                  key: ValueKey('category_unselected_check'),
                                  width: 22,
                                  height: 22,
                                ),
                        ),
                        selected: isSelected,
                        onTap: () => selectCategory(c),
                      ),
                    );
                  }(),
              ],
            ),
          );
        },
      );
      if (category != null && mounted) {
        setState(() => _selectedCategory = category);
        _handleEdited();
      }
    }
  }

  void _toggleChecklist() {
    if (_isLocked) return;
    final attrs = _quillController.getSelectionStyle().attributes;
    final currentList = attrs[quill.Attribute.list.key]?.value;
    final isChecklist =
        currentList == quill.Attribute.unchecked.value ||
        currentList == quill.Attribute.checked.value;
    if (isChecklist) {
      _quillController.formatSelection(
        quill.Attribute.clone(quill.Attribute.unchecked, null),
      );
    } else {
      _quillController.formatSelection(quill.Attribute.unchecked);
    }
  }

  Future<void> _convertToTask() async {
    if (_convertingToTask || _isLoading) return;
    if (_isLocked || (_loadedNote?.isLocked ?? false)) {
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
      final existingId = _loadedNote?.id ?? widget.noteId;
      if (existingId != null) {
        final authorized = await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: context,
              noteId: existingId,
              operation: NoteOperation.edit,
            );
        if (!authorized || !mounted) return;
      }

      _autoSaveTimer?.cancel();
      if (_saveInFlight != null) {
        await _saveInFlight;
        if (!mounted) return;
      }

      if (_dirty || _loadedNote?.id == null) {
        if (_shouldSkipAutoSave() && _loadedNote?.id == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Add a title or note content before converting to a task.',
                ),
                behavior: SnackBarBehavior.floating,
              ),
              snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
            );
          }
          return;
        }
        await _save(fromAuto: true);
        if (!mounted) return;
      }

      final persistedNoteId = _loadedNote?.id;
      if (_saveFailed || persistedNoteId == null || persistedNoteId <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not save note before converting. Please try again.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
            snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
          );
        }
        return;
      }

      // Re-verify lock state after save.
      if (_isLocked || (_loadedNote?.isLocked ?? false)) return;

      final plainText = _quillController.document.toPlainText().trim();
      final titleText = _titleController.text.trim();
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
            noteId: persistedNoteId,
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
      if (mounted) {
        setState(() => _convertingToTask = false);
      }
    }
  }

  Future<bool> _ensureSavedForAction(NoteOperation operation) async {
    final existingId = _loadedNote?.id ?? widget.noteId;
    if (existingId != null) {
      final authorized = await ref
          .read(lockServiceProvider)
          .authorizeNote(
            context: context,
            noteId: existingId,
            operation: operation,
          );
      if (!authorized || !mounted) return false;
    }
    _autoSaveTimer?.cancel();
    if (_saveInFlight != null) await _saveInFlight;
    if (!mounted) return false;
    if (_dirty || _loadedNote?.id == null) {
      if (_shouldSkipAutoSave() && _loadedNote?.id == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Add a title or content first.'),
              behavior: SnackBarBehavior.floating,
            ),
            snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
          );
        }
        return false;
      }
      await _save(fromAuto: true);
    }
    return mounted && !_saveFailed && _loadedNote?.id != null;
  }

  Future<File?> _buildNotePdf() async {
    final note = _loadedNote;
    if (note == null || note.id == null) return null;
    if (!await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: note.id!,
          operation: NoteOperation.share,
        )) {
      return null;
    }
    final pdf = pw.Document();
    final title = _titleController.text.trim().isEmpty
        ? 'Untitled note'
        : _titleController.text.trim();
    final body = _quillController.document.toPlainText().trim();
    pdf.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(body.isEmpty ? 'No content' : body),
          ],
        ),
      ),
    );
    final dir = await getTemporaryDirectory();
    final safeName = title.replaceAll(RegExp(r'[^a-zA-Z0-9-_ ]'), '_');
    final file = File('${dir.path}/$safeName.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> _shareNote() async {
    if (!await _ensureSavedForAction(NoteOperation.share)) return;
    final pdfFile = await _buildNotePdf();
    if (pdfFile == null || !mounted) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(pdfFile.path)]));
  }

  Future<void> _exportPdf() async {
    if (!await _ensureSavedForAction(NoteOperation.export)) return;
    final note = _loadedNote;
    if (note == null || note.id == null) return;
    await Printing.layoutPdf(
      onLayout: (_) async {
        if (!await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: context,
              noteId: note.id!,
              operation: NoteOperation.export,
            )) {
          throw NoteAccessDenied();
        }
        final doc = pw.Document();
        final title = _titleController.text.trim().isEmpty
            ? 'Untitled note'
            : _titleController.text.trim();
        final body = _quillController.document.toPlainText().trim();
        doc.addPage(
          pw.Page(
            build: (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(body.isEmpty ? 'No content' : body),
              ],
            ),
          ),
        );
        return doc.save();
      },
    );
  }

  Future<void> _setReminder() async {
    if (!await _ensureSavedForAction(NoteOperation.edit)) return;
    final noteId = _loadedNote?.id;
    if (noteId == null || !mounted) return;

    final now = DateTime.now();
    final date = await showMotionAwareDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    final time = await showMotionAwareTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null || !mounted) return;

    final fireAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (fireAt.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reminder time must be in the future.'),
          behavior: SnackBarBehavior.floating,
        ),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
      return;
    }

    final reminders = await ref
        .read(reminderRepoProvider)
        .forOwner(ownerType: 'note', ownerId: noteId);
    for (final r in reminders) {
      final idInt = int.tryParse(r.notificationId ?? '') ?? r.id;
      await ref.read(notificationSyncServiceProvider).cancelReminder(idInt);
      await ref.read(reminderRepoProvider).delete(r.id);
    }

    final reminderId = await ref
        .read(reminderRepoProvider)
        .insert(ownerType: 'note', ownerId: noteId, fireAtUtc: fireAt.toUtc());
    final sync = ref.read(notificationSyncServiceProvider);
    try {
      await sync.scheduleReminder(
        Reminder(
          id: reminderId,
          ownerType: 'note',
          ownerId: noteId,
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
            behavior: SnackBarBehavior.floating,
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
      SnackBar(
        content: Text(sync.issue.value ?? 'Reminder saved for $label.'),
        behavior: SnackBarBehavior.floating,
      ),
      snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
    );
  }

  Future<void> _deleteNote() async {
    final noteId = _loadedNote?.id;
    if (noteId == null) return;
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
    final authorized = await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: noteId,
          operation: NoteOperation.delete,
        );
    if (!authorized || !mounted) return;
    await ref.read(noteRepoProvider).deleteNote(noteId);
    if (mounted) Navigator.of(context).pop(true);
  }
}

class _EditorCard extends StatelessWidget {
  const _EditorCard({
    required this.locked,
    required this.quillController,
    required this.focusNode,
    required this.scrollController,
    required this.fontSizeScale,
    required this.color,
    required this.lockedContainerColor,
    required this.outlineColor,
  });

  final bool locked;
  final quill.QuillController quillController;
  final FocusNode focusNode;
  final ScrollController scrollController;
  final double fontSizeScale;
  final Color color;
  final Color lockedContainerColor;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: locked ? lockedContainerColor : color,
        borderRadius: AppRadii.lgRadius,
        border: locked ? Border.all(color: outlineColor, width: 1) : null,
      ),
      constraints: const BoxConstraints(minHeight: 280),
      padding: EdgeInsets.symmetric(vertical: locked ? 16 : 4),
      child: Stack(
        children: [
          AbsorbPointer(
            absorbing: locked,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: _SettingsTextScaler(
                  systemScaler: MediaQuery.textScalerOf(context),
                  factor: fontSizeScale,
                ),
              ),
              child: quill.QuillEditor.basic(
                focusNode: focusNode,
                controller: quillController,
                scrollController: scrollController,
                config: const quill.QuillEditorConfig(
                  padding: EdgeInsets.fromLTRB(0, 4, 0, 16),
                  placeholder: 'Start typing...',
                  autoFocus: false,
                  expands: false,
                ),
              ),
            ),
          ),
          if (locked)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: lockedContainerColor.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        size: 36,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Locked note',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap lock icon above to view or edit',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Applies the app's editor scale on top of Android's accessibility scale.
class _SettingsTextScaler extends TextScaler {
  const _SettingsTextScaler({required this.systemScaler, required this.factor});

  final TextScaler systemScaler;
  final double factor;

  @override
  double scale(double fontSize) => systemScaler.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _SettingsTextScaler &&
      other.systemScaler == systemScaler &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(systemScaler, factor);
}

class _PdfAttachmentViewer extends StatelessWidget {
  const _PdfAttachmentViewer({required this.path, required this.title});

  final String path;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SfPdfViewer.file(File(path)),
    );
  }
}

class _VideoPlayerScreen extends StatefulWidget {
  const _VideoPlayerScreen({required this.path, required this.title});

  final String path;
  final String title;

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen> {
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

class _AudioPlayerScreen extends StatefulWidget {
  const _AudioPlayerScreen({required this.path, required this.title});

  final String path;
  final String title;

  @override
  State<_AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<_AudioPlayerScreen> {
  late final AudioPlayer _player;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _loading = true;
  bool _playing = false;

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
      if (mounted) setState(() => _position = Duration.zero);
    });
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = _duration.inMilliseconds == 0 ? 1 : _duration.inMilliseconds;
    final value = total == 0 ? 0.0 : _position.inMilliseconds / total;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Audio preview',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 24),
            Center(
              child: IconButton(
                iconSize: 62,
                color: colors.primary,
                icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle),
                onPressed: _loading
                    ? null
                    : () async {
                        if (_playing) {
                          await _player.pause();
                        } else {
                          await _player.resume();
                        }
                      },
              ),
            ),
            const SizedBox(height: 12),
            Slider(
              value: value.clamp(0.0, 1.0),
              onChanged: _loading || _duration.inMilliseconds == 0
                  ? null
                  : (v) => _player.seek(
                      Duration(
                        milliseconds: (_duration.inMilliseconds * v).round(),
                      ),
                    ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_formatTime(_position)),
                Text(_formatTime(_duration)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({
    super.key,
    required this.draft,
    required this.index,
    this.onPreview,
    this.onLongPress,
  });

  final _AttachmentDraft draft;
  final VoidCallback? onPreview;
  final VoidCallback? onLongPress;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isImage = _AttachmentTile._isImageExt(draft.extension);
    final hasThumb =
        draft.thumbnailPath != null &&
        draft.thumbnailPath!.isNotEmpty &&
        File(draft.thumbnailPath!).existsSync();
    final icon = _iconForExt(draft.extension);
    final sizeLabel = draft.sizeBytes != null
        ? _AttachmentDraft.formatSize(draft.sizeBytes!)
        : null;

    Widget preview;
    if (hasThumb) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(draft.thumbnailPath!),
          width: 60,
          height: 60,
          fit: BoxFit.cover,
        ),
      );
    } else if (isImage && File(draft.localPath).existsSync()) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(draft.localPath),
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          cacheWidth: 180,
        ),
      );
    } else {
      preview = Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: colors.onSurfaceVariant),
      );
    }

    return Material(
      key: key,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPreview,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              preview,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Chip(
                          label: Text(draft.type.toUpperCase()),
                          visualDensity: const VisualDensity(
                            horizontal: -2,
                            vertical: -2,
                          ),
                        ),
                        if (sizeLabel != null)
                          Chip(
                            label: Text(sizeLabel),
                            visualDensity: const VisualDensity(
                              horizontal: -2,
                              vertical: -2,
                            ),
                          ),
                      ],
                    ),
                    if (draft.progress < 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: draft.progress <= 0
                                    ? null
                                    : draft.progress,
                                minHeight: 6,
                                backgroundColor: colors.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  colors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              draft.uploading
                                  ? 'Uploading ${(draft.progress * 100).clamp(0, 100).toStringAsFixed(0)}%'
                                  : 'Processing…',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Text(
                      draft.extension.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Open',
                onPressed: onPreview,
                icon: const Icon(Icons.open_in_new_outlined),
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.drag_handle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isImageExt(String ext) =>
      const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext);

  static IconData _iconForExt(String ext) {
    if (_isImageExt(ext)) {
      return Icons.image_outlined;
    }
    if (ext == 'pdf') {
      return Icons.picture_as_pdf_outlined;
    }
    if (ext == 'mp3' || ext == 'wav' || ext == 'm4a' || ext == 'aac') {
      return Icons.audiotrack_outlined;
    }
    if (ext == 'mp4' || ext == 'mov' || ext == 'avi') {
      return Icons.videocam_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }
}

class _BottomToolbar extends StatefulWidget {
  const _BottomToolbar({
    required this.controller,
    required this.onInsert,
    required this.onLink,
    required this.onToggleChecklist,
    required this.onDismissKeyboard,
  });

  final quill.QuillController controller;
  final VoidCallback onInsert;
  final VoidCallback onLink;
  final VoidCallback onToggleChecklist;
  final VoidCallback onDismissKeyboard;

  @override
  State<_BottomToolbar> createState() => _BottomToolbarState();
}

class _BottomToolbarState extends State<_BottomToolbar> {
  bool _formattingMode = false;

  void _setFormattingMode(bool formatting) {
    if (_formattingMode == formatting) return;
    setState(() => _formattingMode = formatting);
  }

  Widget _wrapMode({required Key key, required bool active, required Widget child}) {
    return KeyedSubtree(
      key: key,
      child: ExcludeFocus(
        excluding: !active,
        child: IgnorePointer(
          ignoring: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = colors.onSurfaceVariant;
    final activeKey = ValueKey(_formattingMode ? 'format' : 'main');

    final mainBar = _wrapMode(
      key: const ValueKey('main'),
      active: !_formattingMode,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolbarButton(
              icon: Icons.add,
              tooltip: 'Insert',
              color: colors.primary,
              onTap: widget.onInsert,
            ),
            const SizedBox(width: 2),
            _ToolbarButton(
              icon: Icons.undo,
              tooltip: 'Undo',
              color: color,
              onTap: () {
                if (widget.controller.hasUndo) {
                  widget.controller.undo();
                }
              },
            ),
            _ToolbarButton(
              icon: Icons.redo,
              tooltip: 'Redo',
              color: color,
              onTap: () {
                if (widget.controller.hasRedo) {
                  widget.controller.redo();
                }
              },
            ),
            IconButton(
              tooltip: 'Format',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => _setFormattingMode(true),
              icon: Text(
                'Aa',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            _ToolbarButton(
              icon: Icons.keyboard_hide_outlined,
              tooltip: 'Dismiss keyboard',
              color: color,
              onTap: widget.onDismissKeyboard,
            ),
          ],
        ),
      ),
    );

    final formatBar = _wrapMode(
      key: const ValueKey('format'),
      active: _formattingMode,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolbarButton(
              icon: Icons.arrow_back,
              tooltip: 'Back to main toolbar',
              color: colors.primary,
              onTap: () => _setFormattingMode(false),
            ),
            _ToolbarButton(
              icon: Icons.format_bold,
              tooltip: 'Bold',
              color: color,
              onTap: () =>
                  widget.controller.formatSelection(quill.Attribute.bold),
            ),
            _ToolbarButton(
              icon: Icons.format_italic,
              tooltip: 'Italic',
              color: color,
              onTap: () =>
                  widget.controller.formatSelection(quill.Attribute.italic),
            ),
            _ToolbarButton(
              icon: Icons.format_underline,
              tooltip: 'Underline',
              color: color,
              onTap: () =>
                  widget.controller.formatSelection(quill.Attribute.underline),
            ),
            _ToolbarButton(
              icon: Icons.format_list_bulleted,
              tooltip: 'List',
              color: color,
              onTap: () {
                final attributes =
                    widget.controller.getSelectionStyle().attributes;
                if (attributes.containsKey(quill.Attribute.ul.key) &&
                    attributes[quill.Attribute.ul.key]?.value ==
                        quill.Attribute.ul.value) {
                  widget.controller.formatSelection(
                    quill.Attribute.clone(quill.Attribute.ul, null),
                  );
                } else {
                  widget.controller.formatSelection(quill.Attribute.ul);
                }
              },
            ),
            _ToolbarButton(
              icon: Icons.check_box_outlined,
              tooltip: 'Checklist',
              color: color,
              onTap: widget.onToggleChecklist,
            ),
            _ToolbarButton(
              icon: Icons.link,
              tooltip: 'Link',
              color: color,
              onTap: widget.onLink,
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          border: Border(
            top: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
        ),
        child: AnimatedSwitcher(
          duration: AppMotion.effective(context, AppMotion.fast),
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                for (final prev in previousChildren)
                  ExcludeFocus(
                    excluding: prev.key != activeKey,
                    child: IgnorePointer(
                      ignoring: prev.key != activeKey,
                      child: ExcludeSemantics(
                        excluding: prev.key != activeKey,
                        child: prev,
                      ),
                    ),
                  ),
                if (currentChild != null) currentChild,
              ],
            );
          },
          child: _formattingMode ? formatBar : mainBar,
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: color),
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onTap,
    );
  }
}

class _EditorSkeleton extends StatelessWidget {
  const _EditorSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          ShimmerSkeleton(width: 200, height: 28),
          SizedBox(height: 12),
          ShimmerSkeleton(width: 140, height: 18),
          SizedBox(height: 20),
          ShimmerSkeleton(height: 200, borderRadius: 16),
          SizedBox(height: 20),
          ShimmerSkeleton(width: 100, height: 18),
          SizedBox(height: 12),
          ShimmerSkeleton(height: 72, borderRadius: 12),
        ],
      ),
    );
  }
}

class _AttachmentDraft {
  final int? id;
  final String key;
  final String localPath;
  final String extension;
  final String type;
  final int? sizeBytes;
  double progress;
  bool uploading;
  String name;
  String? thumbnailPath;

  _AttachmentDraft({
    this.id,
    required this.localPath,
    required this.name,
    required this.extension,
    required this.type,
    this.sizeBytes,
    this.progress = 1,
    this.uploading = false,
    this.thumbnailPath,
    String? keyOverride,
  }) : key =
           keyOverride ??
           '${DateTime.now().microsecondsSinceEpoch}_${name.hashCode}';

  static _AttachmentDraft fromEntity(AttachmentEntity e) => _AttachmentDraft(
    id: e.id,
    localPath: e.localPath,
    name: e.name,
    extension: e.extension.toLowerCase(),
    type: e.type,
    sizeBytes: (() {
      try {
        return File(e.localPath).lengthSync();
      } catch (_) {
        return null;
      }
    })(),
    progress: 1,
  );

  _AttachmentDraft copyWith({
    String? localPath,
    String? name,
    double? progress,
    bool? uploading,
    String? thumbnailPath,
    int? sizeBytes,
  }) => _AttachmentDraft(
    id: id,
    localPath: localPath ?? this.localPath,
    name: name ?? this.name,
    extension: extension,
    type: type,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    progress: progress ?? this.progress,
    uploading: uploading ?? this.uploading,
    thumbnailPath: thumbnailPath ?? this.thumbnailPath,
    keyOverride: key,
  );

  AttachmentEntity toEntity({required int noteId, required int sortIndex}) =>
      AttachmentEntity(
        id: id,
        noteId: noteId,
        name: name,
        localPath: localPath,
        extension: extension,
        type: type,
        sortIndex: sortIndex,
        mime: null,
      );

  static String inferType(String ext) {
    if (_AttachmentTile._isImageExt(ext)) {
      return 'image';
    }
    if (ext == 'pdf') {
      return 'pdf';
    }
    if (ext == 'mp3' || ext == 'wav' || ext == 'm4a' || ext == 'aac') {
      return 'audio';
    }
    if (_videoExts.contains(ext)) {
      return 'video';
    }
    return 'file';
  }

  bool get isVideo => _videoExts.contains(extension) || type == 'video';
  bool get isAudio =>
      type == 'audio' || const {'mp3', 'wav', 'm4a', 'aac'}.contains(extension);

  static const Set<String> _videoExts = {'mp4', 'mov', 'avi', 'mkv'};

  static String formatSize(int bytes) {
    const kb = 1024;
    const mb = kb * 1024;
    if (bytes < kb) return '$bytes B';
    if (bytes < mb) return '${(bytes / kb).toStringAsFixed(1)} KB';
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }
}
