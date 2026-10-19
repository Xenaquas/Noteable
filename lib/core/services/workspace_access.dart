import 'dart:async';
import 'dart:collection';

/// Serializes workspace commands. Nested calls share an active lease only.
class WorkspaceAccess {
  static final _zoneKey = Object();
  static final _waiting = Queue<void Function()>();
  static bool _busy = false;

  /// Observers must not inherit permission to issue nested workspace writes.
  static T withoutLease<T>(T Function() callback) =>
      runZoned(callback, zoneValues: {_zoneKey: null});

  static Future<T> run<T>(Future<T> Function() command) {
    final inherited = Zone.current[_zoneKey] as _WorkspaceLease?;
    if (inherited?.active ?? false) return command();
    final result = Completer<T>();
    final caller = Zone.current;
    void start() {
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
