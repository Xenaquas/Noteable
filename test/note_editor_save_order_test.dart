import 'package:digital_memory/domain/entities/attachment_entity.dart';
import 'dart:async';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

// Only the write boundary is delayed/failed; actual persistence remains SQLite.
class _ObservedRepository extends NoteRepository {
  _ObservedRepository(NoteAuthorization authorization)
    : super(AppDatabase.instance, authorization: authorization);
  int writes = 0;
  bool failNext = false;
  Completer<void>? pauseNext;
  @override
  Future<int> saveNoteWithAttachments(NoteEntity note, List<AttachmentEntity> attachments) async {
    writes++;
    final pause = pauseNext;
    pauseNext = null;
    if (pause != null) await pause.future;
    if (failNext) {
      failNext = false;
      throw StateError('Injected storage fault');
    }
    return super.saveNoteWithAttachments(note, attachments);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  late _ObservedRepository observed;
  setUpAll(() => fixture.open(seed: false));
  setUp(() {
    fixture.resetSession();
    observed = _ObservedRepository(fixture.authorization);
    fixture.repo = observed;
  });
  tearDownAll(fixture.close);

  Future<int> open(
    WidgetTester tester, {
    bool newNote = false,
    bool pushed = false,
  }) async {
    final id = newNote
        ? null
        : await tester.runAsync(
            () => observed.upsert(
              NoteEntity(
                id: null,
                title: 'Persistence fixture',
                category: 'Personal',
                contentJson: '[{"insert":"initial\\n"}]',
                contentPlain: 'initial',
                isLocked: false,
                isPinned: false,
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            ),
          );
    observed.writes = 0;
    final editor = NoteEditorScreen(noteId: id);
    await tester.pumpWidget(
      fixture.app(
        pushed
            ? Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute<void>(builder: (_) => editor)),
                    child: const Text('Open editor'),
                  ),
                ),
              )
            : editor,
      ),
    );
    if (pushed) await tester.tap(find.text('Open editor'));
    await pumpUntil(
      tester,
      () => find.byType(quill.QuillEditor).evaluate().isNotEmpty,
    );
    if (id != null) {
      var ready = false;
      observed.listAttachments(id).then((_) => ready = true);
      // Drain fake frame microtasks as well as real SQLite completion events.
      await pumpUntil(tester, () => ready);
    }
    await tester.pump();
    return id ?? 0;
  }

  Future<void> edit(WidgetTester tester, String text) async {
    final controller = tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller;
    controller.replaceText(
      0,
      controller.document.length - 1,
      text,
      TextSelection.collapsed(offset: text.length),
    );
    await tester.pump();
  }

  testWidgets(
    'rapid body edits debounce once and cursor movement does not save',
    (tester) async {
      final id = await open(tester);
      final controller = tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller;
      controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        quill.ChangeSource.local,
      );
      await tester.pump(const Duration(seconds: 3));
      expect(observed.writes, 0);
      await edit(tester, 'revision one');
      await edit(tester, 'revision two');
      await tester.pump(const Duration(seconds: 3));
      await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
      expect(observed.writes, 1);
      expect(
        (await tester.runAsync(() => observed.getNote(id)))!.contentPlain ==
            'revision two',
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'new blank note autofocus and Back pops without discard dialog or saving',
    (tester) async {
      await open(tester, newNote: true, pushed: true);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      expect(find.text('Discard changes?'), findsNothing);
      await pumpUntil(
        tester,
        () => find.byType(NoteEditorScreen).evaluate().isEmpty,
      );
      expect(observed.writes, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'existing note title cursor and selection change does not mark dirty or save on Back',
    (tester) async {
      await open(tester, pushed: true);
      final titleField = find.byType(TextField).first;
      final titleController = tester.widget<TextField>(titleField).controller!;
      titleController.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.pump(const Duration(seconds: 3));
      expect(observed.writes, 0);
      expect(find.text('Unsaved'), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      expect(find.text('Discard changes?'), findsNothing);
      await pumpUntil(
        tester,
        () => find.byType(NoteEditorScreen).evaluate().isEmpty,
      );
      expect(observed.writes, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('edits during a pending save commit as a second revision', (
    tester,
  ) async {
    final id = await open(tester);
    final pending = Completer<void>();
    observed.pauseNext = pending;
    await edit(tester, 'first revision');
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => observed.writes == 1);
    await edit(tester, 'newer revision');
    pending.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect(
      (await tester.runAsync(() => observed.getNote(id)))!.contentPlain ==
          'newer revision',
      isTrue,
    );
    expect(observed.writes, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('storage failure retains dirty content and never claims Saved', (
    tester,
  ) async {
    await open(tester);
    observed.failNext = true;
    await edit(tester, 'pending revision');
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => observed.writes == 1);
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Save failed'), findsOneWidget);
    // Disposal must not schedule a second stale write.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(observed.writes, 1);
  });

  testWidgets('new note title and body autosave together', (tester) async {
    await open(tester, newNote: true);
    await tester.enterText(
      find.byType(TextField).first,
      'New persistence fixture',
    );
    await edit(tester, 'new body');
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    final notes = await tester.runAsync(() => observed.listNotes());
    expect(
      notes!.where((note) => note.title == 'New persistence fixture').length,
      1,
    );
    expect(
      notes
              .singleWhere((note) => note.title == 'New persistence fixture')
              .contentPlain ==
          'new body',
      isTrue,
    );
    expect(observed.writes, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('rapid body edits and Back flush before the debounce fires', (
    tester,
  ) async {
    final id = await open(tester, pushed: true);
    await edit(tester, 'rapid first');
    await edit(tester, 'rapid final');
    expect(observed.writes, 0);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    expect(find.text('Discard changes?'), findsNothing);
    await pumpUntil(
      tester,
      () => find.byType(NoteEditorScreen).evaluate().isEmpty,
    );
    expect(observed.writes, 1);
    expect(
      (await tester.runAsync(() => observed.getNote(id)))!.contentPlain,
      'rapid final',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'format and Insert preserve controller selection and usable focus',
    (tester) async {
      final id = await open(tester);
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      final controller = editor.controller;
      const cursor = TextSelection.collapsed(offset: 3);
      controller.updateSelection(cursor, quill.ChangeSource.local);
      editor.focusNode.requestFocus();
      await tester.pump();
      await tester.ensureVisible(find.byTooltip('Format'));
      await tester.tap(find.byTooltip('Format'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byTooltip('Bold'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to main toolbar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byTooltip('Insert'), findsOneWidget);
      // Verify system Back (handlePopRoute) also dismisses cleanly when pushed.
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.byTooltip('Insert'));
      await tester.tap(find.byTooltip('Insert'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Files'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        identical(
          tester
              .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
              .controller,
          controller,
        ),
        isTrue,
      );
      expect(controller.selection, cursor);
      editor.focusNode.requestFocus();
      await tester.pump();
      expect(editor.focusNode.hasFocus, isTrue);
      controller.replaceText(
        3,
        0,
        ' continued',
        const TextSelection.collapsed(offset: 13),
      );
      await tester.pump(const Duration(seconds: 3));
      await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
      expect(
        (await tester.runAsync(() => observed.getNote(id)))!.contentPlain,
        'ini continuedtial',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pause and resume retain pending body and controller', (
    tester,
  ) async {
    final id = await open(tester);
    final controller = tester
        .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
        .controller;
    await edit(tester, 'resumed revision');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => find.text('Saved').evaluate().isNotEmpty);
    expect(
      identical(
        tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .controller,
        controller,
      ),
      isTrue,
    );
    expect(
      (await tester.runAsync(() => observed.getNote(id)))!.contentPlain,
      'resumed revision',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Back waits for an already pending save before leaving', (
    tester,
  ) async {
    await open(tester, pushed: true);
    final pending = Completer<void>();
    observed.pauseNext = pending;
    await edit(tester, 'pending revision');
    await tester.pump(const Duration(seconds: 3));
    await pumpUntil(tester, () => observed.writes == 1);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    expect(find.byType(quill.QuillEditor), findsOneWidget);
    pending.complete();
    await pumpUntil(
      tester,
      () => find.text('Open editor').evaluate().isNotEmpty,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
