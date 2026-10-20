import 'dart:async';
import 'dart:io';

import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'productivity SQLite queries leave the UI isolate able to process input',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'noteable-query-responsiveness-',
      );
      final db = AppDriftDatabase.inDirectory(directory.path);
      try {
        await db.customSelect('SELECT 1').get();
        var heartbeat = false;
        final timer = Timer(
          const Duration(milliseconds: 10),
          () => heartbeat = true,
        );
        try {
          final rows = await db
              .customSelect(
                'WITH RECURSIVE numbers(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM numbers WHERE n<2000000) SELECT SUM(n) AS total FROM numbers',
              )
              .get();
          expect(rows.single.data['total'], 2000001000000);
          expect(
            heartbeat,
            isTrue,
            reason: 'Long SQLite work must not block UI events.',
          );
        } finally {
          timer.cancel();
        }
      } finally {
        await db.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
