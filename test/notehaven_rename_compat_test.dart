import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notehaven/core/constants/app_constants.dart';
import 'package:notehaven/core/services/backup_archive.dart';
import 'package:notehaven/core/services/workspace_snapshot.dart';
import 'package:path/path.dart' as p;

void main() {
  test('resolveDatabasePath prefers primary, falls back to legacy in place', () async {
    final dir = await Directory.systemTemp.createTemp('notehaven-db-resolve-');
    addTearDown(() => dir.delete(recursive: true));

    // Fresh install uses notehaven.db
    expect(
      AppConstants.resolveDatabasePath(
        dir.path,
        primary: AppConstants.databaseName,
        legacy: AppConstants.legacyDatabaseName,
      ),
      p.join(dir.path, 'notehaven.db'),
    );

    // Existing legacy install opens second_brain.db in place
    final legacyFile = File(p.join(dir.path, 'second_brain.db'));
    await legacyFile.writeAsString('legacy');
    expect(
      AppConstants.resolveDatabasePath(
        dir.path,
        primary: AppConstants.databaseName,
        legacy: AppConstants.legacyDatabaseName,
      ),
      legacyFile.path,
    );

    // If primary exists, it takes precedence
    final primaryFile = File(p.join(dir.path, 'notehaven.db'));
    await primaryFile.writeAsString('primary');
    expect(
      AppConstants.resolveDatabasePath(
        dir.path,
        primary: AppConstants.databaseName,
        legacy: AppConstants.legacyDatabaseName,
      ),
      primaryFile.path,
    );
  });

  test('BackupArchive writes NOTEHAVEN1 and reads legacy NOTEABLE1 archives', () async {
    const passphrase = 'synthetic-passphrase-123';
    final payload = {'hello': 'notehaven', 'count': 42};

    // New seal uses NOTEHAVEN1\n magic
    final sealed = await BackupArchive.seal(payload, passphrase);
    expect(ascii.decode(sealed.sublist(0, 11)), 'NOTEHAVEN1\n');
    expect(await BackupArchive.open(sealed, passphrase), payload);

    // Legacy NOTEABLE1\n + noteable.workspace archive remains readable
    final random = Random.secure();
    final salt = Uint8List.fromList(List.generate(16, (_) => random.nextInt(256)));
    final nonce = Uint8List.fromList(List.generate(12, (_) => random.nextInt(256)));
    final header = utf8.encode(
      jsonEncode({
        'format': 'noteable.workspace',
        'version': 1,
        'cipher': 'aes-256-gcm',
        'kdf': 'argon2id',
        'argonVersion': 19,
        'memoryKiB': 19456,
        'iterations': 2,
        'parallelism': 1,
        'salt': base64Encode(salt),
        'nonce': base64Encode(nonce),
      }),
    );
    final magic = ascii.encode('NOTEABLE1\n');
    final size = ByteData(4)..setUint32(0, header.length, Endian.big);
    final aad = Uint8List.fromList([
      ...magic,
      ...size.buffer.asUint8List(),
      ...header,
    ]);
    final key = await Argon2id(
      parallelism: 1,
      memory: 19456,
      iterations: 2,
      hashLength: 32,
    ).deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(payload)),
      secretKey: key,
      nonce: nonce,
      aad: aad,
    );
    final legacyBytes = Uint8List.fromList([
      ...aad,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
    expect(await BackupArchive.open(legacyBytes, passphrase), payload);

    // Wrong magic is rejected (negative control)
    final badMagic = Uint8List.fromList(legacyBytes)..[0] = 0x58;
    await expectLater(
      () => BackupArchive.open(badMagic, passphrase),
      throwsA(isA<FormatException>()),
    );
  });

  test('WorkspaceSnapshot writes notehaven.workspace and decodes legacy noteable.workspace', () async {
    final snapshot = WorkspaceSnapshot(
      {
        for (final table in WorkspaceSnapshot.schemas.keys)
          table: <Map<String, dynamic>>[],
      },
      <String, dynamic>{},
      <String, Uint8List>{},
    );
    final encoded = await snapshot.encode();
    final manifest = encoded['manifest'] as Map<String, dynamic>;
    expect(manifest['format'], 'notehaven.workspace');
    expect((await WorkspaceSnapshot.decode(encoded)).counts, snapshot.counts);

    // Legacy manifest format remains decodable
    manifest['format'] = 'noteable.workspace';
    expect((await WorkspaceSnapshot.decode(encoded)).counts, snapshot.counts);

    // Unknown format is rejected (negative control)
    manifest['format'] = 'unknown.workspace';
    await expectLater(
      () => WorkspaceSnapshot.decode(encoded),
      throwsA(isA<FormatException>()),
    );
  });
}
