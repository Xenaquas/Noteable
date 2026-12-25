import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/search_vm.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = PrivacyFixture();
  late AppDriftDatabase drift;
  late TaskRepository tasks;
  late ScheduleRepository schedules;

  setUpAll(() async {
    await fixture.open();
    drift = AppDriftDatabase();
    tasks = TaskRepository(drift);
    schedules = ScheduleRepository(drift);
    final base = DateTime.utc(2026, 12, 20, 10);

    await schedules.upsertSchedule(
      title: 'SYNTH_SEARCH_UNLINKED',
      startAtUtc: base,
      endAtUtc: base.add(const Duration(hours: 1)),
    );
    await schedules.upsertSchedule(
      title: 'SYNTH_SEARCH_PUBLIC_LINKED',
      startAtUtc: base,
      endAtUtc: base.add(const Duration(hours: 1)),
      noteId: 1,
    );
    await schedules.upsertSchedule(
      title: 'SYNTH_SEARCH_LOCKED_LINKED',
      startAtUtc: base,
      endAtUtc: base.add(const Duration(hours: 1)),
      noteId: 2,
    );
    await schedules.upsertSchedule(
      title: 'SYNTH_SEARCH_MISSING_LINKED',
      startAtUtc: base,
      endAtUtc: base.add(const Duration(hours: 1)),
      noteId: 999,
    );
  });

  tearDownAll(() async {
    await drift.close();
    await fixture.close();
  });

  test('SearchViewModel excludes schedules linked to locked or missing notes', () async {
    final vm = SearchViewModel(
      fixture.repo,
      tasks,
      scheduleRepo: schedules,
    );
    addTearDown(vm.dispose);

    vm.query = 'SYNTH_SEARCH_';
    await vm.searchNow();

    final titles = vm.results
        .where((r) => r.type == SearchResultType.schedule)
        .map((r) => r.schedule!.title)
        .toList();

    expect(titles, contains('SYNTH_SEARCH_UNLINKED'));
    expect(titles, contains('SYNTH_SEARCH_PUBLIC_LINKED'));
    expect(titles, isNot(contains('SYNTH_SEARCH_LOCKED_LINKED')));
    expect(titles, isNot(contains('SYNTH_SEARCH_MISSING_LINKED')));
  });
}
