import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import 'owned_media_store.dart';

/// Reports success only after reading back exact encrypted destination bytes.
class EncryptedBackupDestination {
  static const _channel = MethodChannel('notehaven/backup_io');
  static Future<String?> save(File source) async {
    final digest = await OwnedMediaStore.digest(source);
    final name = 'notehaven_${DateTime.now().millisecondsSinceEpoch}.nblbackup';
    if (Platform.isAndroid) {
      return _channel.invokeMethod<String>('saveEncryptedBackup', {
        'sourcePath': source.path,
        'fileName': name,
        'expectedSize': await source.length(),
        'expectedSha256': digest
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(),
      });
    }
    final destination = await FilePicker.platform.saveFile(
      dialogTitle: 'Save encrypted backup',
      fileName: name,
      type: FileType.custom,
      allowedExtensions: ['nblbackup'],
      bytes: await source.readAsBytes(),
    );
    if (destination == null) {
      return null;
    }
    final file = File(destination);
    if (!await file.exists() ||
        await file.length() != await source.length() ||
        (await OwnedMediaStore.digest(file)).join(',') != digest.join(',')) {
      throw const FileSystemException(
        'Backup destination could not be verified.',
      );
    }
    return destination;
  }
}
