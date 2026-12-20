import 'dart:io';
import 'dart:ui' as ui;
import 'package:digital_memory/presentation/views/home/locked_notes_page.dart';
import 'package:digital_memory/presentation/views/home/widgets/locked_vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/privacy_fixture.dart';

class _LockedSession extends VaultSession {
  _LockedSession(super.authorization);
  @override
  bool get unlocked => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture fixture;
  setUp(() async {
    fixture = PrivacyFixture();
    await fixture.open();
  });
  tearDown(() => fixture.close());
  for (final config in [
    (const Size(320, 600), 2.0, false),
    (const Size(1024, 768), 1.0, true),
  ]) {
    testWidgets('locked private page ${config.$1.width} px scale ${config.$2}', (
      tester,
    ) async {
      tester.view.physicalSize = config.$1;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = _LockedSession(fixture.authorization);
      final key = GlobalKey();
      await tester.pumpWidget(
        fixture.app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(config.$2)),
              child: Theme(
                data: ThemeData(
                  brightness: config.$3 ? Brightness.dark : Brightness.light,
                ),
                child: RepaintBoundary(
                  key: key,
                  child: LockedNotesPage(
                    notes: const [],
                    attachmentsFor: (_) => [],
                    vaultSession: session,
                  ),
                ),
              ),
            ),
          ),
          shield: false,
        ),
      );
      await tester.pump();
      expect(find.text('Private Notes are locked'), findsOneWidget);
      expect(find.text('PRIVATE TITLE'), findsNothing);
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        expect(bytes, isNotNull);
        final tempDir = await Directory.systemTemp.createTemp(
          'notehaven_phase03_',
        );
        try {
          final file = File(
            '${tempDir.path}/locked-${config.$1.width.toInt()}${config.$3 ? '-dark' : ''}.png',
          );
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          expect(await file.length(), greaterThan(0));
        } finally {
          await tempDir.delete(recursive: true);
        }
      });
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    });
  }
}
