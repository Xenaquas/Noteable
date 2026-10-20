import 'package:digital_memory/core/services/restore_journal.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  setUpAll(() => fixture.open(seed: false));
  tearDownAll(fixture.close);

  test(
    'recovery journal reopens with DELETE mode and FULL durability',
    () async {
      for (var attempt = 0; attempt < 2; attempt++) {
        final journal = await RestoreJournal.open(fixture.directory);
        try {
          expect(
            (await journal.database.rawQuery(
              'PRAGMA journal_mode',
            )).single.values.single,
            'delete',
          );
          expect(
            (await journal.database.rawQuery(
              'PRAGMA synchronous',
            )).single.values.single,
            2,
          );
          expect(await journal.read(), isNull);
        } finally {
          await journal.close();
        }
      }
    },
  );
}
