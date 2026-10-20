import 'package:digital_memory/core/services/workspace_restore.dart';
import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/presentation/widgets/recovery_bootstrap.dart';
import 'package:digital_memory/domain/entities/note_entity.dart';
import 'package:flutter/services.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _CanceledPicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  setUpAll(() => fixture.open(seed: false));
  tearDownAll(fixture.close);
  testWidgets(
    'single-note export picker scrolls in a small landscape viewport',
    (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final id = (await tester.runAsync(
        () => fixture.repo.insertNote(
          NoteEntity(
            id: null,
            title: 'Public export fixture',
            category: 'Personal',
            contentJson: '[]',
            contentPlain: '',
            isLocked: false,
            isPinned: false,
            createdAt: DateTime.utc(2030),
            updatedAt: DateTime.utc(2030),
          ),
        ),
      ))!;
      try {
        await tester.pumpWidget(fixture.app(const SettingsScreen()));
        await tester.scrollUntilVisible(
          find.text('Export Single Note'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Export Single Note'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export Single Note'));
        await pumpUntil(
          tester,
          () => find.text('Select a note').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Public export fixture'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => fixture.repo.deleteNote(id));
      }
    },
  );
  testWidgets(
    'backup passphrase remains usable in landscape with the keyboard open',
    (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(fixture.app(const SettingsScreen()));
      await tester.scrollUntilVisible(
        find.text('Encrypted Workspace Backup'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Encrypted Workspace Backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Encrypted Workspace Backup'));
      await pumpUntil(
        tester,
        () => find.text('Create backup passphrase').evaluate().isNotEmpty,
      );
      tester.view.viewInsets = FakeViewPadding(bottom: 140);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Backup canceled.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'pending recovery hides cached content, semantics and keyboard focus',
    (tester) async {
      final controller = TextEditingController(
        text: 'synthetic cached content',
      );
      final focus = FocusNode();
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          fixture.app(
            RecoveryGuard(
              root: fixture.directory,
              preferences: fixture.prefs,
              child: Scaffold(
                body: TextField(controller: controller, focusNode: focus),
              ),
            ),
          ),
        );
        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        WorkspaceAccess.recoveryRequired.value = true;
        await tester.pump();
        expect(find.text('synthetic cached content'), findsNothing);
        expect(find.bySemanticsLabel('synthetic cached content'), findsNothing);
        expect(find.text('Workspace recovery needs attention'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
        expect(controller.text, 'synthetic cached content');
        expect(focus.hasFocus, isFalse);
      } finally {
        await tester.pumpWidget(const SizedBox());
        WorkspaceAccess.recoveryRequired.value = false;
        semantics.dispose();
        focus.dispose();
        controller.dispose();
      }
    },
  );
  testWidgets(
    'canceling the Settings restore picker never shows verified success',
    (tester) async {
      FilePicker.platform = _CanceledPicker();
      await tester.pumpWidget(
        fixture.app(
          ProviderScope(
            overrides: [
              workspaceRestoreReleaseEnabledProvider.overrideWithValue(true),
            ],
            child: const SettingsScreen(),
          ),
        ),
      );
      final action = find.text('Restore from File');
      await tester.scrollUntilVisible(
        action,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.text('Restore canceled.'), findsOneWidget);
      expect(find.text('Restore verified'), findsNothing);
      expect(find.text('Restore successful'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      expect(await tester.runAsync(() => fixture.repo.listNotes()), isEmpty);
    },
  );
}
