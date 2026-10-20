# Checkpoint 5.2 — Search State, Controller Lifecycle & Races (F14) Evidence

Date: 2026-10-20
Branch: phase-5/functional-completeness-and-qa

## Summary of Changes
1. **Request Generation Token in `SearchViewModel` (`lib/presentation/view_models/search_vm.dart`)**:
   - Added `int _generation = 0` incremented on every `searchNow()` invocation and `clear()`.
   - Out-of-order responses from earlier queries are discarded if `currentGen != _generation`.
   - Calling `clear()` cancels in-flight debounce timers, resets query/results/loading, and invalidates in-flight requests.
   - `onQueryChanged` emits immediate notification so UI components react instantly (e.g. suffix clear button).
2. **TextEditingController and Focus Lifecycle (`lib/presentation/views/search/search_screen.dart`)**:
   - Converted `SearchScreen` from `ConsumerWidget` to `ConsumerStatefulWidget`.
   - Managed `TextEditingController` and `FocusNode` with proper disposal.
   - Wired suffix clear icon button to `_controller.clear()` and `vm.clear()`, with tooltip `'Clear search'` (accessible >= 48dp target).
   - Added `PopScope` to reset `SearchViewModel` on system back navigation or pop.
   - Synchronized external query resets to `_controller.clear()`.
3. **Tests (`test/phase5_search_test.dart`)**:
   - Debounced search verification (320ms debounce timing).
   - Out-of-order race discard verification (slow query completed after fast query).
   - Privacy redaction verification (locked notes excluded from search results).
   - Filter state switching (All, Notes, Tasks).
   - Clear method verification.
   - Widget test for TextField controller sync and clear button action.
   - Widget test for ChoiceChip filter toggling.

## Test Results
Command: `flutter test test/phase5_search_test.dart`
Output: 7/7 tests passed (100% green).
