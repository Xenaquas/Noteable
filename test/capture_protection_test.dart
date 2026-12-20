import 'package:digital_memory/core/services/capture_protection_service.dart';
import 'package:digital_memory/presentation/views/home/widgets/locked_vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CaptureProtectionService enforces fail-closed FLAG_SECURE scopes and post-frame release', (tester) async {
    final calls = <bool>[];
    final service = CaptureProtectionService(
      setNativeSecure: (secure) async {
        calls.add(secure);
        return secure;
      },
    );

    expect(service.nativeSecure, isTrue);
    expect(service.isProtected, isFalse);

    await service.acquireScope('private_note_preview_2');
    expect(service.isProtected, isTrue);
    expect(service.nativeSecure, isTrue);
    expect(calls.last, isTrue);

    // Concurrent lifecycle protection keeps nativeSecure true even after scope release.
    service.syncHostState(authorizationProtected: true, lifecycleProtected: false);
    service.releaseScope('private_note_preview_2');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(service.isProtected, isTrue);
    expect(service.nativeSecure, isTrue);

    // Clearing authorization schedules post-frame clear once no scopes remain.
    service.syncHostState(authorizationProtected: false, lifecycleProtected: false);
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump();
    await tester.pump();
    expect(service.isProtected, isFalse);
    expect(service.nativeSecure, isFalse);
    expect(calls.last, isFalse);
  });

  testWidgets('Unauthenticated Vault card and QuickCard redact lockedCount and empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LockedNotesQuickCard(
                  lockedCount: 5,
                  unlocked: false,
                  onTap: () {},
                ),
                LockedNotesQuickCard(
                  lockedCount: 0,
                  unlocked: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Authenticate to open'), findsNWidgets(2));
    expect(find.textContaining('5 secured'), findsNothing);
    expect(find.text('Tap to add privacy'), findsNothing);
  });
}
