import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final password = base64Encode(
    List.generate(24, (_) => Random.secure().nextInt(256)),
  );
  late Uint8List encrypted;
  setUpAll(() async {
    encrypted = await BackupArchive.seal({
      'probe': 'synthetic private bytes',
    }, password);
  });
  test(
    'AEAD round trip contains no plaintext and uses fresh salt/nonce',
    () async {
      expect(
        utf8
            .decode(encrypted, allowMalformed: true)
            .contains('synthetic private bytes'),
        isFalse,
      );
      expect(
        (await BackupArchive.open(encrypted, password))['probe'],
        'synthetic private bytes',
      );
      final other = await BackupArchive.seal({
        'probe': 'synthetic private bytes',
      }, password);
      expect(base64Encode(other) == base64Encode(encrypted), isFalse);
    },
  );
  test('wrong passphrase and changed ciphertext fail authentication', () async {
    await expectLater(
      BackupArchive.open(encrypted, '${password}wrong'),
      throwsFormatException,
    );
    final damaged = Uint8List.fromList(encrypted)..[encrypted.length - 20] ^= 1;
    await expectLater(
      BackupArchive.open(damaged, password),
      throwsFormatException,
    );
  });
  test(
    'truncation, unknown version and PIN-length passphrases fail safely',
    () async {
      await expectLater(
        BackupArchive.open(encrypted.sublist(0, 20), password),
        throwsFormatException,
      );
      final damaged = Uint8List.fromList(encrypted)..[8] = 50;
      await expectLater(
        BackupArchive.open(damaged, password),
        throwsFormatException,
      );
      await expectLater(BackupArchive.seal({}, '123456'), throwsArgumentError);
    },
  );
}
