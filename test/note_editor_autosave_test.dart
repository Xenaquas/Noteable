import 'dart:convert';

import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  setUpAll(() => fixture.open(seed: false));
  setUp(fixture.resetSession);
  tearDownAll(fixture.close);

  testWidgets('loaded rich-text body edits autosave and survive reopen', (
    tester,
  ) async {
    final id = (await tester.runAsync(
      () => fixture.repo.upsert(
        NoteEntity(
          id: null,
          isLocked: false,
          isPinned: false,
          title: 'Editor persistence fixture',
          category: 'Personal',
          contentJson: jsonEncode([
            {
              'insert': 'initial',
              'attributes': {'bold': true},
            },
            {'insert': '\n'},
          ]),
          contentPlain: 'initial',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ),
    ))!;
    await tester.pumpWidget(fixture.app(NoteEditorScreen(noteId: id)));
    await pumpUntil(
      tester,
      () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
    );
    final controller = tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller;
    controller.replaceText(
      7,
      0,
      ' amended',
      const TextSelection.collapsed(offset: 15),
    );
    final expectedDelta = controller.document.toDelta().toJson();
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    final saved = await tester.runAsync(() => fixture.repo.getNote(id));
    expect(jsonDecode(saved!.contentJson), expectedDelta);
    // Boolean assertions keep note bodies out of committed failure logs.
    expect(saved.contentPlain == 'initial amended', isTrue);
    expect(
      (jsonDecode(saved.contentJson) as List).any(
        (dynamic op) => op['attributes']?['bold'] == true,
      ),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(fixture.app(NoteEditorScreen(noteId: id)));
    await pumpUntil(
      tester,
      () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
    );
    final reopened = tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller;
    expect(reopened.document.toPlainText().trim() == 'initial amended', isTrue);
    expect(reopened.document.toDelta().toJson(), expectedDelta);
    expect(
      (await tester.runAsync(() => AppDatabase.instance.db))!.isOpen,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
