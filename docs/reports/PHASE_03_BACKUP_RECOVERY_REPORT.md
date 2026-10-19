# Phase 3 backup recovery and data integrity

**Execution date:** 20 October 2026. **Status:** IN PROGRESS; no release approval.

## Baseline and scope

Verified clean checkout at `4b806e1`, branch `phase-2/privacy-hardening`, descended from `cbaad25` and `6063142`. Work continues on the single local branch `phase-3/recovery`. No remote changes, cloud document updates or diagram-tool updates are authorized for this execution. Documentation outputs are Markdown under `docs/` and the root README; earlier Word/cloud artifacts remain historical snapshots.

This is the canonical execution report and checkpoint ledger. The supplied Phase 3 specification governs scope: autosave, durable attachments, Undo, complete encrypted snapshots, validated collision-safe restore, interrupted-import recovery and real Android A-to-B verification. Phase 4 is excluded.

## Implementation plan and checkpoints

Implementation is performed inline, following the supplied sequential checkpoints. Each checkpoint requires a reproducing test where applicable, focused changes, green regression results and a local commit before advancing.

- [x] **3.0 Editor autosave.** `note_editor_screen.dart` and `test/note_editor_autosave_test.dart`: prove loaded-body/new-body persistence, listener replacement, debounce, overlapping saves, failure feedback, navigation and authorization. Saved must describe a committed revision, not a pending edit. Run focused tests and the host suite, then commit.
- [x] **3.1 Recovery regressions.** Preserve the original F02/F04 reproduction record. Add executable F03 completeness and F05 temporary-source durability failures using real SQLite/Drift/files. Cover missing IDs, collision, corrupt input and failed authorization. Keep red baseline cases separate until implementation fixes them; commit the accurate test baseline.
- [ ] **3.2 Media and Undo.** Add owned-media copying with generated filenames, bounded streams, size/SHA-256 verification and incomplete-copy cleanup. Add explicit insertion/update/deleted-record restoration APIs, retaining note identity and relationships for Undo. Extend repository and actual Home/attachment flows without replacing Riverpod or navigation. Verify all affected regressions, then commit.
- [ ] **3.3 Snapshot format.** Implement a bounded versioned snapshot with actual persisted entities, attachment bytes, portable preference allowlist, counts, SHA-256 and authenticated passphrase encryption using established libraries. Require operation-scoped authorization at the service boundary. Document the exact format in `docs/architecture/BACKUP_FORMAT_SPEC.md`; retain protected-export restrictions until replacement tests pass. Audit Android automatic backup/transfer and commit.
- [ ] **3.4 Validated recovery.** Validate the entire archive before live mutation, stage files, map every ID/reference, append without overwriting existing rows, journal intent durably, preserve verified pre-import recovery copies, and roll back interrupted multi-resource imports before normal database use. Add structured results/cancellation and bounded legacy compatibility. Test failure points and privacy, then commit.
- [ ] **3.5 Android and documentation.** Repeat the complete host suite, zero-diagnostic analysis, privacy and recovery integration checks, normal debug APK and separate source/clean-target AVD restoration. Record counts/checksums and negative scenarios without plaintext private payloads/passwords. Update the existing index, status, feature, verification and local publication record Markdown; validate links; final local commit. Never push.

## Review focus

1. Edits arriving while a save is awaiting I/O must remain dirty and commit the newer revision.
2. Cancellation/authentication expiry during export/import must not leak plaintext or report success.
3. Duplicate or malicious archive paths/IDs/references must be rejected before live writes.
4. Process termination between databases or file publication must leave durable, recoverable intent.
5. Restored locked records on a new device must remain inaccessible until securely reprotected.

## Checkpoint ledger

- Baseline inspection: source confirms `_replaceQuillController` drops the original edit listener. A reproducing widget test is required before repair. The existing backup remains notes-only and uses ordinary upsert for missing-ID restore; Home Undo still uses ambiguous `copyWith(id: null)`.
- Ruling: the user's explicit instruction to execute Phase 3 without stopping after a plan supplies the execution authorization. Implement sequentially in this checkout; do not add a separate worktree/integration branch or request another routine plan approval.

## Results and release gate

Pending execution. No unexecuted test, full-restore, encryption or MVP-completion claim is made. The original Phase A data-preservation incident remains historical and unresolved; data-bearing devices will not be installed over, cleared or uninstalled during this work.

### Checkpoint 3.0

The loaded-controller document subscription is now replaced/canceled correctly. Selection changes do not mark content dirty. Save requests share one in-flight operation; edit revisions and immutable attachment snapshots prevent an older save from clearing newer edits. Failed persistence retains dirty state and shows Save failed. Back waits for a pending save, then prompts for any remaining edits; disposal only cancels listeners/timers and never starts a write. New-note identity is retained before attachment persistence so retry cannot duplicate a partially saved draft. Attachment metadata cannot be replaced before lazy hydration completes.

Evidence: `02-autosave-red.md` reproduces body-only autosave failure; `03-autosave-listener-green.md` passes the repair; `04-save-order-red.md` reproduces all three ordering/failure/navigation defects; `05-editor-green.md` passes all six focused cases; `06-checkpoint30-host.md` passes all 45 host tests. Initial overlapping runs were stopped after compiler contention; their incomplete baseline log does not count as a passing suite.

### Checkpoint 3.1

Checkpoint 3.0 commit: `933e71c`; analyzer zero diagnostics, full host suite 45/45. F02/F04 original tests remain unchanged. New F03/F05 tests exercise the existing export/repository with real Sqflite, Drift and file bytes; only the external SharePlus boundary is substituted. All four fail for the expected behaviors in `08-recovery-baseline-red.md`. The ordinary suite remains the unchanged 45-test suite verified at checkpoint 3.0; red baseline cases stay in the explicit known-failures directory. New evidence is Markdown only; the earlier checkpoint raw-text files were wrapped without changing the recorded output.
