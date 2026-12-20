# Test Oracle Integrity Audit (03B-R)

## 1. `test/phase5_schedule_test.dart`
- **Previous Oracle Defect**:
  - `waitForEvents` used `onTimeout: () => <Schedule>[]` inside `tester.runAsync(...)`, silently turning a timed-out `ScheduleRepository.betweenUtc()` read into an empty successful list.
  - `tearDown` wrapped `await driftDb.close().timeout(...)` in `try { ... } catch (_) {}`, swallowing DB close timeouts/failures.
- **Restored Oracle (`phase5_schedule_test.dart:52-63, 75-108`)**:
  - `waitForEvents` removes `onTimeout: () => <Schedule>[]`, throws `TimeoutException('waitForEvents timed out after ...')` on query timeout, captures any exception inside `tester.runAsync(...)`, and rethrows it outside `tester.runAsync(...)` via `Error.throwWithStackTrace(queryError!, queryStack!)`.
  - `tearDown` awaits `driftDb.close().timeout(const Duration(seconds: 5), onTimeout: () => throw TimeoutException(...))` without swallowing close errors.
- **Negative Control (`phase5_schedule_test.dart:1037-1058, 1152-1158`)**:
  - Added `'waitForEvents fails with TimeoutException on stalled query while genuine empty returns []'` using `_StalledScheduleRepo` (`Completer<List<Schedule>>().future`): proves genuine empty `scheduleRepo` returns `[]` (`isEmpty`) while a stalled query throws `isA<TimeoutException>()`.

## 2. `test/responsive_routes_test.dart`
- **Previous Oracle Gap**:
  - `notification center` checked `System notifications are disabled.`, `Retry synchronization`, `pump(300ms)`, and `Enable notifications`, without asserting the loaded state (`CircularProgressIndicator` absent), visible `'Upcoming reminders'` / `'No scheduled reminders.'`, or accessible `>= 48dp` tap target heights.
- **Restored Oracle (`responsive_routes_test.dart:111-148`)**:
  - Polls up to 20 bounded iterations for `CircularProgressIndicator` to clear, asserts `findsNothing` on `CircularProgressIndicator`, verifies `'System notifications are disabled.'`, `'Enable notifications'`, and `'Retry synchronization'` (`>= 48dp` button height), scrolls `'No scheduled reminders.'` into view across compact/wide `1.8x` & `2.0x` viewports, and asserts `'Upcoming reminders'`, `'No scheduled reminders.'`, and `tester.takeException() == null`.
