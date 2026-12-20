import 'dart:io';

import 'package:archive/archive.dart';
import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../test/support/phase1_fixtures.dart';

/// Executable historic failures. The Phase 3 passing suite must exercise the
/// replacement encrypted API and durable repository boundary after repair.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();
  late int noteId;
  String? exportedPath;
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  setUpAll(() async {
    await fixture.open();
    noteId = await fixture.addNote(id: 101);
    await fixture.addAttachment(noteId: noteId);
    final task = await fixture.addTask(
      id: 201,
      noteId: noteId,
      subtasks: ['first', 'second'],
      completedSubtasks: {1},
      reminderAt: Phase1Fixture.epoch(1000),
    );
    await fixture.addSchedule(id: 301, noteId: noteId);
    final label = await fixture.drift.taskLabelsDao.insertLabel(
      TaskLabelsCompanion(name: const Value('fixture label')),
    );
    await fixture.drift.taskLabelsDao.attachLabel(task, label);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          exportedPath =
              ((call.arguments as Map)['paths'] as List).single as String;
          return 'fixture-share-target';
        });
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await fixture.close();
  });

  test(
    'F03 baseline: backup must contain media bytes and productivity entities',
    () async {
      await BackupService(fixture.privacy.repo).exportAllNotes();
      final archive = ZipDecoder().decodeBytes(
        await File(exportedPath!).readAsBytes(),
      );
      final attachment = (await fixture.privacy.repo.listAttachments(
        noteId,
      )).single;
      final expectedBytes = await File(attachment.localPath).readAsBytes();
      final containsMedia = archive.files.any(
        (entry) => listEquals(entry.content, expectedBytes),
      );
      final containsManifest = archive.files.any(
        (entry) => entry.name == 'manifest.json',
      );
      expect(
        containsMedia && containsManifest,
        isTrue,
        reason:
            'Full backup must include attachment bytes and an entity manifest; baseline is notes-only',
      );
    },
  );

  test(
    'F05 baseline: saved attachment survives removal of its picker source',
    () async {
      final source = File(p.join(fixture.directory, 'picker-source.bin'));
      await source.writeAsBytes([1, 7, 19, 33]);
      await fixture.privacy.repo.replaceAttachments(
        noteId: noteId,
        attachments: [
          AttachmentEntity(
            id: null,
            noteId: noteId,
            name: 'fixture.bin',
            localPath: source.path,
            extension: 'bin',
            type: 'file',
            sortIndex: 0,
          ),
        ],
      );
      await source.delete(); // Only this fixture-owned temporary picker file.
      final saved = (await fixture.privacy.repo.listAttachments(noteId)).single;
      expect(
        await File(saved.localPath).exists(),
        isTrue,
        reason:
            'A committed attachment must own its bytes outside the temporary picker source',
      );
    },
  );
}
