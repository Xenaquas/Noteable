# Phase 3 backup recovery and data integrity

**Execution date:** 20 October 2026. **Status:** PASS for the bounded Phase 3 API 35 engineering gate; overall MVP/physical-device release NOT VERIFIED.

## Baseline and scope

Verified clean checkout at `4b806e1`, branch `phase-2/privacy-hardening`, descended from `cbaad25` and `6063142`. Work continues on the single local branch `phase-3/recovery`. No remote changes, cloud document updates or diagram-tool updates are authorized for this execution. Documentation outputs are Markdown under `docs/` and the root README; earlier Word/cloud artifacts remain historical snapshots.

This is the canonical execution report and checkpoint ledger. The supplied Phase 3 specification governs scope: autosave, durable attachments, Undo, complete encrypted snapshots, validated collision-safe restore, interrupted-import recovery and real Android A-to-B verification. Phase 4 is excluded.

## Implementation plan and checkpoints

Implementation is performed inline, following the supplied sequential checkpoints. Each checkpoint requires a reproducing test where applicable, focused changes, green regression results and a local commit before advancing.

- [x] **3.0 Editor autosave.** `note_editor_screen.dart` and `test/note_editor_autosave_test.dart`: prove loaded-body/new-body persistence, listener replacement, debounce, overlapping saves, failure feedback, navigation and authorization. Saved must describe a committed revision, not a pending edit. Run focused tests and the host suite, then commit.
- [x] **3.1 Recovery regressions.** Preserve the original F02/F04 reproduction record. Add executable F03 completeness and F05 temporary-source durability failures using real SQLite/Drift/files. Cover missing IDs, collision, corrupt input and failed authorization. Keep red baseline cases separate until implementation fixes them; commit the accurate test baseline.
- [x] **3.2 Media and Undo.** Add owned-media copying with generated filenames, bounded streams, size/SHA-256 verification and incomplete-copy cleanup. Add explicit insertion/update/deleted-record restoration APIs, retaining note identity and relationships for Undo. Extend repository and actual Home/attachment flows without replacing Riverpod or navigation. Verify all affected regressions, then commit.
- [x] **3.3 Snapshot format.** Implement a bounded versioned snapshot with actual persisted entities, attachment bytes, portable preference allowlist, counts, SHA-256 and authenticated passphrase encryption using established libraries. Require operation-scoped authorization at the service boundary. Document the exact format in `docs/architecture/BACKUP_FORMAT_SPEC.md`; retain protected-export restrictions until replacement tests pass. Audit Android automatic backup/transfer and commit.
- [x] **3.4 Validated recovery.** Validate the entire archive before live mutation, stage files, map every ID/reference, append without overwriting existing rows, journal intent durably, preserve verified pre-import recovery copies, and roll back interrupted multi-resource imports before normal database use. Add structured results/cancellation and bounded legacy compatibility. Test failure points and privacy, then commit.
- [x] **3.5 Android and documentation.** Repeat the complete host suite, zero-diagnostic analysis, privacy and recovery integration checks, normal debug APK and separate source/clean-target AVD restoration. Record counts/checksums and negative scenarios without plaintext private payloads/passwords. Update the existing index, status, feature, verification and local publication record Markdown; validate links; final local commit. Never push.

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

Final checkpoint results below supersede the intermediate checkpoint statuses. No MVP-completion claim is made. The original Phase A data-preservation incident remains historical and unresolved; data-bearing devices will not be installed over, cleared or uninstalled during this work.

### Checkpoint 3.0

The loaded-controller document subscription is now replaced/canceled correctly. Selection changes do not mark content dirty. Save requests share one in-flight operation; edit revisions and immutable attachment snapshots prevent an older save from clearing newer edits. Failed persistence retains dirty state and shows Save failed. Back waits for a pending save, then prompts for any remaining edits; disposal only cancels listeners/timers and never starts a write. New-note identity is retained before attachment persistence so retry cannot duplicate a partially saved draft. Attachment metadata cannot be replaced before lazy hydration completes.

Evidence: `02-autosave-red.md` reproduces body-only autosave failure; `03-autosave-listener-green.md` passes the repair; `04-save-order-red.md` reproduces all three ordering/failure/navigation defects; `05-editor-green.md` passes all six focused cases; `06-checkpoint30-host.md` passes all 45 host tests. Initial overlapping runs were stopped after compiler contention; their incomplete baseline log does not count as a passing suite.

### Checkpoint 3.1

Checkpoint 3.0 commit: `933e71c`; analyzer zero diagnostics, full host suite 45/45. F02/F04 original tests remain unchanged. New F03/F05 tests exercise the existing export/repository with real Sqflite, Drift and file bytes; only the external SharePlus boundary is substituted. All four fail for the expected behaviors in `08-recovery-baseline-red.md`. The ordinary suite remains the unchanged 45-test suite verified at checkpoint 3.0; red baseline cases stay in the explicit known-failures directory. New evidence is Markdown only; the earlier checkpoint raw-text files were wrapped without changing the recorded output.

### Checkpoint 3.2

The note repository copies accepted media into app-owned `media/` before committing metadata. UUID filenames keep display names out of filesystem decisions; bounded streams, flushed writes and source/copy SHA-256 equality validate imported bytes. Existing external originals remain untouched. Note/attachment rows commit together in one Sqflite transaction; SQL failure rolls back edits and cleans new copies. Explicit `insertNote`, `updateNote`, and `restoreDeletedNote` distinguish identity semantics. An absent update ID is an error, never an implicit insertion.

**Retention decision:** schema v2 adds only `notes.is_deleted` with a non-destructive v1 migration. Delete hides a row and retains its ID, media, lock state and cross-database links indefinitely for recovery. Undo changes that flag transactionally, rechecks private-delete authorization and is idempotent. There is no permanent-purge feature or claim of deletion from storage. Hidden rows remain protected and must be included in future full snapshots. Startup cleanup removes only generated, unreferenced media and incomplete copies; original picker/legacy files are never deleted.

The editor uses the atomic save boundary and switches preview paths to committed owned files without replacing newer edits. Unavailable persisted legacy media stays referenced so body edits can save; the editor reports `Saved; attachment unavailable`. Newly added missing files fail instead of creating invalid rows. The Home Undo action now restores the existing record and reauthorizes after relock. PIN enrollment checks include hidden private notes.

Read-only review identified two concrete cases now covered by passing tests: normalized path aliases must not cause cleanup to delete a referenced physical file; missing legacy media must not block unrelated body persistence. Cleanup failures after a committed insert are deferred to startup, preventing a retry from duplicating a successful new note. A new writer gate releases its lease before the command completes and supports nested repository calls; all other workspace writers will join it at the snapshot checkpoint.

**Validation:** 54/54 host tests passed before the final two review cases; final focused tests 17/17 cover all 11 media/migration/Undo cases plus six editor regressions. Final analyzer result is recorded in `13-checkpoint32-analysis.md`. Native restart/Undo, process interruption and full 56-test repetition remain for checkpoint 3.5. No emulator installation or user-data reset occurred. Evidence `10`–`13` includes actual output; intermediate compile/lint corrections were not passing runs.

Checkpoint 3.1 commit: `1962db7`. Known-failure originals remain intact; F04/F05 behavioral coverage is now in the ordinary suite. F02/F03 remain open until backup/import implementation and verification.

### Checkpoint 3.3

Checkpoint 3.2 commit: `88668f2`. The new `.nblbackup` format contains every actual workspace table, bytes for every attachment, retained deleted notes and approved portable preferences. Device notification handles, PIN/secure-storage data, biometric state and session capabilities are excluded. Single-note export uses the same encryption with explicit limited scope. Old plaintext APIs fail explicitly; Settings now prompts for a confirmed backup passphrase and reports cancellation accurately. Restore remains disabled until checkpoint 3.4.

AES-256-GCM authenticates both payload and envelope header. Argon2id v19 uses 19,456 KiB, two iterations and one lane with a fresh 16-byte salt and 12-byte nonce. Cryptography, large JSON/base64 processing and validation run in worker isolates. Encrypted output is reopened, authenticated and validated, then written/flushed and checked before publication. Exact schemas, counts, checksums, limits, exclusions and compatibility are documented in [BACKUP_FORMAT_SPEC.md](../architecture/BACKUP_FORMAT_SPEC.md). This is portable-backup encryption only; local databases/media are not encrypted at rest.

All application note/productivity mutations and portable preference writes now share the snapshot gate. A reproducing review test showed caller progress callbacks inheriting an active mutation lease and bypassing exclusion; observers now run without that lease. The before-fix failure is recorded in `14-snapshot-writer-red.md`, and the corrected test passes. A second review found the installed file-picker Android save implementation can return success for a null output stream. The app now has a focused native SAF save handler requiring non-null streams and exact destination read-back length/SHA-256. Failure retains the encrypted source; it cannot report saved. No `FLAG_SECURE` relaxation was made. Native document-provider behavior awaits checkpoint 3.5 verification.

Android OS cloud backup is opted out; cloud/device-transfer rules exclude all workspace and credential domains, including device-protected domains. The previous credential-only exclusions left plaintext workspace files eligible for transfer. Automatic backup's nonfunctional schedule selector is now accurately labeled unavailable; no scheduled service was introduced.

**Validation:** full host suite **66/66 PASS**; `flutter analyze --no-pub` **zero diagnostics**; normal `flutter build apk --debug --no-pub` **PASS**. Crypto tests exercise round trip, wrong passphrase, bit tampering, truncation and fresh random salt/nonce. Real-database snapshot tests verify every entity, media bytes, hidden-note retention, limited-scope export, missing-media rejection, both-database writer exclusion, authorization revocation and cancellation. A destination contract test rejects corrupted writes and distinguishes cancellation. Actual output is in evidence `15`–`17`. Initial new-API compilation and test-fixture initialization failures were corrected; they are not counted as passing runs. Build warnings concern the existing AGP/Kotlin versions; dependencies were not upgraded.

The snapshot is complete within explicit MVP resource limits. Oversized workspaces fail rather than silently omitting data. No native A-to-B recovery, interrupted restore, credential enrollment or overall Phase 3 release PASS is claimed at this checkpoint.

### Checkpoint 3.4 — implementation under verification

`WorkspaceRestore` now inserts explicitly, remaps all supported IDs and relationships, and never updates unrelated records on collision. Clean mode rejects nonempty workspaces. Merge appends copies, reuses identical labels with a skipped count and uniquely renames conflicting labels. Existing dangling references are reserved during allocation. Imported private records require a target-device PIN and authenticated restore session; they acquire no note-reading grants. Source credentials are excluded.

Input validation finishes before live writes. Recovery stages verified media, integrity-checked pre-import SQLite copies and a durable operational journal. Notes, productivity data, media and preferences activate in ordered steps. Recovery compensates only additions whose ownership hashes match, restores preferences and verifies original counts. The two databases and files are separate resources, not one atomic transaction. Interrupted compensation is retried before normal startup; unsuccessful recovery blocks repository access and hides cached UI. Verified durable completion remains authoritative if acknowledgement or cleanup fails. Nothing resets or swaps existing user databases.

Focused real-database coverage: **18 restore tests passed** in the extended run, including legacy list/object ZIPs, fresh-device PIN enrollment, canceled authentication, authorization revocation, cancellation after the notes commit, seven injected failure checkpoints, a failed rollback followed by startup recovery, preference compensation, durable completion acknowledgement and dangling-reference collisions. The accompanying validation run initially had a test-fixture type error when inserting a double into an inferred integer map; the fixture was corrected by JSON round-tripping before mutation. That failed run is not represented as a completely passing suite. Fresh full-suite and native results are still pending.

The format specification now describes journal states, compensation, limits, legacy omissions and all twelve portable preference keys. Font-scale validation matches the actual Settings type/range, preventing imported preferences from causing a getter type error or slider assertion.

### Responsiveness and device-preview request — 20 October

The user additionally requested slowness fixes, responsive layouts and an APK for physical-device progress review. A real SQLite regression reproduced UI-isolate blocking; Drift now uses its established background-isolate connection with the same database files/schema. The regression passes after the change. File Manager now computes its filtered/sorted view once per build, avoids synchronous image existence checks and bounds thumbnail decoding to display size. Explicit note ZIP sharing streams compression in a worker isolate and assigns safe unique member names; display names cannot become traversal paths or overwrite another member. Missing media aborts sharing instead of silently omitting it.

Enlarged-text widget checks reproduced overflow in dashboard metrics, Focus controls, fixed-height empty states, Settings trailing values and the recovery screen. Targeted wrapping, flexible sizing and scrolling retain existing navigation and appearance. The matrix covers 320×568, 568×320, 800×1280 and 1280×800 logical pixels at text scale 1.8. Final matrix/full-suite results and APK build identity will be recorded below after execution. This is bounded verification, not a claim that all screen sizes, device speeds or MVP features are verified.


### Checkpoint 3.4 verification result

Host suite: **127/127 PASS**, followed by **21/21 PASS** for the added route-layout and blocked-notification regressions, and **4/4 PASS** for backup/restore Settings dialogs. The 36 basic screen/viewport combinations cover dashboard, Notes, Tasks, Schedule, Files, Settings, recovery, editor and preview at 180% text. Landscape backup passphrase entry additionally exercises an open keyboard; the single-note picker remains scrollable. Modal test scrolling initially missed a target; after correcting the helper, a separate red run reproduced the actual picker overflow before its fix.

The new recovery boundary also exposed unhandled notification reconciliation while repositories were blocked. Lifecycle/polling now defer during recovery, including rejection of a queued call; no reminder scheduling redesign was made. Android filesystem sync/free-space checks run on the existing worker executor. Initial compilation found that Android does not expose `O_DIRECTORY`; the replacement opens read-only and verifies the descriptor with the public `S_ISDIR(fstat(...).st_mode)` before fsync. SDK inspection confirmed the API, and the subsequent normal debug build passed.

Normal debug APK: **222,029,855 bytes**, SHA-256 `384F2E350196424EAB129E8530642FC3FBB6EF4C748B12C2E24DF18F95BA3447`. This artifact has not yet been installed or run for native Phase 3 verification. The last analyzer run had zero diagnostics; final analysis follows the final UI/native-fixture changes. Checkpoint 3.4 is complete at source/host/build level; **checkpoint 3.5 and the P0 Android release gate remain NOT VERIFIED**. Restore stays disabled in Settings until that gate passes.

## Root causes and repair boundaries

| Defect | Root cause | Implemented repair |
| --- | --- | --- |
| Rich-text autosave | Loading a document replaced the controller without its document subscription; overlapping saves could clear newer edits | Replace subscriptions together, track immutable revisions and serialize committed saves; Back waits for persistence |
| F02 missing-ID restore | Treating a supplied ID as an UPDATE did not establish insertion or conflicts | Explicit insert/update APIs; validated restore allocates IDs and remaps all relationships without overwriting existing rows |
| F03 incomplete backup | Notes JSON and a ZIP filename were treated as complete recovery | Versioned all-entity manifest, attachment bytes, portable preference allowlist, checksums and authenticated encryption; independently verified destination |
| F04 Undo | Clearing an ID through nullable `copyWith` retained the original value after destructive deletion | Additive soft-deletion migration, retained identity and relationships, authorized restoration of the same record |
| F05 disappearing media | Attachment metadata referenced temporary picker/source files | Verified bounded copies into owned media before SQL metadata commit; original files remain untouched |
| Interrupted import | Two databases, preferences and files have no shared transaction | Validated staging, verified pre-import copies, durable intent journal, ownership-checked compensation and startup recovery before providers |
| UI blocking/layout | Main-isolate SQLite, repeated per-row sorting, synchronous disk probes and rigid constraints | Background Drift, one view calculation per build, bounded async thumbnails, off-isolate sharing and focused flexible/scrollable layouts |
| Restored preference cache | Retained view models kept old sort/filter settings when portable preferences changed or disappeared | Reload on refresh; apply explicit missing-key defaults under the workspace boundary |

The [exact changed-file inventory](PHASE_03_CHANGED_FILES.md) includes source, tests and Markdown relative to verified baseline `4b806e1`. The [device-preview ledger](PHASE_03_DEVICE_PREVIEW.md) contains APK identity and the manual Android checklist. No remote publication is performed.

## Current limitations

- Portable backup encryption does not encrypt local SQLite/media at rest. Protect the device and keep the backup passphrase separately; device PINs and verifiers do not transfer.
- Format bounds are explicit: 64 MiB plaintext snapshot, 32 MiB per media file, 40 MiB total media, 4,096 media entries and 100,000 rows. Larger supported editor attachments can exceed backup limits; export must fail visibly instead of omitting them.
- Soft-deleted notes/media are retained indefinitely. There is no automatic permanent purge. Recovery copies may remain when recovery or cleanup cannot finish.
- Restore uses SQLite `VACUUM INTO` for pre-import copies. Compatibility with older Android SQLite runtimes is unverified; staging failure occurs before live mutation. Minimum APK install version is not a recovery certification.
- Task/subtask editing and reminder-lifecycle defects assigned to Phase 4 remain outside this execution. Complete MVP readiness is not claimed.
- Physical-device performance, all OEM document providers, external attachment-viewer apps, every screen size/accessibility configuration and non-Android platforms require further verification.
- A requested independent review agent did not return a successful review. No independent reviewer approval is claimed; executed tests and direct source review are the recorded evidence.

## Checkpoint 3.5 intermediate verification

Source installation A, a newly provisioned disposable API 35 AVD, passed the native editor/owned-media/Undo/full-snapshot test and a separate force-stop/relaunch persistence test. All eight table counts, canonical record hashes and attachment hashes were retained. Actual Android local Downloads save/read-back and picker cancellation both passed. Evidence [26](../evidence/phase-3-2026-10-20/26-native-source.md), [27](../evidence/phase-3-2026-10-20/27-native-restart-and-save.md).

The restored-preference regression passed 3/3 after all three cases failed before the fix; [evidence 28](../evidence/phase-3-2026-10-20/28-restored-preferences.md). Fresh analysis reports **zero diagnostics** after these source and native-fixture changes. Final complete host-suite repetition and independent target/process-death verification are still running.

## Checkpoint 3.5 final result

**Phase 3 gate: PASS on the two isolated API 35 synthetic installations.** Full host suite: **155/155 PASS** (`flutter test --no-pub --concurrency=1`, 3m39s). After enabling verified restore in Settings: **8/8 focused PASS**, **flutter analyze --no-pub: zero issues** (14.4s). Fresh normal debug and privacy integration APK builds both passed. Eight current-source native privacy scenarios passed in 42s, then the integration driver returned exit 0. Its first connection failed and removed the ADB forward; restoring that forward allowed connection to the same completed run, without restarting or hiding a failing assertion.

Actual native source export, restart, SAF save/readback and cancel, independent empty destination restore, collision-safe merge, negative archives, low-space failure and fresh process-death recovery passed. Final destination counts: notes **5**, attachments **4**, tasks **2**, subtasks **4**, schedules **2**, reminders **6**, labels **1**, label links **2**. Four configured portable preferences, all eight canonical table hashes and all attachment byte hashes matched the pre-interruption baseline after production startup recovery. Twelve preference keys are supported; four were configured in this fixture.

Two real Android failures were fixed before PASS: row-returning journal PRAGMAs require query APIs; startup media collection must canonicalize both saved references and enumerated candidates. The first process-death run exposed media loss on synthetic B. Its four synthetic media files were explicitly repaired from the verified original archive; this rescue is not counted as a successful recovery. A **new** interrupted restore and normal production startup then passed with the canonicalization fix. Evidence preserves the failed and successful runs separately.

| Acceptance | Result and evidence |
| --- | --- |
| R01–R04 autosave/restart/owned media/Undo identity | Native source and reopened source PASS; 26–27 |
| R05–R10 full snapshot, A→B, media, subtasks, relationships, target privacy | Native target PASS; 32 |
| R11–R15 wrong password, corruption, manifest, collisions, unrelated data | Native target and repository PASS; 32 |
| R16 actual process termination between database commits | Fresh production-startup recovery PASS after recorded repair; 33–36 |
| R17 actual low storage | Safe failure at 11,718,656 free bytes, original counts unchanged; 32 |
| R18 cancellation | Native SAF cancel, staged import cancel and widget feedback PASS; 27, 32 |
| R19 bounded legacy notes-only import | PASS with explicit omissions warning; 32 |
| R20 privacy regression | Eight current-source native scenarios PASS; 40 |

Current normal debug universal APK: `build/phase3-apks/Noteable-phase3-debug-universal.apk`, **222,031,183 bytes**, SHA-256 `E847B023AB70B66CA6A39F84D7D2EB114B92875D80937C8582B1A5506FB55694`. It contains arm64-v8a, armeabi-v7a and x86_64, minimum API 24, target/compile API 36. This is a debug preview, not a performance/store certification. The final optimized universal preview will follow the separately authorized Phase 4 implementation. See [device instructions](PHASE_03_DEVICE_PREVIEW.md).

Checkpoint commits: 3.0 `933e71c`, 3.1 `1962db7`, 3.2 `88668f2`, 3.3 `af92df4`, 3.4 `840ddce`; 3.5 is the commit containing this finalized report. Its exact hash will be recorded as the Phase 4 starting baseline. [Exact files](PHASE_03_CHANGED_FILES.md), [reproducible native QA](PHASE_03_ANDROID_QA.md), [format and recovery decisions](../architecture/BACKUP_FORMAT_SPEC.md).

**Remaining gate:** physical-device APK testing, OEM providers/viewers, release performance, all device sizes, older Android SQLite and native dark/light smoke are NOT VERIFIED here. Responsive host checks cover nine screens across four viewports at 180% text. Phase 4 task/subtask/notification defects remain open at this checkpoint and are the next authorized work. Global P0/MVP release readiness remains **NOT VERIFIED**; no Phase 5 or remote publication is authorized.
