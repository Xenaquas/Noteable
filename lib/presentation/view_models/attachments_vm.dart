import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/workspace_access.dart';
import '../../domain/entities/attachment_entity.dart';
import '../../domain/entities/note_entity.dart';
import '../../domain/repositories/note_repository.dart';
import '../../core/services/note_authorization.dart';
import 'di.dart';

enum AttachmentFilter { all, images, documents, audio, other, video }
enum AttachmentSort { newest, oldest, nameAz, nameZa, sizeDesc, sizeAsc }

extension AttachmentSortX on AttachmentSort {
  String get label {
    switch (this) {
      case AttachmentSort.newest:
        return 'Date (Newest)';
      case AttachmentSort.oldest:
        return 'Date (Oldest)';
      case AttachmentSort.nameAz:
        return 'Name (A–Z)';
      case AttachmentSort.nameZa:
        return 'Name (Z–A)';
      case AttachmentSort.sizeDesc:
        return 'Size (Largest)';
      case AttachmentSort.sizeAsc:
        return 'Size (Smallest)';
    }
  }
}

class AttachmentsViewModel extends ChangeNotifier {
  AttachmentsViewModel(this._noteRepo, this._authorization) {
    _changes = _noteRepo.changes.listen((_) => load());
    _authorization.addListener(_privacyChanged);
  }

  final NoteRepository _noteRepo;
  final NoteAuthorization _authorization;
  StreamSubscription<void>? _changes;
  bool _disposed = false;
  int _loadVersion = 0;

  void _privacyChanged() {
    load();
  }

  SharedPreferences? _prefs;
  static const _prefFilterKey = 'attachments_filter';
  static const _prefSortKey = 'attachments_sort';
  static const _prefViewModeKey = 'attachments_view_mode';

  bool _isGrid = false;
  bool get isGrid => _isGrid;

  void setViewMode({required bool isGrid}) {
    if (_isGrid == isGrid) return;
    _isGrid = isGrid;
    notifyListeners();
    _persistPrefs();
  }

  void toggleViewMode() {
    _isGrid = !_isGrid;
    notifyListeners();
    _persistPrefs();
  }

  bool _loading = false;
  bool get isLoading => _loading;

  AttachmentFilter _filter = AttachmentFilter.all;
  AttachmentFilter get filter => _filter;

  AttachmentSort _sort = AttachmentSort.newest;
  AttachmentSort get sort => _sort;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  final Map<String, int> _fileSizes = {};

  List<AttachmentEntity> _all = [];
  List<AttachmentEntity> get items => _applyFilters(
        _all.where((a) {
          final owner = _notesById[a.noteId];
          return owner != null &&
              (!owner.isLocked ||
                  _authorization.allows(a.noteId, NoteOperation.attachment));
        }).toList(),
      );

  Map<int, NoteEntity> _notesById = {};
  NoteEntity? noteFor(int id) => _notesById[id];

  int getFileSize(AttachmentEntity a) {
    if (_fileSizes.containsKey(a.localPath)) {
      return _fileSizes[a.localPath]!;
    }
    try {
      final file = File(a.localPath);
      if (file.existsSync()) {
        final len = file.lengthSync();
        _fileSizes[a.localPath] = len;
        return len;
      }
    } catch (_) {}
    _fileSizes[a.localPath] = 0;
    return 0;
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    if (_disposed) return;
    _loading = true;
    notifyListeners();
    try {
      await _loadPrefs();
      final attachments = await _noteRepo.listAllAttachments();
      final notes = await _noteRepo.listNotes();
      if (_disposed || version != _loadVersion) return;
      _all = attachments;
      _notesById = {for (final n in notes) n.id!: n};
      _fileSizes.clear();
      for (final a in attachments) {
        getFileSize(a);
      }
    } finally {
      _loading = false;
      if (!_disposed && version == _loadVersion) notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    final trimmed = query.trim().toLowerCase();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;
    notifyListeners();
  }

  void setFilter(AttachmentFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
    _persistPrefs();
  }

  void setSort(AttachmentSort sort) {
    if (_sort == sort) return;
    _sort = sort;
    notifyListeners();
    _persistPrefs();
  }

  Future<void> removeAttachment(AttachmentEntity attachment) async {
    final current = await _noteRepo.listAttachments(attachment.noteId);
    final updated = current
        .where((a) => a.id != attachment.id && a.localPath != attachment.localPath)
        .toList();
    await _noteRepo.replaceAttachments(
      noteId: attachment.noteId,
      attachments: updated,
    );
    await load();
  }

  List<AttachmentEntity> _applyFilters(List<AttachmentEntity> list) {
    Iterable<AttachmentEntity> view = list;

    if (_searchQuery.isNotEmpty) {
      view = view.where((a) {
        final nameMatch = a.name.toLowerCase().contains(_searchQuery);
        final extMatch = a.extension.toLowerCase().contains(_searchQuery);
        final note = _notesById[a.noteId];
        final noteMatch = note != null &&
            (note.title.toLowerCase().contains(_searchQuery) ||
                note.contentPlain.toLowerCase().contains(_searchQuery));
        return nameMatch || extMatch || noteMatch;
      });
    }

    switch (_filter) {
      case AttachmentFilter.images:
        view = view.where((a) => _isImage(a.extension));
        break;
      case AttachmentFilter.documents:
        view = view.where((a) => _isDocument(a.extension));
        break;
      case AttachmentFilter.audio:
        view = view.where((a) => _isAudio(a.extension));
        break;
      case AttachmentFilter.video:
        view = view.where((a) => _isVideo(a.extension));
        break;
      case AttachmentFilter.other:
        view = view.where((a) =>
            !_isImage(a.extension) &&
            !_isDocument(a.extension) &&
            !_isAudio(a.extension) &&
            !_isVideo(a.extension));
        break;
      case AttachmentFilter.all:
        break;
    }

    var sorted = view.toList();
    switch (_sort) {
      case AttachmentSort.newest:
        // Already newest-first from query.
        break;
      case AttachmentSort.oldest:
        sorted = sorted.reversed.toList();
        break;
      case AttachmentSort.nameAz:
        sorted.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case AttachmentSort.nameZa:
        sorted.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case AttachmentSort.sizeDesc:
        sorted.sort((a, b) => getFileSize(b).compareTo(getFileSize(a)));
        break;
      case AttachmentSort.sizeAsc:
        sorted.sort((a, b) => getFileSize(a).compareTo(getFileSize(b)));
        break;
    }
    return sorted;
  }

  bool _isImage(String ext) =>
      const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(ext.toLowerCase());
  bool _isDocument(String ext) =>
      const {'pdf', 'doc', 'docx', 'txt', 'md', 'rtf', 'odt', 'csv', 'xlsx', 'pptx', 'json', 'xml', 'epub', 'log'}.contains(ext.toLowerCase());
  bool _isAudio(String ext) =>
      const {'mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg', 'm4p'}.contains(ext.toLowerCase());
  bool _isVideo(String ext) =>
      const {'mp4', 'mov', 'avi', 'mkv', 'webm'}.contains(ext.toLowerCase());

  Future<void> _loadPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    final savedFilter = _prefs!.getString(_prefFilterKey);
    final savedSort = _prefs!.getString(_prefSortKey);
    if (savedFilter != null) {
      if (savedFilter == 'pdf') {
        _filter = AttachmentFilter.documents;
      } else {
        _filter = AttachmentFilter.values.firstWhere(
          (f) => f.name == savedFilter,
          orElse: () => AttachmentFilter.all,
        );
      }
    } else {
      _filter = AttachmentFilter.all;
    }
    if (savedSort != null) {
      _sort = AttachmentSort.values.firstWhere(
        (s) => s.name == savedSort,
        orElse: () => AttachmentSort.newest,
      );
    } else {
      _sort = AttachmentSort.newest;
    }
    final savedViewMode = _prefs!.getBool(_prefViewModeKey);
    if (savedViewMode != null) {
      _isGrid = savedViewMode;
    }
  }

  Future<void> _persistPrefs() => WorkspaceAccess.run(() async {
        if (_disposed) return;
        _prefs ??= await SharedPreferences.getInstance();
        if (_disposed) return;
        await _prefs!.setString(_prefFilterKey, _filter.name);
        await _prefs!.setString(_prefSortKey, _sort.name);
        await _prefs!.setBool(_prefViewModeKey, _isGrid);
      });

  @override
  void dispose() {
    _disposed = true;
    _changes?.cancel();
    _authorization.removeListener(_privacyChanged);
    super.dispose();
  }
}

final attachmentsVmProvider =
    ChangeNotifierProvider<AttachmentsViewModel>((ref) {
  return AttachmentsViewModel(
    ref.read(noteRepoProvider),
    ref.read(noteAuthorizationProvider),
  )..load();
});
