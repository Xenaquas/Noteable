import 'dart:convert';
import 'dart:io';
import 'package:digital_memory/core/services/notification_sync_service.dart';
import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/data/repositories/note_repository.dart';
import 'package:digital_memory/data/repositories/task_repository.dart';
import 'package:digital_memory/data/repositories/reminder_repository.dart';
import 'package:digital_memory/data/repositories/schedule_repository.dart';
import 'package:digital_memory/presentation/view_models/di.dart';
import 'package:digital_memory/presentation/view_models/tasks_vm.dart';
import 'package:digital_memory/presentation/views/tasks/task_editor_screen.dart';
import 'package:digital_memory/presentation/views/schedule/schedule_tab.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Explicit task-owned disposable AVD only; no reset or platform mocks.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Phase 4 real Android productivity and notification lifecycle', (
    tester,
  ) async {
    final root = await getApplicationDocumentsDirectory();
    final marker = File('${root.path}/phase3-qa.role');
    expect(
      {
        'source_reopened',
        'recovered',
        'target_retry',
      }.contains((await marker.readAsString()).trim()),
      isTrue,
    );
    final role = (await File(
      '${root.path}/phase3-phasefour.role',
    ).readAsString()).trim();
    expect(
      {
        'full',
        'denied',
        'regranted',
        'inexact',
        'reopened',
        'rebooted',
      }.contains(role),
      isTrue,
    );
    final stateFile = File('${root.path}/phase3-phasefour.json');
    final db = AppDriftDatabase();
    final tasks = TaskRepository(db);
    final reminders = ReminderRepository(db);
    final plugin = FlutterLocalNotificationsPlugin();
    final service = NotificationSyncService(reminders, tasks, plugin: plugin);
    final vm = TasksViewModel(tasks, reminders, service);
    final results = <String, Object?>{'role': role, 'api': 35};
    final auth = NoteAuthorization();
    final notes = NoteRepository(AppDatabase.instance, authorization: auth);
    final prefs = await SharedPreferences.getInstance();
    Future<List<int>> ownerIds(int task) async =>
        (await reminders.forOwner(ownerType: 'task', ownerId: task))
            .map((r) => int.tryParse(r.notificationId ?? ''))
            .whereType<int>()
            .toList();
    Future<void> noPending(Iterable<int> ids) async {
      final pending = await plugin.pendingNotificationRequests();
      expect(pending.where((p) => ids.contains(p.id)), isEmpty);
    }

    try {
      await Future.wait([service.init(), service.init(), service.init()]);
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()!;
      results['notificationPermission'] = await android
          .areNotificationsEnabled();
      results['exactAlarmPermission'] = await android
          .canScheduleExactNotifications();
      if (role == 'full') {
        expect(results['notificationPermission'], isTrue);
        expect(results['exactAlarmPermission'], isTrue);
        final originalTasks = (await tasks.allTasks()).map((t) => t.id).toSet();
        final taskId = await tasks.saveTask(
          const TasksCompanion(title: Value('QA phase4 parent')),
          subtasks: [
            const SubtaskEdit(title: 'A', completed: true),
            const SubtaskEdit(title: 'B'),
          ],
        );
        final before = await tasks.subtasksFor(taskId);
        final parent = (await tasks.getTask(taskId))!;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              taskRepoProvider.overrideWithValue(tasks),
              reminderRepoProvider.overrideWithValue(reminders),
              notificationSyncServiceProvider.overrideWithValue(service),
              tasksVmProvider.overrideWith(
                (ref) => TasksViewModel(tasks, reminders, service),
              ),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TaskEditorScreen(task: parent),
                      ),
                    ),
                    child: const Text('Open native editor'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open native editor'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final buttons = find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == 'Save task',
          );
          if (buttons.evaluate().isNotEmpty &&
              tester.widget<IconButton>(buttons).onPressed != null) {
            break;
          }
        }
        await tester.enterText(
          find.byType(TextField).first,
          'QA phase4 edited parent',
        );
        final save = tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Save task',
              ),
            )
            .onPressed!;
        save();
        save();
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if ((await tasks.getTask(taskId))!.title ==
              'QA phase4 edited parent') {
            break;
          }
        }
        var children = await tasks.subtasksFor(taskId);
        expect(children.map((s) => s.id), before.map((s) => s.id));
        expect(children.first.isCompleted, isTrue);
        expect((await tasks.allTasks()).length, originalTasks.length + 1);
        results['T01_T04'] = 'PASS native editor and duplicate callback';
        await tester.pumpWidget(const SizedBox());
        await tasks.saveTask(
          TasksCompanion(id: Value(taskId)),
          subtasks: [
            SubtaskEdit(id: before[1].id, title: 'B renamed'),
            SubtaskEdit(id: before[0].id, title: 'A', completed: true),
          ],
        );
        children = await tasks.subtasksFor(taskId);
        expect(children.map((s) => s.id), [before[1].id, before[0].id]);
        expect(children[1].isCompleted, isTrue);
        results['T03'] = 'PASS native IDs/order/completion';
        await tasks.saveTask(TasksCompanion(id: Value(taskId)), subtasks: []);
        expect(await tasks.subtasksFor(taskId), isEmpty);
        results['T02'] = 'PASS empty collection';
        await tasks.saveTask(
          TasksCompanion(id: Value(taskId)),
          subtasks: [
            const SubtaskEdit(title: 'durable completed', completed: true),
          ],
        );
        final completedChild = (await tasks.subtasksFor(taskId)).single.id;
        final at = DateTime.now().toUtc().add(const Duration(seconds: 8));
        final dueTask = await vm.saveTask(
          title: 'QA phase4 cancel before due',
          dueAt: at,
          reminderAt: at,
        );
        await reminders.insert(
          ownerType: 'task',
          ownerId: dueTask,
          fireAtUtc: at.add(const Duration(days: 1)),
        );
        await service.reconcile();
        final canceledIds = await ownerIds(dueTask);
        expect(canceledIds.length, 2);
        await vm.toggleComplete((await tasks.getTask(dueTask))!);
        await noPending(canceledIds);
        await binding.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 10)),
        );
        expect(
          (await plugin.getActiveNotifications()).where(
            (n) => canceledIds.contains(n.id),
          ),
          isEmpty,
        );
        results['T05'] =
            'PASS canceled before real due window; no active notification';
        final b1 = await vm.saveTask(
          title: 'QA phase4 bulk1',
          reminderAt: DateTime.now().toUtc().add(const Duration(days: 2)),
        );
        final b2 = await vm.saveTask(
          title: 'QA phase4 bulk2',
          reminderAt: DateTime.now().toUtc().add(const Duration(days: 3)),
        );
        final bulkIds = [...await ownerIds(b1), ...await ownerIds(b2)];
        await vm.markTasksComplete([
          (await tasks.getTask(b1))!,
          (await tasks.getTask(b2))!,
        ]);
        await noPending(bulkIds);
        results['T06'] = 'PASS native bulk cancellation';
        await vm.toggleComplete((await tasks.getTask(b1))!);
        expect(await ownerIds(b1), isNotEmpty);
        results['T09'] = 'PASS future reopen';
        final deleteIds = await ownerIds(b1);
        await vm.delete((await tasks.getTask(b1))!);
        await noPending(deleteIds);
        expect(
          await reminders.forOwner(ownerType: 'task', ownerId: b1),
          isEmpty,
        );
        results['T07'] = 'PASS native deletion cancellation';
        final future = DateTime.fromMillisecondsSinceEpoch((DateTime.now().millisecondsSinceEpoch ~/ 1000) * 1000, isUtc: true).add(const Duration(days: 15));
        final changed = await vm.saveTask(
          title: 'QA phase4 due shift',
          dueAt: future,
          reminderAt: future.subtract(const Duration(minutes: 5)),
        );
        final oldIds = await ownerIds(changed);
        final current = (await tasks.getTask(changed))!;
        await vm.saveTask(
          id: changed,
          title: current.title,
          dueAt: future.add(const Duration(days: 1)),
          reminderAt: current.reminderAt,
        );
        final active = (await reminders.forOwner(
          ownerType: 'task',
          ownerId: changed,
        )).where((r) => r.status == kReminderScheduled).single;
        expect(
          active.fireAt.isAtSameMomentAs(
            future
                .add(const Duration(days: 1))
                .subtract(const Duration(minutes: 5)),
          ),
          isTrue,
        );
        await noPending(oldIds);
        results['T08'] = 'PASS shifted reminder and canceled prior ID';
        final privateRows = await (await AppDatabase.instance.db).query(
          'notes',
          columns: ['id'],
          where: 'is_locked=1 AND is_deleted=0',
          limit: 1,
        );
        expect(privateRows, isNotEmpty);
        final privateId = privateRows.single['id'] as int;
        final noteReminder = await reminders.insert(
          ownerType: 'note',
          ownerId: privateId,
          fireAtUtc: DateTime.now().toUtc().add(const Duration(seconds: 6)),
        );
        await service.reconcile();
        final noteRow = (await reminders.all()).firstWhere(
          (r) => r.id == noteReminder,
        );
        final noteNotif = int.parse(noteRow.notificationId!);
        final pending = (await plugin.pendingNotificationRequests()).firstWhere(
          (p) => p.id == noteNotif,
        );
        expect(pending.title, 'Note reminder');
        expect(pending.body, contains('Open the app'));
        expect((await notes.getNoteSummary(privateId))!.title, 'Locked note');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              noteRepoProvider.overrideWithValue(notes),
              scheduleRepoProvider.overrideWithValue(ScheduleRepository(db)),
              reminderRepoProvider.overrideWithValue(reminders),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: const MaterialApp(home: Scaffold(body: ScheduleTab())),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        results['T18'] = 'PASS redacted pending content; locked Schedule load';
        await tester.pumpWidget(const SizedBox());
        await binding.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 8)),
        );
        final delivered = (await plugin.getActiveNotifications())
            .where((n) => n.id == noteNotif)
            .toList();
        expect(delivered, hasLength(1));
        expect(delivered.single.title, 'Note reminder');
        results['actualNativeDelivery'] =
            'PASS generic locked-note notification observed by native active API';
        await plugin.cancel(noteNotif);
        final longAt = DateTime.now().toUtc().add(const Duration(days: 30));
        final longTask = await vm.saveTask(
          title: 'QA phase4 thirty days',
          reminderAt: longAt,
        );
        final longIds = await ownerIds(longTask);
        expect(longIds, hasLength(1));
        expect(
          (await plugin.pendingNotificationRequests()).any(
            (p) => p.id == longIds.single,
          ),
          isTrue,
        );
        results['T16'] =
            'PASS native pending 30-day one-shot registration; delivery date not elapsed';
        await service.enterForeground();
        await service.enterBackground();
        await service.enterForeground();
        await noPending(canceledIds);
        expect(
          (await plugin.pendingNotificationRequests()).any(
            (p) => p.id == longIds.single,
          ),
          isTrue,
        );
        results['T14'] =
            'PASS foreground/background native registration retained';
        await service.enterBackground();
        final bootAt = DateTime.now().toUtc().add(const Duration(seconds: 150));
        final bootTask = await vm.saveTask(
          title: 'QA phase4 reboot delivery',
          reminderAt: bootAt,
        );
        final bootIds = await ownerIds(bootTask);
        await stateFile.writeAsString(
          jsonEncode({
            'task': taskId,
            'child': completedChild,
            'longTask': longTask,
            'longNotification': longIds.single,
            'bootTask': bootTask,
            'bootNotification': bootIds.single,
            'bootAt': bootAt.millisecondsSinceEpoch,
            'originalTasks': originalTasks.toList(),
          }),
          flush: true,
        );
        results['T19'] = 'PASS public task persistence and editing';
      } else {
        final state =
            jsonDecode(await stateFile.readAsString()) as Map<String, dynamic>;
        final children = await tasks.subtasksFor(state['task'] as int);
        expect(children.single.id, state['child']);
        expect(children.single.isCompleted, isTrue);
        final existing = (await tasks.allTasks()).map((t) => t.id).toSet();
        expect(
          existing.containsAll((state['originalTasks'] as List).cast<int>()),
          isTrue,
        );
        if (role == 'denied') {
          expect(results['notificationPermission'], isFalse);
          await service.reconcile();
          expect(service.issue.value, contains('disabled'));
          expect(
            (await plugin.pendingNotificationRequests()).where(
              (p) => p.payload?.startsWith('v2:') ?? false,
            ),
            isEmpty,
          );
          results['T10'] = 'PASS denied graceful persisted intent';
        } else if (role == 'inexact') {
          expect(results['notificationPermission'], isTrue);
          expect(results['exactAlarmPermission'], isFalse);
          await service.reconcile();
          expect(service.issue.value, contains('delay'));
          final pending = await plugin.pendingNotificationRequests();
          expect(
            pending.any(
              (p) =>
                  p.id == state['longNotification'] &&
                  p.payload!.split(':')[5] == '0',
            ),
            isTrue,
          );
          results['T12'] = 'PASS native inexact fallback registered';
        } else {
          await service.reconcile();
          expect(
            (await plugin.pendingNotificationRequests()).any(
              (p) => p.id == state['longNotification'],
            ),
            isTrue,
          );
          results[role == 'regranted'
                  ? 'T11'
                  : role == 'rebooted'
                  ? 'T15'
                  : 'T13_T20'] =
              'PASS persisted identity and reconstructed native pending state';
        }
      }
      results['pendingCount'] =
          (await plugin.pendingNotificationRequests()).length;
      await File(
        '${root.path}/phase3-phasefour-result.json',
      ).writeAsString(jsonEncode(results), flush: true);
      binding.reportData = results;
    } finally {
      service.dispose();
      auth.dispose();
      await tester.pumpWidget(const SizedBox());
      await db.close();
    }
  });
}
