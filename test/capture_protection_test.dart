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

  testWidgets('CaptureProtectionService passes monotonic epochs and stays fail-closed when native retains FLAG_SECURE', (tester) async {
    final recorded = <(bool, int)>[];
    final service = CaptureProtectionService(
      setNativeSecureWithEpoch: (secure, epoch) async {
        recorded.add((secure, epoch));
        // Simulate native retaining FLAG_SECURE when clear arrives unfocused/paused.
        return true;
      },
    );

    await service.acquireScope('vault');
    service.releaseScope('vault');
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump();
    await tester.pump();

    expect(recorded.length, greaterThanOrEqualTo(2));
    expect(recorded.first.$1, isTrue);
    expect(recorded.last.$1, isFalse);
    // Epochs strictly increase.
    for (var i = 1; i < recorded.length; i++) {
      expect(recorded[i].$2, greaterThan(recorded[i - 1].$2));
    }
    // Native reported true (retained), so Dart must NOT claim unprotected.
    expect(service.nativeSecure, isTrue);
  });
}
