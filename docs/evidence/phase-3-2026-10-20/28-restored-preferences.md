# Restored preference refresh regression

20 October 2026. `flutter test --no-pub test/restored_preferences_refresh_test.dart`.

Before the fix, all three newly added cases failed. After the targeted view-model changes, **3/3 PASS**.

- Home refresh rereads restored sort and view preferences and applies a missing sort key's default.
- File Manager refresh resets omitted portable filter and sort preferences.
- Tasks refresh resets an omitted portable focus-sort preference.

These tests use the existing privacy fixture with real SQLite and Drift repositories and the host SharedPreferences test boundary. Home reads portable preferences inside the workspace gate. Native secure-storage and Android document-provider claims come from separate integration evidence.

Actual command logs are local temporary records `noteable-phase3-preferences-red.txt` and `noteable-phase3-preferences-green.txt`; neither contains a release approval.
