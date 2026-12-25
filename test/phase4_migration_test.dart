import 'dart:io';

import 'package:notehaven/core/constants/app_constants.dart';
import 'package:notehaven/data/local/databases/app_drift_database.dart';
import 'package:drift_dev/api/migrations_common.dart' show ValidationOptions;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart';

const _tables = [
  'tasks',
  'schedules',
  'reminders',
  'task_subtasks',
  'task_labels',
  'task_label_links',
];

typedef _Rows = Map<String, List<Map<String, Object?>>>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> currentDdl;
  late Directory directory;

  setUpAll(() async {
    final source = await Directory.systemTemp.createTemp('noteable-schema-');
    final database = AppDriftDatabase.inDirectory(source.path);
    try {
      currentDdl = (await database.customSelect(_schemaQuery).get())
          .map((row) => row.read<String>('sql'))
          .toList();
      expect(currentDdl, hasLength(6));
      await database.validateDatabaseSchema(
        options: const ValidationOptions(validateDropped: true),
      );
    } finally {
      await database.close();
      await source.delete(recursive: true);
    }
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'noteable-drift-contract-',
    );
  });
  tearDown(() => directory.delete(recursive: true));

  // Synthetic fixture matrix covering v1 and v2 databases with/without
  // tasks.sort_index and schedules.note_id.
  for (final variant in [
    (version: 1, removeSort: true, removeNote: true),
    (version: 1, removeSort: true, removeNote: false),
    (version: 1, removeSort: false, removeNote: true),
    (version: 1, removeSort: false, removeNote: false),
    (version: 2, removeSort: true, removeNote: true),
    (version: 2, removeSort: true, removeNote: false),
    (version: 2, removeSort: false, removeNote: true),
    (version: 2, removeSort: false, removeNote: false),
  ]) {
    test('synthetic v${variant.version} contract retains all rows '
        '(task sort_index absent: ${variant.removeSort}, '
        'schedule note_id absent: ${variant.removeNote})', () async {
      final expected = _buildFixture(
        directory,
        currentDdl,
        version: variant.version,
        removeSort: variant.removeSort,
        removeNote: variant.removeNote,
      );
      if (variant.removeSort) {
        for (final row in expected['tasks']!) {
          row['sort_index'] = 0;
        }
      }
      if (variant.removeNote) {
        for (final row in expected['schedules']!) {
          row['note_id'] = null;
        }
      }
      await _verifyAndReopen(directory, expected);
    });
  }

  test(
    'current v3 database retains populated data through two reopens',
    () async {
      final database = AppDriftDatabase.inDirectory(directory.path);
      try {
        await database.customSelect('SELECT 1').get();
      } finally {
        await database.close();
      }
      final raw = sqlite3.open(_path(directory));
      late _Rows expected;
      try {
        expect(raw.userVersion, 3);
        _seed(raw);
        expected = _readRows(raw);
      } finally {
        raw.dispose();
      }
      await _verifyAndReopen(directory, expected);
    },
  );

  test(
    'negative control: failed upgrade rolls back atomically without destructive reset',
    () async {
      final expected = _buildFixture(
        directory,
        currentDdl,
        version: 2,
        removeSort: true,
        removeNote: true,
      );
      final before = sqlite3.open(_path(directory));
      late List<Map<String, Object?>> schemaBefore;
      try {
        // Drop tasks table in a synthetic corrupted v2 DB so ALTER TABLE tasks
        // fails mid-upgrade; schedules/reminders/labels must remain intact and
        // user_version must stay 2 without destructive reset.
        before.execute('DROP TABLE "tasks"');
        schemaBefore = before
            .select(_schemaQuery)
            .map(Map<String, Object?>.of)
            .toList();
      } finally {
        before.dispose();
      }
      final database = AppDriftDatabase.inDirectory(directory.path);
      try {
        await expectLater(
          database.customSelect('SELECT * FROM schedules').get(),
          throwsA(
            predicate<Object>(
              (error) => error.toString().contains('no such table: tasks'),
            ),
          ),
        );
      } finally {
        await database.close();
      }
      final after = sqlite3.open(_path(directory));
      try {
        expect(after.userVersion, 2);
        expect(
          after
              .select('SELECT * FROM "schedules" ORDER BY rowid')
              .map(Map<String, Object?>.of)
              .toList(),
          expected['schedules'],
        );
        expect(
          after
              .select('SELECT * FROM "reminders" ORDER BY rowid')
              .map(Map<String, Object?>.of)
              .toList(),
          expected['reminders'],
        );
        expect(
          after.select(_schemaQuery).map(Map<String, Object?>.of).toList(),
          schemaBefore,
        );
        expect(
          after.select('PRAGMA integrity_check').single.values.single,
          'ok',
        );
      } finally {
        after.dispose();
      }
    },
  );
}

const _schemaQuery =
    'SELECT type, name, sql FROM sqlite_master '
    "WHERE name NOT LIKE 'sqlite_%' AND sql IS NOT NULL ORDER BY rowid";

String _path(Directory directory) => AppConstants.resolveDatabasePath(
      directory.path,
      primary: AppConstants.driftDatabaseName,
      legacy: AppConstants.legacyDriftDatabaseName,
    );

_Rows _buildFixture(
  Directory directory,
  List<String> currentDdl, {
  required int version,
  bool removeSort = false,
  bool removeNote = false,
}) {
  final raw = sqlite3.open(
    p.join(directory.path, AppConstants.legacyDriftDatabaseName),
  );
  try {
    for (var i = 0; i < currentDdl.length; i++) {
      var sql = currentDdl[i];
      // The capture follows generated table order; guard the exact target DDL.
      if (i == 0 && removeSort) {
        sql = _removeColumn(sql, 'sort_index', 'INTEGER NOT NULL DEFAULT 0');
      }
      if (i == 1 && removeNote) {
        sql = _removeColumn(sql, 'note_id', 'INTEGER NULL');
      }
      raw.execute(sql);
    }
    raw.userVersion = version;
    _seed(raw);
    return _readRows(raw);
  } finally {
    raw.dispose();
  }
}

String _removeColumn(String sql, String column, String definition) {
  final pattern = RegExp('"$column" $definition, ', caseSensitive: false);
  expect(
    pattern.allMatches(sql),
    hasLength(1),
    reason: 'Synthetic fixture must remove exactly the documented column',
  );
  return sql.replaceFirst(pattern, '');
}

void _seed(Database raw) {
  void insert(String table, Map<String, Object?> values) {
    final columns = raw
        .select('PRAGMA table_info("$table")')
        .map((row) => row['name'])
        .toSet();
    final present = Map<String, Object?>.fromEntries(
      values.entries.where((entry) => columns.contains(entry.key)),
    );
    raw.execute(
      'INSERT INTO "$table" (${present.keys.map((key) => '"$key"').join(', ')}) '
      'VALUES (${List.filled(present.length, '?').join(', ')})',
      present.values.toList(),
    );
  }

  const times = {'created_at': 1730000000, 'updated_at': 1730000123};
  insert('tasks', {
    'id': 17,
    'title': 'Retained task 📝',
    'description': 'Keep details',
    'is_completed': 1,
    'priority': 1,
    'sort_index': 8,
    'due_at': 1730001000,
    'reminder_at': 1730000900,
    'recurrence_rule': 'FREQ=WEEKLY',
    'notification_id': 'task-handle',
    'note_id': 51,
    ...times,
  });
  insert('tasks', {'id': 29, 'title': 'Nullable task', ...times});
  insert('schedules', {
    'id': 31,
    'title': 'Retained schedule',
    'description': 'Keep schedule',
    'start_at': 1730002000,
    'end_at': 1730005600,
    'is_all_day': 1,
    'recurrence_rule': 'FREQ=DAILY',
    'reminder_at': 1730001900,
    'notification_id': 'schedule-handle',
    'note_id': 51,
    'location': 'Saved location',
    ...times,
  });
  insert('schedules', {
    'id': 32,
    'title': 'Nullable schedule',
    'start_at': 1730010000,
    ...times,
  });
  insert('task_subtasks', {
    'id': 41,
    'task_id': 17,
    'title': 'Retained subtask',
    'is_completed': 1,
    'sort_index': 3,
    ...times,
  });
  insert('task_labels', {
    'id': 43,
    'name': 'Retained label',
    'color': '#123456',
    ...times,
  });
  insert('task_label_links', {'task_id': 17, 'label_id': 43});
  for (final owner in [
    (61, 'task', 17),
    (62, 'schedule', 31),
    (63, 'note', 51),
  ]) {
    insert('reminders', {
      'id': owner.$1,
      'owner_type': owner.$2,
      'owner_id': owner.$3,
      'fire_at': 1730001900,
      'status': owner.$1 - 61,
      'notification_id': 'reminder-${owner.$1}',
      ...times,
    });
  }
}

_Rows _readRows(Database raw) => {
  for (final table in _tables)
    table: raw
        .select('SELECT * FROM "$table" ORDER BY rowid')
        .map(Map<String, Object?>.of)
        .toList(),
};

Future<void> _verifyAndReopen(Directory directory, _Rows expected) async {
  for (var attempt = 0; attempt < 2; attempt++) {
    final database = AppDriftDatabase.inDirectory(directory.path);
    try {
      await database.validateDatabaseSchema(
        options: const ValidationOptions(validateDropped: true),
      );
      expect(
        (await database.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        3,
      );
      for (final table in _tables) {
        expect(
          (await database
                  .customSelect('SELECT * FROM "$table" ORDER BY rowid')
                  .get())
              .map((row) => row.data)
              .toList(),
          expected[table],
          reason: table,
        );
      }
      expect(
        (await database.customSelect('PRAGMA integrity_check').getSingle())
            .read<String>('integrity_check'),
        'ok',
      );
      expect(
        await database.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      // Declaration checks do not claim foreign-key enforcement is enabled.
      expect(
        await database
            .customSelect('PRAGMA foreign_key_list(task_subtasks)')
            .get(),
        hasLength(1),
      );
      expect(
        await database
            .customSelect('PRAGMA foreign_key_list(task_label_links)')
            .get(),
        hasLength(2),
      );
    } finally {
      await database.close();
    }
  }
}
