import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:digital_memory/core/services/backup_archive.dart';
import 'package:digital_memory/core/services/backup_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/core/services/workspace_restore.dart';
import 'package:digital_memory/core/services/workspace_snapshot.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/phase1_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = Phase1Fixture();
  final password = base64Encode(List.generate(24, (_) => Random.secure().nextInt(256)));
  late BackupService service;
  late int privateId;

  setUpAll(() async {
    await fixture.open();
    final publicId = await fixture.addNote(id: 101, title: 'PUBLIC', body: 'PUBLIC BODY');
    privateId = await fixture.addNote(id: 102, title: 'PRIVATE', body: 'PRIVATE BODY', locked: true);
    await fixture.addAttachment(noteId: publicId, sortIndex: 0, contents: 'PUBLIC ATTACHMENT');
    await fixture.addAttachment(noteId: privateId, sortIndex: 1, contents: 'PRIVATE ATTACHMENT');
    await fixture.addTask(id: 201, noteId: publicId, title: 'TASK', subtasks: ['a', 'b'], completedSubtasks: {1});
    await fixture.addSchedule(id: 301, noteId: privateId, title: 'EVENT');
    service = BackupService(
      fixture.privacy.repo,
      database: AppDatabase.instance,
      productivity: fixture.drift,
      preferences: fixture.privacy.prefs,
      authorization: fixture.privacy.authorization,
    );
    await fixture.privacy.authorization.authorize(
      noteIds: [privateId], operation: NoteOperation.export, authenticate: () async => true);
  });
  tearDownAll(fixture.close);

  test('Phase 3 independent spot check: encrypted snapshot, tamper rejection, passphrase, inspection', () async {
    final artifact = await service.createWorkspaceBackup(passphrase: password);
    final bytes = await artifact.file.readAsBytes();
    final asText = utf8.decode(bytes, allowMalformed: true);
    expect(asText.contains('PRIVATE BODY'), isFalse, reason: 'plaintext leaked');
    expect(asText.contains('PRIVATE ATTACHMENT'), isFalse, reason: 'media plaintext leaked');
    expect(asText.contains('PUBLIC BODY'), isFalse, reason: 'plaintext leaked');

    await expectLater(BackupArchive.open(bytes, 'wrong-passphrase'), throwsA(anything));
    final tampered = Uint8List.fromList(bytes);
    tampered[tampered.length - 1] ^= 0xFF;
    await expectLater(BackupArchive.open(tampered, password), throwsA(anything));

    final payload = await BackupArchive.open(bytes, password);
    final snapshot = await WorkspaceSnapshot.decode(payload);
    expect(snapshot.counts['notes'], 2);
    expect(snapshot.counts['tasks'], 1);
    expect(snapshot.counts['schedules'], 1);
    expect(snapshot.media.length, 2);
    expect(snapshot.mediaBytes, greaterThan(0));
    expect(snapshot.lockedIds, contains(privateId));
    expect(snapshot.counts, artifact.counts);

    final restore = WorkspaceRestore(
      database: AppDatabase.instance,
      productivity: fixture.drift,
      preferences: fixture.privacy.prefs,
      authorization: fixture.privacy.authorization,
    );
    final inspection = await restore.inspect(artifact.file, passphrase: password);
    expect(inspection.requiresProtection, isTrue);
    expect(inspection.scope, isNot('note'));
  });
}
