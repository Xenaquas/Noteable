# Snapshot writer exclusion regression — red

Executed before `WorkspaceAccess.withoutLease` was added. Excerpt captured from the actual failing test output; the test uses real Sqflite/Drift writers started by the progress observer.

```text
00:02 +7: workspace writers wait for the snapshot boundary across both databases
00:03 +7 -1: workspace writers wait for the snapshot boundary across both databases [E]
  Expected: <0>
    Actual: <1>
  test/workspace_backup_test.dart 191:9
```

The task completed during the snapshot instead of waiting. The corrected callback boundary is covered by the complete 66-test green run in `15-checkpoint33-host.md`.
