import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

class WorkspaceRecoveryRequired extends StateError {
  WorkspaceRecoveryRequired() : super('Workspace recovery is required.');
}

/// Serializes workspace commands. Nested calls share an active lease only.
class WorkspaceAccess {
  static final _zoneKey = Object();
  static final _waiting = Queue<void Function()>();
  static bool _busy = false;
  static final recoveryRequired = ValueNotifier<bool>(false);

  @visibleForTesting
  static void resetForTest() {
    _waiting.clear();
    _busy = false;
    recoveryRequired.value = false;
  }

  static Future<T> recover<T>(Future<T> Function() command) =>
      _run(command, recovery: true);

  /// Observers must not inherit permission to issue nested workspace writes.
  static T withoutLease<T>(T Function() callback) =>
      runZoned(callback, zoneValues: {_zoneKey: null});

  static Future<T> run<T>(Future<T> Function() command) => _run(command);

  static Future<T> _run<T>(
    Future<T> Function() command, {
    bool recovery = false,
  }) {
    if (recoveryRequired.value && !recovery) {
      return Future.error(WorkspaceRecoveryRequired());
    }
    final inherited = Zone.current[_zoneKey] as _WorkspaceLease?;
    if (inherited?.active ?? false) return command();
    final result = Completer<T>();
    final caller = Zone.current;
    void start() {
      if (recoveryRequired.value && !recovery) {
        result.completeError(WorkspaceRecoveryRequired());
        if (_waiting.isNotEmpty) _waiting.removeFirst()();
        return;
      }
      _busy = true;
      final lease = _WorkspaceLease();
      caller.run(
        () => runZoned(() async {
          try {
            result.complete(await command());
          } catch (error, stack) {
            result.completeError(error, stack);
          } finally {
            lease.active = false;
            _busy = false;
            if (_waiting.isNotEmpty) _waiting.removeFirst()();
          }
        }, zoneValues: {_zoneKey: lease}),
      );
    }

    if (_busy) {
      _waiting.add(start);
    } else {
      start();
    }
    return result.future;
  }
}

class _WorkspaceLease {
  bool active = true;
}
