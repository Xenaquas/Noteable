# Phase 4 task, subtask, reminder and database reliability

**Status: IN PROGRESS.** Starting commit `6dc2d92`, verified Phase 3 checkpoint on branch `phase-4/task-reminder-reliability`. Phase 3: 155 host tests, eight current native privacy scenarios, source-to-independent-target recovery and fresh process-death compensation passed on API 35. Physical/OEM release remains unverified. No schema changes, reset or remote publication authorized by this execution.

## 4.0 baseline and root causes

| Finding | Observed implementation | Minimal repair |
| --- | --- | --- |
| F06 | Editor discards subtask IDs; title-only replacement deletes/reinserts, completion resets; empty skips replacement; separate transactions and unguarded Save | Typed identity-preserving edits, explicit empty vs unchanged, one transaction, hydration/save guards |
| F07 | Completion never cancels; bulk completion same; task save cancels/deletes reminders after parent commit; stale owner data can alert | Persist task/reminder intent together, retain cancellation ledger, reconcile outside SQL transaction |
| F08 | initialized flag set before awaits; startup requests privileged permissions; foreground removes native future registrations; background only seven days | Shared retryable init, serialized idempotent reconciliation, native all-future registrations, contextual notification permission, explicit denied/error status |
| F10 | Schema 3 already present at first source commit; no authentic v1/v2 snapshots; declared ordinary index getters not generated; FK enforcement absent | Provenance-qualified contract fixtures, no speculative destructive migration or silent resets; explicit child/reference policies |

```mermaid
flowchart LR
  Editor[Task editor: hydrated identities] --> VM[Tasks view model]
  VM --> Repo[Task repository: atomic task/subtasks/reminder intent]
  Repo --> Drift[(Authoritative Drift database)]
  VM --> Reconcile[Serialized notification reconciliation]
  Drift --> Reconcile
  Reconcile --> Android[Android plugin: pending requests and alarms]
  Android --> Tap[Tap routes: existing privacy authorization]
```

The two SQLite files remain separate. Notes are soft-deleted for Undo; cross-database references remain stable and summaries stay redacted. Existing plugin IDs equal reminder IDs without 32-bit bounds checks. Foreground uses a 20-second Dart timer and cancels all native reminders; startup permissions can overlay the app. Manifest already declares boot/package-replace receivers. No implementation or Android Phase 4 PASS is claimed by this baseline.

## Execution plan

4.1 typed subtask identity and transactional save; 4.2 durable cancellation/reopen/delete transitions; 4.3 initialization, serialized reconciliation and native scheduling; 4.4 populated migration contracts and provenance gaps; 4.5 native T01–T20, regression suite, debug/optimized universal preview and evidence. Each completed checkpoint receives a local commit. Stop after Phase 4; no Phase 5.
