import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/presentation/view_models/attachments_vm.dart';
import 'package:digital_memory/presentation/view_models/home_vm.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final f = PrivacyFixture();
  late AppDriftDatabase db;
  setUpAll(() async {
    await f.open(seed: false);
    db = AppDriftDatabase.inDirectory(f.directory.path);
  });
  tearDownAll(() async {
    await db.close();
    await f.close();
  });
  test(
    'Home refresh applies restored sort/view preferences and absent-key defaults',
    () async {
      await f.prefs.setString('home_sort', 'title');
      await f.prefs.setString('home_view_mode', 'grid');
      final vm = HomeViewModel(f.repo, f.authorization);
      try {
        await vm.init();
        expect(vm.viewMode, ViewMode.grid);
        await f.prefs.setString('home_sort', 'created');
        await f.prefs.setString('home_view_mode', 'list');
        await vm.loadNotes();
        expect(vm.sortOption, SortOption.created);
        expect(vm.viewMode, ViewMode.list);
        await f.prefs.remove('home_sort');
        await vm.loadNotes();
        expect(vm.sortOption, SortOption.updated);
      } finally {
        vm.dispose();
      }
    },
  );
  test(
    'File Manager refresh resets omitted portable filter/sort preferences',
    () async {
      await f.prefs.setString('attachments_filter', 'images');
      await f.prefs.setString('attachments_sort', 'nameZa');
      final vm = AttachmentsViewModel(f.repo, f.authorization);
      try {
        await vm.load();
        expect(vm.filter, AttachmentFilter.images);
        await f.prefs.remove('attachments_filter');
        await f.prefs.remove('attachments_sort');
        await vm.load();
        expect(vm.filter, AttachmentFilter.all);
        expect(vm.sort, AttachmentSort.newest);
      } finally {
        vm.dispose();
      }
    },
  );
  test(
    'Tasks refresh resets an omitted portable focus sort preference',
    () async {
      final tasks = TaskRepository(db), reminders = ReminderRepository(db);
      final vm = TasksViewModel(
        tasks,
        reminders,
        NotificationSyncService(reminders, tasks),
      );
      try {
        await f.prefs.setString('focus_sort', 'updated');
        await vm.load();
        expect(vm.focusSort, FocusSort.updated);
        await f.prefs.remove('focus_sort');
        await vm.load();
        expect(vm.focusSort, FocusSort.priority);
      } finally {
        vm.dispose();
      }
    },
  );
}
