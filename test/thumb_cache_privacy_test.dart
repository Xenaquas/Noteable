import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late NoteAuthorization auth;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('thumb_cache_privacy_');
    auth = NoteAuthorization();
    NotePreviewScreen.clearSensitiveCaches();
  });

  tearDown(() async {
    NotePreviewScreen.clearSensitiveCaches();
    auth.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  File makeVideo(String name, {int size = 16}) {
    final file = File('${tempDir.path}/$name');
    file.writeAsBytesSync(List<int>.filled(size, 7), flush: true);
    return file;
  }

  test('enforces 24-entry LRU bound and byte tracking', () async {
    var calls = 0;
    for (var i = 0; i < 30; i++) {
      final f = makeVideo('v_$i.mp4');
      final res = await NotePreviewScreen.debugGetThumbnail(
        f.path,
        authorization: auth,
        noteId: 1,
        isLocked: false,
        loader: (_) async {
          calls++;
          return Uint8List.fromList([i, i + 1, i + 2]);
        },
      );
      expect(res, isNotNull);
    }
    expect(calls, 30);
    expect(NotePreviewScreen.debugThumbnailCacheLength, 24);
    expect(NotePreviewScreen.debugThumbnailCacheBytes, 24 * 3);
  });

  test('revocation while decode is in flight returns null and evicts entry', () async {
    final f = makeVideo('secret.mp4');
    final granted = await auth.authorize(
      noteIds: [42],
      operation: NoteOperation.attachment,
      authenticate: () async => true,
    );
    expect(granted, isTrue);

    final gate = Completer<Uint8List?>();
    final future = NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth,
      noteId: 42,
      isLocked: true,
      loader: (_) => gate.future,
    );

    // Revoke authorization while decode is still in flight.
    auth.relock();
    gate.complete(Uint8List.fromList([1, 2, 3, 4]));

    final result = await future;
    expect(result, isNull);
    expect(NotePreviewScreen.debugThumbnailCacheLength, 0);
    expect(NotePreviewScreen.debugThumbnailCacheBytes, 0);
  });

  test('clearSensitiveCaches clears thumbnail cache and Flutter ImageCache', () async {
    final f = makeVideo('public.mp4');
    final res = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth,
      noteId: 7,
      isLocked: false,
      loader: (_) async => Uint8List.fromList([9, 8, 7]),
    );
    expect(res, isNotNull);
    expect(NotePreviewScreen.debugThumbnailCacheLength, 1);

    // Put a synthetic 1x1 transparent PNG in ImageCache to verify eviction.
    final png = Uint8List.fromList(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);
    final provider = MemoryImage(png);
    final stream = provider.resolve(ImageConfiguration.empty);
    final decoded = Completer<void>();
    final listener = ImageStreamListener((_, _) {
      if (!decoded.isCompleted) decoded.complete();
    });
    stream.addListener(listener);
    await decoded.future.timeout(const Duration(seconds: 5));
    expect(PaintingBinding.instance.imageCache.currentSize, greaterThan(0));

    NotePreviewScreen.clearSensitiveCaches();
    expect(NotePreviewScreen.debugThumbnailCacheLength, 0);
    expect(NotePreviewScreen.debugThumbnailCacheBytes, 0);
    expect(PaintingBinding.instance.imageCache.currentSize, 0);
    expect(PaintingBinding.instance.imageCache.liveImageCount, 0);
    stream.removeListener(listener);
  });

  test('file replacement and deletion invalidate stale cache, and re-authorized preview succeeds', () async {
    final f = makeVideo('mutable.mp4', size: 10);
    await auth.authorize(
      noteIds: [99],
      operation: NoteOperation.attachment,
      authenticate: () async => true,
    );

    var decodeCount = 0;
    final first = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth,
      noteId: 99,
      isLocked: true,
      loader: (_) async {
        decodeCount++;
        return Uint8List.fromList([1]);
      },
    );
    expect(first, [1]);
    expect(decodeCount, 1);

    // Replace file with different size -> cache must miss and re-decode.
    f.writeAsBytesSync(List<int>.filled(24, 9), flush: true);
    final second = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth,
      noteId: 99,
      isLocked: true,
      loader: (_) async {
        decodeCount++;
        return Uint8List.fromList([2, 2]);
      },
    );
    expect(second, [2, 2]);
    expect(decodeCount, 2);

    // Background + relock denies, then foreground + re-authorize succeeds.
    auth.enterBackground();
    NotePreviewScreen.clearSensitiveCaches();
    final denied = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth,
      noteId: 99,
      isLocked: true,
      loader: (_) async => Uint8List.fromList([3]),
    );
    expect(denied, isNull);

    auth.enterForeground();
    // Clear blocked state via resume/authenticate flow on a fresh session grant.
    final auth2 = NoteAuthorization();
    addTearDown(auth2.dispose);
    await auth2.authorize(
      noteIds: [99],
      operation: NoteOperation.attachment,
      authenticate: () async => true,
    );
    final reopened = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth2,
      noteId: 99,
      isLocked: true,
      loader: (_) async {
        decodeCount++;
        return Uint8List.fromList([4, 4, 4]);
      },
    );
    expect(reopened, [4, 4, 4]);
    expect(decodeCount, 3);

    // Deleting file returns null.
    f.deleteSync();
    final deleted = await NotePreviewScreen.debugGetThumbnail(
      f.path,
      authorization: auth2,
      noteId: 99,
      isLocked: true,
      loader: (_) async => Uint8List.fromList([5]),
    );
    expect(deleted, isNull);
  });
}
