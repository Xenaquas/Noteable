import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:digital_memory/core/services/legacy_backup_reader.dart';
import 'package:digital_memory/core/services/workspace_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final note = <String, dynamic>{
    'id': 1,
    'title': 'fixture',
    'category': 'Personal',
    'content_json': '[{"insert":"fixture\\n"}]',
    'content_plain': 'fixture',
    'is_locked': 0,
    'is_pinned': 0,
    'is_deleted': 0,
    'created_at': 1,
    'updated_at': 1,
  };
  Future<Map<String, dynamic>> payload() async =>
      jsonDecode(
            jsonEncode(
              await WorkspaceSnapshot(
                {
                  for (final name in WorkspaceSnapshot.schemas.keys)
                    name: name == 'notes'
                        ? [Map<String, dynamic>.from(note)]
                        : [],
                },
                {'font_size_scale': 1.0},
                {},
              ).encode(),
            ),
          )
          as Map<String, dynamic>;

  final mutations = <String, void Function(Map<String, dynamic>)>{
    'unsupported schema': (p) => p['manifest']['schemas']['notes'] = 99,
    'wrong count': (p) => p['manifest']['entities']['notes'] = 2,
    'fractional count': (p) => p['manifest']['entities']['notes'] = 1.0,
    'negative ID': (p) => p['data']['tables']['notes'][0]['id'] = -1,
    'duplicate ID': (p) =>
        p['data']['tables']['notes'].add(Map<String, dynamic>.from(note)),
    'invalid lock flag': (p) =>
        p['data']['tables']['notes'][0]['is_locked'] = 2,
    'malformed rich text': (p) =>
        p['data']['tables']['notes'][0]['content_json'] = '{}',
    'invalid timestamp': (p) =>
        p['data']['tables']['notes'][0]['created_at'] = -999999999999999999,
    'credential preference': (p) =>
        p['data']['preferences']['app_pin'] = 'synthetic',
    'wrong preference type': (p) =>
        p['data']['preferences']['font_size_scale'] = 1,
    'out of range font scale': (p) =>
        p['data']['preferences']['font_size_scale'] = 3.0,
    'unsafe media path': (p) => p['manifest']['files'].add({
      'path': '../escape',
      'size': 0,
      'sha256': '0' * 64,
    }),
    'dangling relationship': (p) => p['data']['tables']['task_subtasks'].add({
      'id': 1,
      'task_id': 999,
      'title': 'fixture',
      'is_completed': 0,
      'sort_index': 0,
      'created_at': 1,
      'updated_at': 1,
    }),
  };
  for (final e in mutations.entries) {
    test(
      'strict snapshot rejects ${e.key} even with a valid data checksum',
      () async {
        final p = await payload();
        e.value(p);
        p['manifest']['dataSha256'] = await WorkspaceSnapshot.sha(
          utf8.encode(jsonEncode(p['data'])),
        );
        await expectLater(WorkspaceSnapshot.decode(p), throwsFormatException);
      },
    );
  }
  test('media SHA-256 mismatch is rejected', () async {
    final path = 'media/12345678-1234-4234-8234-123456789abc.bin';
    final s = WorkspaceSnapshot(
      {
        for (final name in WorkspaceSnapshot.schemas.keys)
          name: name == 'notes'
              ? [Map<String, dynamic>.from(note)]
              : name == 'attachments'
              ? [
                  {
                    'id': 1,
                    'note_id': 1,
                    'type': 'file',
                    'path': path,
                    'name': 'fixture.bin',
                    'mime': null,
                    'sort_index': 0,
                    'created_at': 1,
                  },
                ]
              : [],
      },
      {},
      {
        path: Uint8List.fromList([1, 2, 3]),
      },
    );
    final p = await s.encode();
    p['media'][path] = base64Encode([3, 2, 1]);
    await expectLater(WorkspaceSnapshot.decode(p), throwsFormatException);
  });
  for (final name in [
    '../notes.json',
    '/notes.json',
    'folder/notes.json',
    r'folder\notes.json',
  ]) {
    test('legacy archive rejects unsafe name $name', () {
      final zip = Archive()..addFile(ArchiveFile.string(name, '[]'));
      expect(
        () => LegacyBackupReader.decode(
          Uint8List.fromList(ZipEncoder().encode(zip)),
        ),
        throwsFormatException,
      );
    });
  }
  test('legacy archive rejects multiple members and damaged CRC', () {
    final zip = Archive()
      ..addFile(ArchiveFile.string('notes.json', '[]'))
      ..addFile(ArchiveFile.string('other.json', '[]'));
    expect(
      () => LegacyBackupReader.decode(
        Uint8List.fromList(ZipEncoder().encode(zip)),
      ),
      throwsFormatException,
    );
    final single = Uint8List.fromList(
      ZipEncoder().encode(
        Archive()..addFile(ArchiveFile.string('notes.json', '[]')),
      ),
    );
    single[14] ^= 1;
    expect(() => LegacyBackupReader.decode(single), throwsFormatException);
  });
}
