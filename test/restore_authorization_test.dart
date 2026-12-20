import 'dart:async';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late NoteAuthorization auth;
  setUp(() => auth = NoteAuthorization());
  tearDown(() => auth.dispose());
  test(
    'restore authentication cannot grant note read or attachment access',
    () async {
      expect(await auth.authorizeRestore(() async => false), isFalse);
      expect(auth.requireRestore, throwsA(isA<NoteAccessDenied>()));
      expect(await auth.authorizeRestore(() async => true), isTrue);
      auth.requireRestore();
      expect(auth.allows(1, NoteOperation.read), isFalse);
      expect(auth.allows(1, NoteOperation.attachment), isFalse);
    },
  );
  testWidgets(
    'restore session expires and cannot be resurrected by route resume',
    (tester) async {
      auth.configureTimeout(const Duration(seconds: 1));
      await auth.authorizeRestore(() async => true);
      await tester.pump(const Duration(seconds: 2));
      expect(auth.requireRestore, throwsA(isA<NoteAccessDenied>()));
      await auth.resume(() async => true);
      expect(auth.requireRestore, throwsA(isA<NoteAccessDenied>()));
    },
  );
  test('backgrounding rejects a pending restore authentication', () async {
    final result = Completer<bool>();
    final pending = auth.authorizeRestore(() => result.future);
    auth.enterBackground();
    auth.enterForeground();
    result.complete(true);
    expect(await pending, isFalse);
    expect(auth.requireRestore, throwsA(isA<NoteAccessDenied>()));
  });
}
