import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Explicit note sharing, not a portable backup. Callers authorize before/after.
class NoteShareArchive {
  static Future<File> create({
    required File pdf,
    required List<({String path, String name})> attachments,
    required File destination,
  }) async {
    await compute(_encode, (pdf.path, attachments, destination.path));
    return destination;
  }

  static Future<void> _encode(
    (String, List<({String path, String name})>, String) request,
  ) async {
    final encoder = ZipFileEncoder();
    var opened = false;
    try {
      encoder.create(request.$3);
      opened = true;
      await encoder.addFile(File(request.$1), 'note.pdf');
      for (final attachment in request.$2) {
        if (attachment.path.isEmpty || !await File(attachment.path).exists()) {
          throw const FileSystemException(
            'A shared attachment is unavailable.',
          );
        }
        // Display names never become archive paths. UUID prefixes prevent collisions.
        var name = attachment.name
            .replaceAll('\\', '/')
            .split('/')
            .last
            .replaceAll(
              RegExp(r'[\x00-\x1f\x7f<>:"|?*\u202a-\u202e\u2066-\u2069]'),
              '_',
            );
        if (name.isEmpty || name == '.' || name == '..') name = 'attachment';
        name = String.fromCharCodes(name.runes.take(80));
        await encoder.addFile(
          File(attachment.path),
          'attachments/${const Uuid().v4()}_$name',
        );
      }
      await encoder.close();
      opened = false;
    } catch (_) {
      if (opened) {
        try {
          await encoder.close();
        } catch (_) {}
      }
      final partial = File(request.$3);
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
  }
}
