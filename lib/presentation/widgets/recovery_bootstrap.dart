import 'dart:io';

import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app.dart';
import '../../core/services/restore_journal.dart';
import '../../core/services/workspace_access.dart';
import '../../data/local/databases/app_database.dart';
import '../../data/repositories/note_repository.dart' as data;
import '../view_models/app_settings_vm.dart';
import '../view_models/di.dart';
import '../view_models/tasks_vm.dart';

/// No normal data provider is constructed until interrupted imports recover.
class RecoveryBootstrap extends StatefulWidget {
  const RecoveryBootstrap({super.key, required this.preferences});
  final SharedPreferences preferences;
  @override
  State<RecoveryBootstrap> createState() => _RecoveryBootstrapState();
}

class _RecoveryBootstrapState extends State<RecoveryBootstrap> {
  bool _ready = false, _busy = true;
  Directory? _root;
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() => _busy = true);
    try {
      final root = await AppDatabase.instance.directory;
      await root.create(recursive: true);
      await RestoreRecovery.recover(root, widget.preferences);
      try {
        await RestoreRecovery.cleanupAbandonedStaging(root);
      } catch (_) {
        debugPrint('Abandoned recovery staging cleanup deferred.');
      }
      try {
        await data.NoteRepository(AppDatabase.instance).recoverUnusedMedia();
      } catch (_) {
        debugPrint('Unused media cleanup deferred; existing data retained.');
      }
      if (mounted) {
        setState(() {
          _root = root;
          _ready = true;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => !_ready
      ? MaterialApp(
          home: RecoveryPanel(busy: _busy, onRetry: _initialize),
        )
      : ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(widget.preferences),
          ],
          child: RecoveryGuard(
            root: _root!,
            preferences: widget.preferences,
            child: const SecondBrainApp(),
          ),
        );
}

class RecoveryGuard extends ConsumerStatefulWidget {
  const RecoveryGuard({
    super.key,
    required this.root,
    required this.preferences,
    required this.child,
  });
  final Directory root;
  final SharedPreferences preferences;
  final Widget child;
  @override
  ConsumerState<RecoveryGuard> createState() => _RecoveryGuardState();
}

class _RecoveryGuardState extends ConsumerState<RecoveryGuard> {
  bool _busy = false;
  Future<void> _retry() async {
    if (_busy) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    try {
      await RestoreRecovery.recover(widget.root, widget.preferences);
      ref.read(noteRepoProvider).notifyWorkspaceChanged();
      final db = ref.read(driftDbProvider);
      db.notifyUpdates({
        for (final table in db.allTables) TableUpdate.onTable(table),
      });
      ref.invalidate(appSettingsProvider);
      await ref.read(tasksVmProvider).load();
    } catch (_) {
      /* Recovery remains blocked; artifacts are retained. */
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: WorkspaceAccess.recoveryRequired,
    builder: (_, blocked, child) => Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: blocked,
          child: ExcludeFocus(
            excluding: blocked,
            child: IgnorePointer(
              ignoring: blocked,
              child: ExcludeSemantics(excluding: blocked, child: child!),
            ),
          ),
        ),
        if (blocked)
          MaterialApp(
            home: RecoveryPanel(busy: _busy, onRetry: _retry),
          ),
      ],
    ),
    child: widget.child,
  );
}

class RecoveryPanel extends StatelessWidget {
  const RecoveryPanel({super.key, required this.busy, required this.onRetry});
  final bool busy;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy) const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  busy
                      ? 'Checking workspace recovery'
                      : 'Workspace recovery needs attention',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  busy
                      ? 'Please wait before opening your workspace.'
                      : 'Existing data and recovery copies have been retained. Free storage if needed, then retry. Do not reset or uninstall the app.',
                  textAlign: TextAlign.center,
                ),
                if (!busy)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FilledButton(
                      onPressed: onRetry,
                      child: const Text('Retry recovery'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
