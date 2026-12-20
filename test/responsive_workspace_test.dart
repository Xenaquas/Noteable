import 'package:digital_memory/core/services/workspace_access.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/attachments_vm.dart';
import 'package:digital_memory/presentation/views/attachments/attachments_screen.dart';
import 'package:digital_memory/presentation/views/home/home_screen.dart';
import 'package:digital_memory/presentation/views/settings/settings_screen.dart';
import 'package:digital_memory/presentation/widgets/recovery_bootstrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

class _CountingAttachments extends AttachmentsViewModel {
  _CountingAttachments(PrivacyFixture f) : super(f.repo, f.authorization);
  int reads = 0;
  @override
  get items {
    reads++;
    return super.items;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase drift;
  setUpAll(() async {
    await f.open(seed: false);
    drift = AppDriftDatabase.inDirectory(f.directory.path);
    final db = await AppDatabase.instance.db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await db.insert('notes', {
      'title': 'A long public fixture title for layout verification',
      'content_plain': 'fixture',
      'content_json': '[{"insert":"fixture\\n"}]',
      'category': 'Personal',
      'created_at': now,
      'updated_at': now,
    });
    for (var i = 0; i < 30; i++) {
      await db.insert('attachments', {
        'note_id': id,
        'type': 'file',
        'path': '${f.directory.path}/$i.txt',
        'name': 'A long fixture filename $i.txt',
        'created_at': now,
        'sort_index': i,
      });
    }
  });
  tearDownAll(() async {
    await drift.close();
    await f.close();
  });

  testWidgets(
    'File Manager filters once per build, not for every visible row',
    (tester) async {
      final vm = _CountingAttachments(f);
      await tester.runAsync(vm.load);
      await tester.pumpWidget(
        f.app(
          ProviderScope(
            overrides: [attachmentsVmProvider.overrideWith((ref) => vm)],
            child: const AttachmentsScreen(),
          ),
          drift: drift,
        ),
      );
      await tester.pump();
      expect(find.textContaining('A long fixture filename'), findsWidgets);
      expect(vm.reads, lessThanOrEqualTo(2));
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(800, 1280),
    const Size(1280, 800),
  ]) {
    for (final page in ['home', 'files', 'settings', 'recovery']) {
      testWidgets(
        '$page fits ${size.width}x${size.height} with enlarged text',
        (tester) async {
          final layoutErrors = <String>[];
          final previousHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            layoutErrors.add(details.toString());
            previousHandler?.call(details);
          };
          addTearDown(() => FlutterError.onError = previousHandler);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final child = switch (page) {
            'home' => const HomeScreen(),
            'files' => const AttachmentsScreen(),
            'settings' => const SettingsScreen(),
            _ => RecoveryPanel(busy: false, onRetry: () {}),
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
          await tester.pump(const Duration(seconds: 1));
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(
            tester.takeException(),
            isNull,
            reason: layoutErrors.join('\n'),
          );
          await tester.pumpWidget(const SizedBox());
          WorkspaceAccess.recoveryRequired.value = false;
        },
      );
    }
  }
}
