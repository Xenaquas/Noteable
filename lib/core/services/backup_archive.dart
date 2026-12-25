import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

/// Bounded encrypted container. No plaintext archive is written to disk.
class BackupArchive {
  static const maxPlainBytes = 64 * 1024 * 1024;
  static const maxEnvelopeBytes = maxPlainBytes + 4096;
  static final _magic = ascii.encode('NOTEHAVEN1\n');
  static final _legacyMagic = ascii.encode('NOTEABLE1\n');
  static const _format = 'notehaven.workspace';
  static const _legacyFormat = 'noteable.workspace';

  static void validatePassphrase(String password) {
    final bytes = utf8.encode(password);
    if (password.runes.length < 12 || bytes.length > 1024) {
      throw ArgumentError(
        'Use a separate backup passphrase of at least 12 characters (maximum 1024 UTF-8 bytes).',
      );
    }
  }

  static Future<Uint8List> seal(
    Map<String, dynamic> payload,
    String password,
  ) async {
    validatePassphrase(password);
    return compute(_seal, (payload, password));
  }

  static Future<Map<String, dynamic>> open(
    List<int> bytes,
    String password,
  ) async {
    validatePassphrase(password);
    return compute(_open, (Uint8List.fromList(bytes), password));
  }

  static Uint8List _random(int size) {
    final random = Random.secure();
    return Uint8List.fromList(List.generate(size, (_) => random.nextInt(256)));
  }

  static Future<SecretKey> _key(String password, List<int> salt) async {
    final input = Uint8List.fromList(utf8.encode(password));
    try {
      return await Argon2id(
        parallelism: 1,
        memory: 19456,
        iterations: 2,
        hashLength: 32,
      ).deriveKey(secretKey: SecretKey(input), nonce: salt);
    } finally {
      input.fillRange(0, input.length, 0);
    }
  }

  static Future<Uint8List> _seal((Map<String, dynamic>, String) request) async {
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(request.$1)));
    if (plain.length > maxPlainBytes) {
      throw const FormatException(
        'Workspace exceeds the 64 MiB snapshot limit.',
      );
    }
    final salt = _random(16);
    final nonce = _random(12);
    final header = utf8.encode(
      jsonEncode({
        'format': _format,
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
    final size = ByteData(4)..setUint32(0, header.length, Endian.big);
    final aad = Uint8List.fromList([
      ..._magic,
      ...size.buffer.asUint8List(),
      ...header,
    ]);
    final key = await _key(request.$2, salt);
    try {
      final box = await AesGcm.with256bits().encrypt(
        plain,
        secretKey: key,
        nonce: nonce,
        aad: aad,
      );
      return Uint8List.fromList([...aad, ...box.cipherText, ...box.mac.bytes]);
    } finally {
      plain.fillRange(0, plain.length, 0);
      key.destroy();
    }
  }

  static Future<Map<String, dynamic>> _open((Uint8List, String) request) async {
    final bytes = request.$1;
    List<int>? magic;
    if (bytes.length >= _magic.length + 4 + 16 &&
        listEquals(bytes.sublist(0, _magic.length), _magic)) {
      magic = _magic;
    } else if (bytes.length >= _legacyMagic.length + 4 + 16 &&
        listEquals(bytes.sublist(0, _legacyMagic.length), _legacyMagic)) {
      magic = _legacyMagic;
    }
    if (magic == null || bytes.length > maxEnvelopeBytes) {
      throw const FormatException('Unsupported or truncated backup container.');
    }
    final headerSize = ByteData.sublistView(
      bytes,
      magic.length,
      magic.length + 4,
    ).getUint32(0, Endian.big);
    final end = magic.length + 4 + headerSize;
    if (headerSize > 2048 || headerSize < 2 || end + 16 > bytes.length) {
      throw const FormatException('Invalid backup header.');
    }
    try {
      final header =
          jsonDecode(utf8.decode(bytes.sublist(magic.length + 4, end)))
              as Map<String, dynamic>;
      if (header.length != 10 ||
          (header['format'] != _format && header['format'] != _legacyFormat) ||
          header['version'] != 1 ||
          header['cipher'] != 'aes-256-gcm' ||
          header['kdf'] != 'argon2id' ||
          header['argonVersion'] != 19 ||
          header['memoryKiB'] != 19456 ||
          header['iterations'] != 2 ||
          header['parallelism'] != 1) {
        throw const FormatException(
          'Unsupported backup encryption parameters.',
        );
      }
      final salt = base64Decode(header['salt'] as String);
      final nonce = base64Decode(header['nonce'] as String);
      if (salt.length != 16 || nonce.length != 12) {
        throw const FormatException('Invalid salt or nonce.');
      }
      final key = await _key(request.$2, salt);
      Uint8List? plain;
      try {
        plain = Uint8List.fromList(
          await AesGcm.with256bits().decrypt(
            SecretBox(
              bytes.sublist(end, bytes.length - 16),
              nonce: nonce,
              mac: Mac(bytes.sublist(bytes.length - 16)),
            ),
            secretKey: key,
            aad: bytes.sublist(0, end),
          ),
        );
        if (plain.length > maxPlainBytes) {
          throw const FormatException('Backup payload is too large.');
        }
        return jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      } finally {
        plain?.fillRange(0, plain.length, 0);
        key.destroy();
      }
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Backup authentication failed or content is malformed. Check the passphrase.',
      );
    }
  }
}
