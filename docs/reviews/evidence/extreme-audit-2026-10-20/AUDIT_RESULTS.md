# Extreme audit evidence summary

Time: 2026-10-20 20:14 IST. Reviewed commit: f03a4e9 (Phase 4 corrective). Phase 5 was uncommitted WIP, snapshotted at 20:00 IST into A:\dm-audit-wip via A:\phase5-dirty.patch.

## Commands and results

| Layer | Command / scope | Result |
|---|---|---|
| Static | `flutter analyze --no-pub` on clean worktree at f03a4e9 | PASS: No issues found |
| Host suite | `flutter test --concurrency=1` on clean worktree at f03a4e9 | PASS: 200/200, 4m23s under concurrent implementer test load |
| Host suite (contended) | Same in A:\dm-audit-head while implementer ran tests | 199 passed, 1 failed (failure not reproduced in clean run; contention suspected) |
| Independent verification | `test/review_extreme_verify_test.dart` | 5/5 PASS: P4-01 completion, P4-02 lease, P4-08 fired history, P4-09 horizon, DB facts |
| Independent residual defects | `test/review_extreme_red_test.dart` | 0/3 PASS as designed: stale subtask completion reverted; stale title overwritten; stale due date overwritten |
| Phase 3 spot check | `test/review_extreme_phase3_test.dart` | PASS: encrypted archive has no plaintext, wrong passphrase rejected, tamper rejected, counts/media/locked IDs preserved, inspection requires protection |
| Host workload | `test/review_extreme_perf_test.dart` | PASS: PERF tasks=500 reminders=200 insert=168ms list=40ms subtaskHydration100=86ms reminderInsert=14ms firstReconcile=1669ms secondReconcile=345ms |
| Phase 5 WIP schedule | `flutter test test/phase5_schedule_test.dart` in A:\dm-audit-wip | S01 FAIL: pumpAndSettle timed out; S02 HUNG more than 5 minutes; run killed. Suite never completed |
| Native Android | Not executed independently | Blocked: implementer held emulator-5562 and was running concurrent test processes; audit rule forbids concurrent device use |

## APK identity (verified with aapt2 / apksigner)

`build/phase4-apks/normal-debug.apk`: 222,059,823 bytes, SHA-256 F424E92DE8340F591147F379F291C7A2B0A8F8B97DC66489811F3A147A33D5BE.
`build/phase4-apks/reliability-integration.apk`: 218,896,010 bytes, SHA-256 EF396799E025346456DD7C8AED37FA2B6F2782393FD8C03A24F027B9ED24912D.
Package com.example.digital_memory; versionName 1.0.0, versionCode 1; minSdk 24; targetSdk 36; compileSdk 36; label digital_memory; debug certificate SHA-256 797936B252ECF6FEAA2E44BB2D5398628A881A7364EB0F63AD859B5A751EE7D6; debug INTERNET permission present.
Phase 4 report and evidence 07 swap these two hashes: they attribute F424 to the integration APK and EF3967 to the normal build; the actual files are the reverse.

## Git state at review

HEAD f03a4e9 on phase-4/task-reminder-reliability and phase-5/functional-completeness-and-qa.
Working tree: modified lib/presentation/views/home/home_screen.dart and lib/presentation/views/schedule/schedule_tab.dart; untracked docs/evidence/phase-5-2026-10-20/ and test/phase5_schedule_test.dart.
Phase 4 corrective commit: 18 files, +2636/-542. No schema, dependency or manifest change.
Phase 5 work is not committed and not part of HEAD.

## Evidence integrity

The three independent review test files under docs/reviews/evidence/phase4/ were modified after review: original vs committed SHA-256 differ for all three (findings 0F4C8B57 vs EFE91A30, f07 AC9F508E vs 317ED33B, lease 2A05C1BB vs CD0F6421).
