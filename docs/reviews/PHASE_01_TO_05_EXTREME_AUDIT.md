# Noteable / Digital Memory - Independent Extreme QA and Edge-Case Audit

**Reviewer:** DeepSeek Harness independent review (not the implementation agent)
**Date:** 2026-10-20, Asia/Kolkata
**Scope:** Phases 1-5, Flutter / Android / SQLite / privacy / recovery / concurrency
**Mode:** Read-only against production source; isolated worktrees and disposable synthetic fixtures

---

## A. Executive summary

The Phase 4 corrective commit (`f03a4e9`) is a substantial improvement over the previously reviewed `ca52883`. Independent execution confirms: the clean committed suite passes **200/200**, `flutter analyze` reports **0 issues**, the completion-preservation fix for P4-01 works for the parent task, the P4-02 lease-starvation fix works, P4-08 fired-history preservation and P4-09 horizon handling work, and the encrypted backup format resists wrong passphrases and tampering.

Acceptance is nevertheless **not possible**:

1. The P4-01 correction is incomplete. `expectedUpdatedAt` is accepted but never consulted, so a stale editor save still silently overwrites a newer task title and due date, and still reverts a subtask completion made elsewhere. This is reproducible with three independent red tests and matches the audit definition of silent newer-change loss.
2. Phase 5 is **not implemented in the reviewed commit**. HEAD contains only Phase 4; Phase 5 exists as uncommitted working-tree edits (schedule FAB/edit/delete plus a large reformat) and one untracked test file. Search, settings honesty, navigation and responsive remediation are absent. The Phase 5 WIP test suite fails at S01 (`pumpAndSettle` timeout) and hangs at S02; it was killed after more than five minutes without completing.
3. Native Phase 4 acceptance evidence cannot be attributed to a verified artifact. The report and evidence swap the two APK hashes: the normal debug APK is `F424E92D...`, the integration APK is `EF3967...`, while the report claims the reverse. The matrix was run with an integration-test entrypoint, not the normal application, and T15 (reboot), physical devices and API levels other than 35 remain NOT VERIFIED.
4. Previously reported F10 gaps (P4-03 historical migrations, P4-04 missing indexes, P4-05 FK enforcement) remain open and are now documented as tracked limitations, despite the report statement that all confirmed findings were corrected.

**Verdict: CHANGES REQUIRED.** Not ready for Phase 6, beta, physical-device acceptance or production release.

---

## B. Repository state

| Item | Value |
|---|---|
| HEAD | `f03a4e9` - Phase 4 corrective remediation and acceptance (P4-01 through P4-13) |
| Branches at HEAD | `phase-4/task-reminder-reliability`, `phase-5/functional-completeness-and-qa` |
| Baseline sequence | Phase A `6063142` -> Phase 1 `cbaad25` -> Phase 2 `4b806e1` -> Phase 3 `6dc2d92` -> Phase 4 review `ca52883` -> corrective `f03a4e9` |
| Working tree | Modified `lib/presentation/views/home/home_screen.dart`, `lib/presentation/views/schedule/schedule_tab.dart`; untracked `test/phase5_schedule_test.dart`, `docs/evidence/phase-5-2026-10-20/` |
| Phase 4 corrective diff | 18 files, +2636 / -542; no schema, dependency or manifest change |
| Phase 5 | **Uncommitted WIP snapshot**, taken 20:00 IST into `A:\dm-audit-wip`; HEAD remains Phase 4 |
| Normal APK | `build/phase4-apks/normal-debug.apk`, 222,059,823 B, SHA-256 `F424E92DE8340F591147F379F291C7A2B0A8F8B97DC66489811F3A147A33D5BE` |
| Integration APK | `build/phase4-apks/reliability-integration.apk`, 218,896,010 B, SHA-256 `EF396799E025346456DD7C8AED37FA2B6F2782393FD8C03A24F027B9ED24912D` |
| APK identity | `com.example.digital_memory`, versionName `1.0.0`, versionCode `1`, minSdk 24, targetSdk 36, compileSdk 36, label `digital_memory`, Android debug certificate, debug INTERNET permission |
| Native device present | `emulator-5562`, API 35, x86_64 (implementer AVD; excluded from independent testing for concurrency) |

---

## C. Skills and plugins used

| Capability | Installed | Loaded | Used | Notes |
|---|---|---|---|---|
| DeepSeek skill catalog (Flutter/Dart/testing) | Yes | No | No | Catalog scanned; no skill covers this cross-phase audit; direct SDK and source tooling used instead |
| Context7 MCP | **No** | - | - | Not configured. Version checks used installed package sources and Flutter SDK source |
| Git / worktrees | Yes | - | Yes | Isolated worktrees `dm-audit-head`, `dm-audit-clean`, `dm-audit-wip` created from `f03a4e9` |
| Flutter/Dart toolchain | Yes | - | Yes | 3.47.5 / Dart 3.13.4; analyze, test, APK inspection |
| Android SDK tools | Yes | - | Yes | `adb devices`, `aapt2 dump badging`, `apksigner verify` |
| Android emulator execution | Present | - | **No** | Blocked by concurrent implementer use; no independent native result |
| Browser/research | Available | - | No | No external documentation needed for the findings reached |

No MCP server or untrusted plugin was installed. No fabricated tool usage is claimed.

---

## D. Coverage summary

| Layer | Executed | Result |
|---|---|---|
| L1 static review | Phase 4 corrective diff, Phase 5 WIP diff, reports, manifests, evidence | Complete for changed areas |
| L2 unit/repository | 200-test committed suite plus 10 independent tests | 200/200 committed pass; 7/10 independent pass; 3/3 red defect reproductions fail as expected |
| L3 widget/integration | Committed responsive/editor/schedule privacy suites in the 200; Phase 5 WIP widget suite | Committed pass; Phase 5 WIP S01 fail, S02 hang |
| L4 native APK | Independent run | **NOT VERIFIED** due to concurrent implementer device use |
| L5 stress/perf | Bounded host workload 500 tasks / 200 reminders | Measured; not profile mode, not native |

Independent test counts: verification 5/5 PASS; red evidence 0/3 PASS (intentional failures); Phase 3 spot check 1/1 PASS; workload 1/1 PASS.

---

## E. Confirmed defects

| ID | Severity | Area | Summary |
|---|---|---|---|
| X-01 | **P0** | Phase 4 concurrency | Stale editor save silently overwrites newer title and due date and reverts a subtask completion; `expectedUpdatedAt` is accepted but unused |
| X-02 | **P1** | Phase 5 | Phase 5 is uncommitted and only schedule work exists; search, settings honesty, navigation and responsive fixes are absent; no Phase 5 report |
| X-03 | **P1** | Native evidence | Phase 4 report and evidence swap normal and integration APK hashes; normal APK never used for native matrix; T15 and physical devices NOT VERIFIED |
| X-04 | **P2** | Phase 5 tests | WIP schedule suite fails at S01 (`pumpAndSettle` timeout) and hangs at S02; missing S06-S08; S10 is a stub that only asserts a TextField exists |
| X-05 | **P2** | F10 | P4-03/04/05 remain open: no authentic v1/v2 migration proof, zero generated `idx_` indexes, `PRAGMA foreign_keys` = 0; report states all findings corrected |
| X-06 | **P2** | Performance | Reconcile cost measured at 1.67 s first pass for 133 reminders (host, fake plugin); O(n^2) pending comparisons plus per-row queries; reconcile runs after every save and lifecycle event |
| X-07 | **P2** | Release identity | `com.example.*` id, debug signing, label `digital_memory`, version `1.0.0`; no release build; settings still says `1.0.0 (1) - Phase 3 preview` |
| X-08 | **P2** | Review integrity | The implementer modified all three committed independent review test files after review (SHA-256 differs from originals) |
| X-09 | **P3** | Documentation | Finding IDs P4-10..P4-13 remapped; "all confirmed findings corrected" contradicts tracked limitations; Phase 3 native status conflicts between reports |
| X-10 | **P3** | Test stability | One independent suite run produced 199/1 under implementer parallel load; clean re-run 200/200 in 4m23s; not reproduced |
| X-11 | **P3** | Reviewability | Phase 5 WIP diff is 3,035 insertions / 2,776 deletions for schedule and home, mostly reformat; functional change is small |
| X-12 | **P3** | Settings honesty | Voice, Auto Backup, Check for Updates, Rate, Log Out and `Made with ??` placeholders remain (Phase 5 F13 not started) |
| X-13 | **P3** | Native coverage | API 33/34/36, physical device, TalkBack, reduced motion, split-screen and OS reboot unverified |

### X-01 details

* **Impact:** a user with two editor states (second editor route, banner action, multi-window, or backup/restore in flight) loses a newer title, due date or subtask completion without warning. This is silent newer-change loss.
* **Preconditions:** task opened in editor A; task or subtask changed through editor B or another surface; stale A saves.
* **Reproduction:** `docs/reviews/evidence/extreme-audit-2026-10-20/review_extreme_red_test.dart`; all three tests fail on `f03a4e9`.
  * Subtask: external `toggleSubtask(true)`, stale save with `completed: false` -> persisted `false`.
  * Title: external title `newer title`, stale save `stale title`, caller passes old `expectedUpdatedAt` -> persisted `stale title`.
  * Due date: external due `2031-06-01`, stale save old due `2030-01-01` -> persisted old due.
* **Affected:** `lib/data/repositories/task_repository.dart` (`saveTask`, `_saveSubtasks`), `lib/presentation/view_models/tasks_vm.dart` (`saveTask`), `lib/presentation/views/tasks/task_editor_screen.dart` (`_save`).
* **Root cause:** only task completion is monotonic. `expectedUpdatedAt` is passed from the editor but never compared; child completion and scalar fields are written unconditionally.
* **Existing coverage:** `test/phase4_remediation_test.dart` covers the parent completion case only; no test covers stale title, due date or child completion.
* **Minimal fix:** inside the transaction, compare `expectedUpdatedAt` with the persisted `updatedAt`; on mismatch either reject with a conflict result or merge per-field (do not write completion/fields the editor did not change). Return a structured conflict so the editor can reload. Add the three red cases to the ordinary suite.
* **Release-blocking:** yes, by the audit P0 definition.

### X-02 details

* HEAD `f03a4e9` contains no Phase 5 commit. The branch name `phase-5/functional-completeness-and-qa` points at the Phase 4 corrective commit.
* WIP implements schedule primary creation (home FAB), empty-state Create Event, edit and delete, description field, validation state and a guard inside the quick-add sheet.
* Search controller/generation fix (F14), settings honesty (F13), responsive/accessibility (F18) and navigation consolidation are untouched.
* No Phase 5 report or evidence beyond a 5.0 inventory exists. `test/phase5_schedule_test.dart` is untracked and cannot run in CI.
* Gate state: **NOT VERIFIED / INCOMPLETE**.

### X-03 details

* Actual hashes (aapt2/apksigner inspected): normal `F424E92D...`, integration `EF3967...`.
* Report and evidence `07-native-acceptance.md` claim normal `EF3967...` and integration `F424...` - reversed.
* The matrix target is `integration_test/phase4_reliability_test.dart`, so the normal application entrypoint (`lib/main.dart`) was not the app under native test for T01-T20.
* T15 reboot is explicitly NOT VERIFIED; only API 35 emulator was used; no physical device.
* Result: native claims cannot be accepted as verified for the shipped application. Host tests must not be presented as native acceptance.

---

## F. Phase 3 recovery audit

| Check | Result |
|---|---|
| Committed recovery suite | PASS within the 200-test suite (backup archive, workspace restore, validation, journal, media, settings) |
| Independent encrypted-snapshot spot check | PASS: no plaintext of bodies or media in the envelope; wrong passphrase rejected; flipped byte rejected; counts notes=2/tasks=1/schedules=1; 2 media entries with bytes; locked ID present; inspection requires protection |
| Source-to-independent-target media recovery | Implementer evidence only; **not independently reproduced** |
| Interrupted restore / startup compensation | Implementer tests pass in suite; native compensation **NOT VERIFIED** |
| Autosave and Undo identity | Phase 3 tests pass in suite; not re-executed in a native flow |
| Media ownership after cache cleanup | Host tests pass; native not verified |

No Phase 3 regression attributable to Phase 4 or Phase 5 was found. Local SQLite and media remain plaintext at rest; portable backups are authenticated and encrypted. `android:allowBackup="false"` is present.

---

## G. Phase 4 reliability audit

| Finding | Independent result |
|---|---|
| P4-01 parent completion preservation | **PASS** (5th test: completion stays true, no reminder resurrected, title edit applied) |
| P4-02 lease across platform I/O | **PASS** (gated pending query; `getTask` completes in under 500 ms) |
| P4-08 fired history | **PASS** (fired row remains fired after later save) |
| P4-09 horizon | **PASS** (bounded reconcile schedules 1 of 2; unbounded reconcile schedules both) |
| F06 identity/transaction/rollback | **PASS** (committed tests; prior independent scenario) |
| F07 cancel/delete/bulk/reopen | **PASS at host fake-boundary level**; native not verified |
| F08 shared init/retry/permission/long horizon | **PASS at host level**; OS delivery/reboot not verified |
| F10 migrations | Synthetic contracts PASS; authentic history **NOT VERIFIED**; indexes/FK open |
| Residual concurrency | **FAIL** (X-01) |

---

## H. Phase 5 functionality audit

| Area | Result |
|---|---|
| Schedule - primary create (home FAB) | WIP code present; not committed; not tested green |
| Schedule - empty-state create | WIP code present |
| Schedule - edit/delete | WIP code present; widget test S03/S04 not reached (suite hangs) |
| Schedule - validation | Error state present; S10 test is a stub, validation unverified |
| Search - controller/clear/generation | **NOT IMPLEMENTED** (F14 open) |
| Settings - placeholders/version | **NOT IMPLEMENTED** (F13 open; placeholders remain) |
| Responsive/accessibility | F18 open; only committed Phase 4 responsive tests pass |
| Navigation consolidation | Not started |

Phase 5 gate: **NOT VERIFIED / INCOMPLETE**.

---

## I. Security audit

| Check | Result |
|---|---|
| Locked-note authorization matrix | PASS via committed privacy suite (preview, editor, File Manager, search, reminders, share/export) |
| Notification payload content | Generic title/body; no private text or paths; payload carries IDs/instant/mode/tone only |
| Locked-note reminder in Schedule | No crash; redacted summary path retained |
| Backup authorization | Full export requires export grant; locked notes excluded without grant; independent spot check confirms encryption |
| PIN verifier / throttling / migration | PASS via committed lock-service tests |
| `FLAG_SECURE` | Present and unchanged |
| Android OS backup | `allowBackup=false`; credential prefs excluded |
| Encryption claims | Portable backup encrypted; local DB/media plaintext; no false at-rest encryption claim found |

No security regression attributable to Phase 4 or Phase 5 was found. Locked-item existence disclosure remains intentional and documented.

---

## J. Android native QA

| Test | Independent result |
|---|---|
| Cold launch, navigation, notes, privacy | **NOT VERIFIED** independently |
| Task/subtask/reminder native behavior | **NOT VERIFIED** independently; implementer claims 19 PASS |
| Notification delivery/lock screen | **NOT VERIFIED** independently; implementer evidence only |
| Permission denied/regranted | **NOT VERIFIED** independently |
| Reboot | **NOT VERIFIED** (T15) |
| API 33 / 34 / 36 / physical | **NOT VERIFIED** |
| APK identity | Verified by aapt2/apksigner; hashes in report are swapped |

Reason: `emulator-5562` was running the implementer application and concurrent Dart/Flutter test processes were observed throughout the audit; the review rules forbid using the same active emulator. A separate disposable AVD was not provisioned within this review because this would require a full build/install matrix and the phase was still being modified. This limitation is explicit, not an approval.

---

## K. Performance and stability

Host workload (debug/JIT, fake notification plugin, not profile mode):

```text
PERF tasks=500 reminders=200
insert=168ms list=40ms subtaskHydration100=86ms reminderInsert=14ms
firstReconcile=1669ms secondReconcile=345ms
```

* 133 of 200 reminders were eligible because one third of seeded tasks were completed.
* Reconciliation performs an O(n^2) `pending.any` scan plus per-row eligibility queries and one platform schedule per reminder; it runs after every task save, completion, deletion and lifecycle transition. At higher reminder counts this is a jank risk.
* The committed suite took 2m56s (182 tests at Phase 3), 3m43s to 4m23s (200 tests) depending on concurrent implementer load; total run time is dominated by PBKDF2 and backup/restore tests.
* No profile-mode or physical-device measurements were taken; no ANR inference is made.

---

## L. Regression test artifacts

All tests below are in `docs/reviews/evidence/extreme-audit-2026-10-20/` and were executed only in isolated worktrees:

| File | Purpose | Result |
|---|---|---|
| `review_extreme_verify_test.dart` | P4-01 parent completion, P4-02 lease, P4-08 fired history, P4-09 horizon, DB facts | 5/5 PASS |
| `review_extreme_red_test.dart` | Residual stale-write defects (subtask completion, title, due date) | 3/3 FAIL as designed (defect reproduced) |
| `review_extreme_phase3_test.dart` | Encrypted backup, tamper, wrong passphrase, counts/media, inspection | 1/1 PASS |
| `review_extreme_perf_test.dart` | Bounded workload timing | 1/1 PASS |
| `wip-phase5-test.log` | Phase 5 WIP scheduler suite | S01 FAIL, S02 HANG |
| `clean-test.log` | Committed suite at f03a4e9 | 200/200 PASS |

---

## M. Open limitations

* No authentic Drift v1/v2 database or schema exists; historical upgrade remains NOT VERIFIED.
* No independent native run; API 35 emulator only in implementer evidence; physical device and reboot unverified.
* No profile-mode performance or memory measurements.
* No TalkBack, large-font, reduced-motion or split-screen hand testing.
* Phase 5 is a moving working-tree snapshot, not a commit; results may not reflect later edits.
* Context7 and MCP tooling unavailable; API checks relied on installed sources and local SDK.
* Do not treat the implementer native matrix as acceptance until artifact attribution is fixed.

---

## N. Recommended fixes (priority order)

1. **X-01 (P0):** implement a real optimistic-concurrency check using `expectedUpdatedAt`; merge or reject stale edits; add the three red tests to the normal suite. Files: `task_repository.dart`, `tasks_vm.dart`, `task_editor_screen.dart`. Risk: medium; needs editor conflict UI (reload or warning).
2. **X-02 (P1):** commit or discard Phase 5 WIP; produce a Phase 5 commit and report before claiming Phase 5. Keep search/settings/responsive in scope or explicitly descope.
3. **X-04 (P2):** fix the WIP schedule test hang/fail (`pumpAndSettle` and real-async pumping); replace S10 stub with a real invalid-time test; add S06-S08; keep the suite in CI.
4. **X-03 (P1):** correct APK hash attribution; run the normal `lib/main.dart` APK on a disposable device; record T01-T20 against a named artifact; keep T15/physical as NOT VERIFIED.
5. **X-05 (P2):** keep historical migrations and indexes/FK as tracked limitations, or implement an index/FK migration with populated-data tests; correct the "all findings corrected" statement.
6. **X-06 (P2):** reduce reconcile cost (indexed pending map, batch eligibility, skip when intent is unchanged) and avoid synchronous-looking reconciles on every save.
7. **X-07 (P2):** release identity: final applicationId, release signing, label, version source, release build and INTERNET policy.
8. **X-08 (P2):** restore the original independent review evidence; never modify reviewer artifacts; keep reviewer findings in a separate file.
9. **X-09/X-12 (P3):** reconcile documentation and finish/remove settings placeholders.

---

## O. Final release and readiness verdict

| Decision | Verdict |
|---|---|
| Ready for next development phase (Phase 6) | **NO** - P0 X-01 and incomplete Phase 5 |
| Ready for broader Android beta | **NO** - Phase 5 incomplete, native artifact attribution broken |
| Ready for physical-device acceptance | **NO** - fix X-01 and commit Phase 5 first; then run the normal APK |
| Ready for production release | **NO** - release identity, signing, migration provenance and physical acceptance outstanding |

**Overall independent verdict: CHANGES REQUIRED.**

---

### Evidence index

* `docs/reviews/evidence/extreme-audit-2026-10-20/AUDIT_RESULTS.md`
* Independent tests and logs listed in section L.
* Worktrees: `A:\dm-audit-head`, `A:\dm-audit-clean`, `A:\dm-audit-wip` (all detached at `f03a4e9`; WIP patched from `A:\phase5-dirty.patch`).
