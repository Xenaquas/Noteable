import 'dart:io';

import 'package:archive/archive.dart';
import 'package:digital_memory/core/services/note_share_archive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'shared media use safe unique ZIP names and retain duplicate-named bytes',
    () async {
      final dir = await Directory.systemTemp.createTemp('noteable-share-test-');
      try {
        final pdf = await File('${dir.path}/fixture.pdf').writeAsBytes([1]);
        final a = await File('${dir.path}/a').writeAsBytes([2]);
        final b = await File('${dir.path}/b').writeAsBytes([3]);
        final zip = await NoteShareArchive.create(
          pdf: pdf,
          attachments: [
            (path: a.path, name: '../../note.pdf'),
            (path: b.path, name: r'C:\unsafe\note.pdf'),
          ],
          destination: File('${dir.path}/shared.zip'),
        );
        final files = ZipDecoder().decodeBytes(await zip.readAsBytes()).files;
        expect(files.length, 3);
        expect(files.map((f) => f.name).toSet().length, 3);
        expect(
          files.every(
            (f) =>
                !f.name.contains('..') &&
                !f.name.contains('\\') &&
                !f.name.startsWith('/'),
          ),
          isTrue,
        );
        expect(files.map((f) => f.content.single).toSet(), {1, 2, 3});
        final broken = File('${dir.path}/broken.zip');
        await expectLater(
          NoteShareArchive.create(
            pdf: pdf,
            attachments: [(path: '${dir.path}/missing', name: 'missing')],
            destination: broken,
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(await broken.exists(), isFalse);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
