import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

typedef SnapshotRows = Map<String, List<Map<String, dynamic>>>;

/// Exact portable schema; device notification handles are deliberately omitted.
class WorkspaceSnapshot {
  WorkspaceSnapshot(
    this.tables,
    this.preferences,
    this.media, {
    this.legacy = false,
    this.scope = 'workspace',
  });
  final SnapshotRows tables;
  final Map<String, dynamic> preferences;
  final Map<String, Uint8List> media;
  final bool legacy;
  final String scope;
  static const maxRecords = 100000;
  static const maxFiles = 4096;
  static const maxMediaBytes = 40 * 1024 * 1024;
  static const maxSingleMediaBytes = 32 * 1024 * 1024;
  static const portablePreferences = {
    'theme_mode',
    'locale',
    'font_family',
    'font_size_scale',
    'canvas_color',
    'text_color',
    'highlight_color',
    'home_sort',
    'home_view_mode',
    'focus_sort',
    'attachments_filter',
    'attachments_sort',
  };
  static const schemas = <String, Map<String, String>>{
    'notes': {
      'id': 'id',
      'title': 's',
      'category': 's',
      'content_json': 's',
      'content_plain': 's',
      'is_locked': 'b',
      'is_pinned': 'b',
      'is_deleted': 'b',
      'created_at': 'ms',
      'updated_at': 'ms',
    },
    'attachments': {
      'id': 'id',
      'note_id': 'id',
      'type': 's',
      'path': 's',
      'name': '?s',
      'mime': '?s',
      'sort_index': 'i',
      'created_at': 'ms',
    },
    'tasks': {
      'id': 'id',
      'title': 's',
      'description': '?s',
      'is_completed': 'b',
      'priority': 'i',
      'sort_index': 'i',
      'due_at': '?ts',
      'reminder_at': '?ts',
      'recurrence_rule': '?s',
      'note_id': '?id',
      'created_at': 'ts',
      'updated_at': 'ts',
    },
    'task_subtasks': {
      'id': 'id',
      'task_id': 'id',
      'title': 's',
      'is_completed': 'b',
      'sort_index': 'i',
      'created_at': 'ts',
      'updated_at': 'ts',
    },
    'schedules': {
      'id': 'id',
      'title': 's',
      'description': '?s',
      'start_at': 'ts',
      'end_at': '?ts',
      'is_all_day': 'b',
      'recurrence_rule': '?s',
      'reminder_at': '?ts',
      'note_id': '?id',
      'location': '?s',
      'created_at': 'ts',
      'updated_at': 'ts',
    },
    'reminders': {
      'id': 'id',
      'owner_type': 's',
      'owner_id': 'id',
      'fire_at': 'ts',
      'status': 'i',
      'created_at': 'ts',
      'updated_at': 'ts',
    },
    'task_labels': {
      'id': 'id',
      'name': 's',
      'color': '?s',
      'created_at': 'ts',
      'updated_at': 'ts',
    },
    'task_label_links': {'task_id': 'id', 'label_id': 'id'},
  };

  Map<String, int> get counts =>
      tables.map((key, value) => MapEntry(key, value.length));
  int get mediaBytes =>
      media.values.fold(0, (total, bytes) => total + bytes.length);
  Iterable<int> get lockedIds => tables['notes']!
      .where((row) => row['is_locked'] == 1)
      .map((row) => row['id'] as int);
  static Future<String> sha(List<int> bytes) async => (await Sha256().hash(
    bytes,
  )).bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  static bool mediaPath(String path) =>
      RegExp(r'^media/[0-9a-f-]{36}\.[a-z0-9]{1,12}$').hasMatch(path);

  Future<Map<String, dynamic>> encode() async {
    validateRecords();
    final data = {'tables': tables, 'preferences': preferences};
    final files = <Map<String, dynamic>>[];
    for (final entry in media.entries) {
      files.add({
        'path': entry.key,
        'size': entry.value.length,
        'sha256': await sha(entry.value),
      });
    }
    return {
      'manifest': {
        'format': 'notehaven.workspace',
        'formatVersion': 1,
        'appVersion': '1.0.0+1',
        'schemas': {'notes': 2, 'productivity': 3},
        'createdUtc': DateTime.now().toUtc().toIso8601String(),
        'entities': counts,
        'dataSha256': await sha(utf8.encode(jsonEncode(data))),
        'files': files,
        'mediaBytes': mediaBytes,
        'preferenceCount': preferences.length,
        'scope': scope,
      },
      'data': data,
      'media': media.map((key, value) => MapEntry(key, base64Encode(value))),
    };
  }

  static Future<WorkspaceSnapshot> decode(Map<String, dynamic> payload) async {
    try {
      if (payload.length != 3) {
        throw const FormatException('Invalid snapshot structure.');
      }
      final manifest = payload['manifest'] as Map<String, dynamic>;
      final schema = manifest['schemas'] as Map<String, dynamic>;
      if (!{10, 11}.contains(manifest.length) ||
          (manifest.length == 11 && !manifest.containsKey('preferenceCount')) ||
          manifest['mediaBytes'] is! int ||
          (manifest['format'] != 'notehaven.workspace' &&
              manifest['format'] != 'noteable.workspace') ||
          manifest['formatVersion'] != 1 ||
          schema.length != 2 ||
          schema['notes'] != 2 ||
          schema['productivity'] != 3 ||
          !{'workspace', 'note'}.contains(manifest['scope']) ||
          manifest['appVersion'] is! String ||
          DateTime.tryParse(manifest['createdUtc'] as String)?.isUtc != true) {
        throw const FormatException('Unsupported snapshot version or schema.');
      }
      final data = payload['data'] as Map<String, dynamic>;
      if (data.length != 2 ||
          await sha(utf8.encode(jsonEncode(data))) != manifest['dataSha256']) {
        throw const FormatException('Snapshot record checksum mismatch.');
      }
      final tables = (data['tables'] as Map<String, dynamic>).map(
        (name, rows) => MapEntry(
          name,
          (rows as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList(),
        ),
      );
      final encodedMedia = payload['media'] as Map<String, dynamic>;
      final files = manifest['files'] as List;
      if (files.length > maxFiles || encodedMedia.length != files.length) {
        throw const FormatException('Invalid media count.');
      }
      final media = <String, Uint8List>{};
      var total = 0;
      for (final value in files) {
        final file = value as Map<String, dynamic>;
        final path = file['path'] as String;
        final size = file['size'];
        if (file.length != 3 ||
            !mediaPath(path) ||
            media.containsKey(path) ||
            size is! int ||
            size < 0 ||
            size > maxSingleMediaBytes ||
            encodedMedia[path] is! String) {
          throw const FormatException(
            'Unsafe, duplicate or malformed media entry.',
          );
        }
        if ((encodedMedia[path] as String).length > ((size + 2) ~/ 3) * 4 + 4) {
          throw const FormatException('Invalid media encoding size.');
        }
        total += size;
        if (total > maxMediaBytes) {
          throw const FormatException('Snapshot media limit exceeded.');
        }
        final bytes = base64Decode(encodedMedia[path] as String);
        if (bytes.length != size || await sha(bytes) != file['sha256']) {
          throw const FormatException('Attachment checksum mismatch.');
        }
        media[path] = bytes;
      }
      final snapshot = WorkspaceSnapshot(
        tables,
        Map<String, dynamic>.from(data['preferences'] as Map),
        media,
        scope: manifest['scope'] as String,
      );
      snapshot.validateRecords();
      if (manifest.containsKey('preferenceCount') &&
          (manifest['preferenceCount'] is! int ||
              manifest['preferenceCount'] != snapshot.preferences.length)) {
        throw const FormatException('Preference count mismatch.');
      }
      final counts = manifest['entities'] as Map<String, dynamic>;
      if (counts.length != schemas.length ||
          snapshot.counts.entries.any(
            (e) => counts[e.key] is! int || counts[e.key] != e.value,
          ) ||
          total != manifest['mediaBytes']) {
        throw const FormatException('Snapshot count or byte total mismatch.');
      }
      return snapshot;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Malformed workspace snapshot.');
    }
  }

  void validateRecords() {
    if (tables.length != schemas.length ||
        schemas.keys.any((name) => !tables.containsKey(name)) ||
        media.length > maxFiles ||
        mediaBytes > maxMediaBytes) {
      throw const FormatException('Unsupported tables or snapshot size.');
    }
    var total = 0;
    var encodedBudget =
        media.values.fold<int>(0, (n, b) => n + ((b.length + 2) ~/ 3) * 4) +
        4096;
    final ids = <String, Set<int>>{};
    for (final table in schemas.entries) {
      final unique = <int>{};
      ids[table.key] = unique;
      for (final row in tables[table.key]!) {
        if (++total > maxRecords || row.length != table.value.length) {
          throw const FormatException('Invalid record count or fields.');
        }
        for (final field in table.value.entries) {
          if (!row.containsKey(field.key)) {
            throw const FormatException('Missing record field.');
          }
          final value = row[field.key];
          var type = field.value;
          if (type.startsWith('?')) {
            if (value == null) {
              continue;
            }
            type = type.substring(1);
          }
          final valid = switch (type) {
            's' => value is String && value.length <= 8 * 1024 * 1024,
            'id' => value is int && value > 0 && value < 9007199254740991,
            'i' => value is int && value >= 0 && value <= 2147483647,
            'b' => value is int && (value == 0 || value == 1),
            'ms' => value is int && value >= 0 && value <= 4102444800000,
            'ts' => value is int && value >= 0 && value <= 4102444800,
            _ => false,
          };
          if (!valid) {
            throw FormatException('Invalid ${table.key}.${field.key}.');
          }
          encodedBudget +=
              utf8.encode(jsonEncode(value)).length + field.key.length + 8;
          if (encodedBudget > 64 * 1024 * 1024) {
            throw const FormatException(
              'Snapshot exceeds its encoded size limit.',
            );
          }
        }
        if (row.containsKey('id') && !unique.add(row['id'] as int)) {
          throw const FormatException('Duplicate record ID.');
        }
      }
    }
    void reference(String table, Object? id) {
      if (id != null && !ids[table]!.contains(id)) {
        throw const FormatException('Unresolved snapshot relationship.');
      }
    }

    final usedMedia = <String>{};
    for (final row in tables['attachments']!) {
      reference('notes', row['note_id']);
      if (!{'image', 'pdf', 'audio', 'video', 'file'}.contains(row['type']) ||
          !mediaPath(row['path'] as String) ||
          !media.containsKey(row['path'])) {
        throw const FormatException('Missing or unsupported attachment.');
      }
      usedMedia.add(row['path'] as String);
    }
    if (usedMedia.length != media.length ||
        media.values.any((bytes) => bytes.length > maxSingleMediaBytes)) {
      throw const FormatException('Unreferenced or oversized media.');
    }
    for (final row in tables['notes']!) {
      try {
        final delta = jsonDecode(row['content_json'] as String);
        if (delta is! List ||
            delta.any(
              (op) =>
                  op is! Map ||
                  !op.containsKey('insert') ||
                  (op['insert'] is! String && op['insert'] is! Map),
            )) {
          throw const FormatException();
        }
      } catch (_) {
        throw const FormatException('Invalid rich-text document.');
      }
    }
    for (final row in tables['tasks']!) {
      reference('notes', row['note_id']);
      if (![1, 2, 3].contains(row['priority'])) {
        throw const FormatException('Invalid task priority.');
      }
    }
    for (final row in tables['schedules']!) {
      reference('notes', row['note_id']);
      if (row['end_at'] != null &&
          (row['end_at'] as int) < (row['start_at'] as int)) {
        throw const FormatException('Invalid schedule interval.');
      }
    }
    for (final row in tables['task_subtasks']!) {
      reference('tasks', row['task_id']);
    }
    for (final row in tables['reminders']!) {
      final owner = {
        'note': 'notes',
        'task': 'tasks',
        'schedule': 'schedules',
      }[row['owner_type']];
      if (owner == null || ![0, 1, 2].contains(row['status'])) {
        throw const FormatException('Invalid reminder.');
      }
      reference(owner, row['owner_id']);
    }
    final links = <String>{};
    final labels = <String>{};
    for (final row in tables['task_labels']!) {
      if ((row['name'] as String).isEmpty ||
          !labels.add(row['name'] as String)) {
        throw const FormatException('Duplicate or empty label.');
      }
    }
    for (final row in tables['task_label_links']!) {
      reference('tasks', row['task_id']);
      reference('task_labels', row['label_id']);
      if (!links.add('${row['task_id']}:${row['label_id']}')) {
        throw const FormatException('Duplicate label link.');
      }
    }
    if (scope == 'note' &&
        (tables['notes']!.length != 1 ||
            schemas.keys
                .where((key) => key != 'notes' && key != 'attachments')
                .any((key) => tables[key]!.isNotEmpty) ||
            preferences.isNotEmpty)) {
      throw const FormatException(
        'Single-note snapshot contains unrelated records.',
      );
    }
    validatePreferences(preferences);
  }

  static void validatePreferences(Map<String, dynamic> preferences) {
    for (final e in preferences.entries) {
      final valid = switch (e.key) {
        'focus_sort' => ['priority', 'due', 'updated'].contains(e.value),
        'attachments_filter' => [
          'all',
          'images',
          'pdf',
          'audio',
          'video',
          'other',
        ].contains(e.value),
        'attachments_sort' => [
          'newest',
          'oldest',
          'nameAz',
          'nameZa',
        ].contains(e.value),
        'home_sort' => ['updated', 'created', 'title'].contains(e.value),
        'home_view_mode' => ['grid', 'list'].contains(e.value),
        'theme_mode' => e.value is int && [0, 1, 2].contains(e.value),
        'locale' => ['en', 'es', 'fr', 'de', 'zh', 'hi'].contains(e.value),
        'font_family' => {
          'Inter',
          'Roboto',
          'Open Sans',
          'Lato',
          'Montserrat',
          'Poppins',
          'Merriweather',
        }.contains(e.value),
        'font_size_scale' =>
          e.value is double &&
              (e.value as double).isFinite &&
              (e.value as double) >= 0.8 &&
              (e.value as double) <= 1.4,
        'canvas_color' || 'text_color' || 'highlight_color' =>
          e.value is int &&
              (e.value as int) >= 0 &&
              (e.value as int) <= 0xffffffff,
        _ => false,
      };
      if (!valid) {
        throw const FormatException('Invalid or nonportable preference.');
      }
    }
  }
}
