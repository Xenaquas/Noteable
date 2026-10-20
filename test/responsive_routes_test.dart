import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/note_editor/note_editor_screen.dart';
import 'package:digital_memory/presentation/views/note_preview/note_preview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase drift;
  setUpAll(() async {
    await f.open();
    drift = AppDriftDatabase.inDirectory(f.directory.path);
  });
  tearDownAll(() async {
    await drift.close();
    await f.close();
  });
  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(800, 1280),
    const Size(1280, 800),
  ]) {
    for (final page in ['notes', 'tasks', 'schedule', 'editor', 'preview']) {
      testWidgets(
        '$page fits ${size.width}x${size.height} with enlarged text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final errors = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details.toString());
            previous?.call(details);
          };
          addTearDown(() => FlutterError.onError = previous);
          final Widget child = switch (page) {
            'notes' => const HomeScreen(initialTabIndex: 1),
            'tasks' => const HomeScreen(initialTabIndex: 2),
            'schedule' => const HomeScreen(initialTabIndex: 3),
            'editor' => const NoteEditorScreen(noteId: 1),
            _ => const NotePreviewScreen(noteId: 1),
          };
          await tester.pumpWidget(
            f.app(
              Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(1.8)),
                  child: child,
                ),
              ),
              drift: drift,
            ),
          );
          for (var i = 0; i < 15; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
          }
          expect(tester.takeException(), isNull, reason: errors.join('\n'));
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
