import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'workspace_snapshot.dart';

/// Bounded compatibility for the application's old, single-JSON-member ZIPs.
class LegacyBackupReader {
  static const maxBytes = 8 * 1024 * 1024;
  static (WorkspaceSnapshot, List<String>) decode(Uint8List bytes) {
    try {
      if (bytes.length > maxBytes) {
        throw const FormatException('Legacy archive exceeds 8 MiB.');
      }
      final directory = ZipDirectory()..read(InputMemoryStream(bytes));
      if (directory.filePosition < 0 ||
          directory.numberOfThisDisk != 0 ||
          directory.diskWithTheStartOfTheCentralDirectory != 0 ||
          directory.totalCentralDirectoryEntries != 1 ||
          directory.totalCentralDirectoryEntriesOnThisDisk != 1 ||
          directory.fileHeaders.length != 1 ||
          directory.centralDirectoryOffset + directory.centralDirectorySize >
              directory.filePosition) {
        throw const FormatException(
          'Legacy backups must contain exactly one JSON file.',
        );
      }
      final header = directory.fileHeaders.single;
      final file = header.file;
      final kind = (header.externalFileAttributes >> 16) & 0xf000;
      if (!RegExp(r'^[A-Za-z0-9_-]{1,128}\.json$').hasMatch(header.filename) ||
          !{0, 0x8000}.contains(kind) ||
          (header.externalFileAttributes & 0x10) != 0 ||
          (header.generalPurposeBitFlag & ~0x808) != 0 ||
          ![0, 8].contains(header.compressionMethod) ||
          header.uncompressedSize <= 0 ||
          header.uncompressedSize > maxBytes ||
          header.compressedSize <= 0 ||
          header.uncompressedSize > header.compressedSize * 100 ||
          file == null ||
          file.filename != header.filename ||
          file.flags != header.generalPurposeBitFlag ||
          file.compressedSize != header.compressedSize ||
          file.uncompressedSize != header.uncompressedSize ||
          file.crc32 != header.crc32) {
        throw const FormatException(
          'Unsafe or unsupported legacy ZIP contents.',
        );
      }
      final raw = file.getRawContent();
      if (raw.length != header.compressedSize) {
        throw const FormatException('Truncated legacy member.');
      }
      final bounded = _BoundedLegacyBytes(header.uncompressedSize);
      if (header.compressionMethod == 0) {
        bounded.add(raw);
      } else {
        final decoder = ZLibCodec(
          raw: true,
        ).decoder.startChunkedConversion(bounded);
        for (var offset = 0; offset < raw.length; offset += 1024) {
          decoder.add(
            raw.sublist(offset, (offset + 1024).clamp(0, raw.length)),
          );
        }
        decoder.close();
      }
      final plain = bounded.bytes;
      if (plain.length != header.uncompressedSize ||
          getCrc32(plain) != header.crc32) {
        throw const FormatException('Legacy ZIP checksum mismatch.');
      }
      final decoded = jsonDecode(utf8.decode(plain));
      final values = decoded is List
          ? decoded
          : decoded is Map
          ? [decoded]
          : throw const FormatException('Invalid legacy notes.');
      if (values.length > WorkspaceSnapshot.maxRecords) {
        throw const FormatException('Too many legacy notes.');
      }
      final tables = <String, List<Map<String, dynamic>>>{
        for (final key in WorkspaceSnapshot.schemas.keys) key: [],
      };
      final warnings = <String>[
        'Legacy notes-only archive: attachments, tasks, schedules, reminders, labels and preferences are absent.',
      ];
      const fields = {
        'id',
        'title',
        'category',
        'contentJson',
        'contentPlain',
        'isLocked',
        'isPinned',
        'createdAt',
        'updatedAt',
      };
      var generatedId = 1;
      final used = <int>{};
      for (final dynamic value in values) {
        if (value is! Map || value.keys.any((key) => !fields.contains(key))) {
          throw const FormatException('Unsupported legacy note fields.');
        }
        final id = value['id'];
        if (id != null && (id is! int || id <= 0 || !used.add(id))) {
          throw const FormatException('Invalid or duplicate legacy note ID.');
        }
      }
      for (final dynamic value in values) {
        int id;
        if (value['id'] == null) {
          while (used.contains(generatedId)) {
            generatedId++;
          }
          id = generatedId++;
          used.add(id);
        } else {
          id = value['id'] as int;
        }
        int date(String key) {
          final raw = value[key];
          if (raw is! String) {
            throw const FormatException('Legacy note timestamp is missing.');
          }
          final parsed = DateTime.tryParse(raw);
          if (parsed == null) {
            throw const FormatException('Invalid legacy timestamp.');
          }
          if (!parsed.isUtc &&
              !warnings.any((w) => w.startsWith('Zone-less'))) {
            warnings.add(
              'Zone-less legacy timestamps use this device local timezone; the source timezone was not recorded.',
            );
          }
          return parsed.millisecondsSinceEpoch;
        }

        String text(String key, String fallback) {
          final data = value[key] ?? fallback;
          if (data is! String) {
            throw const FormatException('Invalid legacy text field.');
          }
          return data;
        }

        int flag(String key) {
          final data = value[key] ?? false;
          if (data is! bool) {
            throw const FormatException('Invalid legacy privacy or pin flag.');
          }
          return data ? 1 : 0;
        }

        final plain = text('contentPlain', '');
        var rich = text('contentJson', '');
        if (rich.isEmpty) {
          rich = jsonEncode([
            {'insert': '$plain\n'},
          ]);
          if (!warnings.contains(
            'Missing rich text reconstructed from available plain text.',
          )) {
            warnings.add(
              'Missing rich text reconstructed from available plain text.',
            );
          }
        }
        tables['notes']!.add({
          'id': id,
          'title': text('title', ''),
          'category': text('category', 'Personal'),
          'content_json': rich,
          'content_plain': plain,
          'is_locked': flag('isLocked'),
          'is_pinned': flag('isPinned'),
          'is_deleted': 0,
          'created_at': date('createdAt'),
          'updated_at': date('updatedAt'),
        });
      }
      final snapshot = WorkspaceSnapshot(tables, {}, {}, legacy: true);
      snapshot.validateRecords();
      return (snapshot, warnings);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Malformed or unsupported legacy ZIP.');
    }
  }
}

/// Receives each native decoder chunk immediately; never accumulates an
/// unbounded decompression result before checking its advertised/absolute cap.
class _BoundedLegacyBytes extends ByteConversionSinkBase {
  _BoundedLegacyBytes(this.limit);
  final int limit;
  final _builder = BytesBuilder(copy: false);
  int _length = 0;
  @override
  void add(List<int> chunk) {
    _length += chunk.length;
    if (_length > limit || _length > LegacyBackupReader.maxBytes) {
      throw const FormatException('Legacy decompression limit exceeded.');
    }
    _builder.add(chunk);
  }

  @override
  void close() {}
  Uint8List get bytes => _builder.takeBytes();
}
