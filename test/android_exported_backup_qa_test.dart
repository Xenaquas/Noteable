import 'dart:convert';
import 'dart:io';
import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final passphrase = Platform.environment['NOTEHAVEN_QA_BACKUP_PASSPHRASE'];
  final path = Platform.environment['NOTEHAVEN_QA_BACKUP_FILE'];
  test(
    'Android-exported QA backup authenticates and rejects altered data',
    () async {
      final bytes = await File(path!).readAsBytes();
      expect(
        utf8.decode(bytes, allowMalformed: true),
        isNot(contains('QA_Dec04_Note_Edit')),
      );
      final payload = await BackupArchive.open(bytes, passphrase!);
      expect(jsonEncode(payload), contains('QA_Dec04_Note_Edit'));
      await expectLater(
        BackupArchive.open(bytes, '${passphrase}wrong'),
        throwsA(anything),
      );
      final corrupted = List<int>.of(bytes)..[bytes.length - 1] ^= 1;
      await expectLater(
        BackupArchive.open(corrupted, passphrase),
        throwsA(anything),
      );
    },
    skip: passphrase == null || path == null
        ? 'Requires explicit synthetic Android QA artifact'
        : false,
  );
}
