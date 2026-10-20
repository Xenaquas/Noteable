import 'package:flutter_test/flutter_test.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'support/phase1_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Phase1Fixture f;
  setUp(() async { f = Phase1Fixture(); await f.open(); });
  tearDown(() async { await f.close(); });
  test('parent subtask resubmission preserves identity and completion', () async {
    final id = await f.addTask(subtasks: ['A', 'B'], completedSubtasks: {0});
    final before = await f.tasks.subtasksFor(id);
    await f.tasks.replaceSubtasks(id, ['A', 'B']);
    final after = await f.tasks.subtasksFor(id);
    expect(after.map((s)=>s.id), before.map((s)=>s.id));
    expect(after.first.isCompleted, isTrue);
  });
  test('completion atomically deactivates all task reminders', () async {
    final id = await f.addTask(reminderAt: DateTime.utc(2030));
    await f.reminders.insert(ownerType: 'task', ownerId: id, fireAtUtc: DateTime.utc(2031));
    await f.tasks.toggleComplete(id, true);
    expect((await f.reminders.forOwner(ownerType: 'task', ownerId: id)).every((r)=>r.status==kReminderCanceled), isTrue);
  });
}
