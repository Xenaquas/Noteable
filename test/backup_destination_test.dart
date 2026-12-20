import 'dart:io';
import 'dart:typed_data';

import 'package:digital_memory/core/services/encrypted_backup_destination.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

class _Destination extends FilePicker {
  _Destination(this.target, {this.cancel = false, this.corrupt = false});
  final File target;
  final bool cancel;
  final bool corrupt;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    if (cancel) {
      return null;
    }
    await target.writeAsBytes(corrupt ? [0, 1] : bytes!, flush: true);
    return target.path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'export destination must contain exact bytes; cancellation never confirms success',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'noteable-destination-test-',
      );
        try {
        final source = File('${root.path}/source.nblbackup');
        await source.writeAsBytes([7, 8, 9]);
        final target = File('${root.path}/target.nblbackup');
        FilePicker.platform = _Destination(target, corrupt: true);
        await expectLater(
          EncryptedBackupDestination.save(source),
          throwsA(isA<FileSystemException>()),
        );
        expect(await source.exists(), isTrue);
        FilePicker.platform = _Destination(target, cancel: true);
        expect(await EncryptedBackupDestination.save(source), isNull);
        FilePicker.platform = _Destination(target);
        expect(await EncryptedBackupDestination.save(source), target.path);
        expect(await target.readAsBytes(), await source.readAsBytes());
      } finally {
          await root.delete(recursive: true);
      }
    },
  );
}
