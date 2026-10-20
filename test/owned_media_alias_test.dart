import 'dart:io';

import 'package:digital_memory/core/services/owned_media_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'startup media cleanup retains references through a directory alias',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'noteable-gc-alias-',
      );
      final actual = await Directory(p.join(temporary.path, 'actual')).create();
      final alias = Link(p.join(temporary.path, 'alias'));
      try {
        if (Platform.isWindows) {
          // NTFS junctions need no developer-mode/admin symlink permission.
          final result = await Process.run(
            'powershell.exe',
            [
              '-NoProfile',
              '-Command',
              r'New-Item -ItemType Junction -Path $env:NOTEABLE_TEST_ALIAS -Target $env:NOTEABLE_TEST_ACTUAL | Out-Null',
            ],
            environment: {
              'NOTEABLE_TEST_ALIAS': alias.path,
              'NOTEABLE_TEST_ACTUAL': actual.path,
            },
          );
          expect(result.exitCode, 0, reason: '${result.stderr}');
        } else {
          await alias.create(actual.path);
        }
        final source = await File(
          p.join(temporary.path, 'source.bin'),
        ).writeAsBytes([1, 2, 3, 4], flush: true);
        final store = OwnedMediaStore(
          documents: () async => Directory(alias.path),
        );
        final owned = await store.importFile(source.path);
        final unreferenced = await store.importFile(source.path);
        await store.collectUnused({owned});
        expect(await File(owned).exists(), isTrue);
        expect(await File(owned).readAsBytes(), [1, 2, 3, 4]);
        expect(await File(unreferenced).exists(), isFalse);
      } finally {
        if (await FileSystemEntity.type(alias.path, followLinks: false) ==
            FileSystemEntityType.link) {
          await alias.delete();
        }
        final parent = await Directory.systemTemp.resolveSymbolicLinks();
        final target = await temporary.resolveSymbolicLinks();
        if (!p.isWithin(parent, target)) {
          throw StateError(
            'Refusing cleanup outside this generated temporary root.',
          );
        }
        await temporary.delete(recursive: true);
      }
    },
  );
}
