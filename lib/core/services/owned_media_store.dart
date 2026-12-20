import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Copies picker/legacy bytes before database references become durable.
class OwnedMediaStore {
  OwnedMediaStore({Future<Directory> Function()? documents})
    : _documents = documents ?? getApplicationDocumentsDirectory;
  final Future<Directory> Function() _documents;
  static const maxFileBytes = 256 * 1024 * 1024;

  Future<Directory> get directory async {
    final root = Directory(p.join((await _documents()).path, 'media'));
    if (await FileSystemEntity.type(root.path, followLinks: false) ==
        FileSystemEntityType.link) {
      throw const FileSystemException(
        'Media directory must not be a symbolic link',
      );
    }
    return root.create(recursive: true);
  }

  Future<bool> isOwned(String path) async {
    if (!p.isAbsolute(path)) {
      return false;
    }
    final root = await directory;
    if (!p.isWithin(p.normalize(root.absolute.path), p.normalize(path))) {
      return false;
    }
    if (await FileSystemEntity.type(path, followLinks: false) ==
        FileSystemEntityType.link) {
      return false;
    }
    final parent = await Directory(p.dirname(path)).resolveSymbolicLinks();
    final canonicalRoot = await root.resolveSymbolicLinks();
    return p.equals(parent, canonicalRoot) || p.isWithin(canonicalRoot, parent);
  }

  static Future<List<int>> digest(File file) async {
    final sink = Sha256().newHashSink();
    await for (final chunk in file.openRead()) {
      sink.add(chunk);
    }
    sink.close();
    return (await sink.hash()).bytes;
  }

  Future<String> importFile(String path, {String extension = 'bin'}) async {
    final source = File(path);
    if (!p.isAbsolute(path) ||
        await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw const FileSystemException('Attachment source is missing or unsafe');
    }
    final length = await source.length();
    if (length > maxFileBytes) {
      throw const FileSystemException('Attachment exceeds the 256 MiB limit');
    }
    if (await isOwned(path)) {
      return p.normalize(source.absolute.path);
    }
    final root = await directory;
    final id = const Uuid().v4();
    final suffix = RegExp(r'^[a-z0-9]{1,12}$').hasMatch(extension.toLowerCase())
        ? extension.toLowerCase()
        : 'bin';
    final partial = File(p.join(root.path, '.$id.part'));
    final target = File(p.join(root.path, '$id.$suffix'));
    try {
      final output = await partial.open(mode: FileMode.writeOnly);
      try {
        var copied = 0;
        await for (final chunk in source.openRead()) {
          copied += chunk.length;
          if (copied > maxFileBytes) {
            throw const FileSystemException('Attachment changed while copying');
          }
          await output.writeFrom(chunk);
        }
        await output.flush();
      } finally {
        await output.close();
      }
      if (await partial.length() != length ||
          await source.length() != length ||
          !listEquals(await digest(source), await digest(partial))) {
        throw const FileSystemException('Attachment copy verification failed');
      }
      await partial.rename(target.path);
      return target.path;
    } finally {
      if (await partial.exists()) {
        await partial.delete();
      }
    }
  }

  static Future<String> identity(String path) async {
    try {
      return await File(path).resolveSymbolicLinks();
    } on FileSystemException {
      return p.normalize(p.absolute(path));
    }
  }

  /// Only generated top-level files are eligible; legacy originals are retained.
  Future<void> collectUnused(Set<String> referenced) async {
    final root = await directory;
    final identities = await Future.wait(referenced.map(identity));
    final generated = RegExp(
      r'^(?:\.[0-9a-f-]{36}\.part|[0-9a-f-]{36}\.[a-z0-9]{1,12})$',
    );
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! File || !generated.hasMatch(p.basename(entity.path))) {
        continue;
      }
      // Android exposes /data/data and /data/user/0 aliases for the same file.
      final candidate = await identity(entity.path);
      if (!identities.any((path) => p.equals(path, candidate))) {
        await deleteOwned(entity.path);
      }
    }
  }

  /// Call only after verifying that no attachment row references this path.
  Future<void> deleteOwned(String path) async {
    if (await isOwned(path) && await File(path).exists()) {
      await File(path).delete();
    }
  }
}
