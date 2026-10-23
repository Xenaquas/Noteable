# NoteHaven V1 refinement log

## Cycle 1 Truthful UI and action paths

Date: 24 October 2026. Branch: `codex/notehaven-v1-ux`.
Starting HEAD: `c18f6cb`. Result: PARTIAL, uncommitted.
No AGENTS.md was found by repository discovery or along the edited paths.
Tracked source was clean at entry; existing untracked work was preserved.

### Action matrix

Source traced means the handler and its downstream result were read. It does
not certify a native workflow. No native tests or APK builds ran in this cycle.

| Label | Handler | Actual end result | Evidence status |
|---|---|---|---|
| New note and Text note | `_openEditor` | Blank editor route, guarded against duplicate pushes | Source traced; native NOT VERIFIED |
| Task | `_openTaskEditor` | Existing task editor | Source traced; native NOT VERIFIED |
| Schedule event | `_createSchedule` | Existing form result saved through schedule repository | Source traced; native NOT VERIFIED |
| Files | `_pickAttachments` | File picker paths become drafts, then `saveNoteWithAttachments` references | Source traced; native NOT VERIFIED |
| Photo from gallery and Capture photo | `_pickImage` | Image picker, attachment draft, same save boundary | Source traced; native NOT VERIFIED |
| Video from gallery | `_pickVideo` | Video picker, attachment draft, same save boundary | Source traced; native NOT VERIFIED |
| Record audio | Readiness gate then `_recordAudioFlow` | Disabled before its only initialization path; recording would write AAC then attach | Confirmed unreachable from fresh editor; native NOT VERIFIED |
| Checklist | No creation or Insert handler | Absent; Quill formatting is a separate path | Deferred in requested surfaces |
| Reminder | No Note Options handler | Absent | Deferred |
| Find in note | No Note Options handler | Absent | Deferred |
| Make a copy | No Note Options handler | Absent | Deferred |
| Share/export | No editor option; Home `_shareNoteOptions` to PDF/ZIP helpers | Share authorization, PDF bytes or ZIP archive, reauthorization, `Share.shareXFiles` | Archive unit test PASS; native share/PDF workflow NOT VERIFIED |
| Save | `_save` and `_performSave` | Authorized `saveNoteWithAttachments` operation | Source traced; editor test run blocked |
| Change category | `_showNoteOptions` category result | Changes selection, marks dirty, queues autosave | Source traced; editor test run blocked |
| Lock/Unlock | `_toggleLock` | Existing authorization/lock state path, persistence through Save | Source traced; native NOT VERIFIED |
| Delete note | No editor option | Absent from Note Options | Deferred on this surface |

### Isolated patch

Highest-risk false affordance: recording's disabled entry said “Mic not ready”,
suggesting a transient device problem. It now says “Audio recording unavailable”
and “Unavailable in this preview” while retaining the existing disabled gate.
No recorder, permission, persistence or sharing implementation was introduced.

Changed files:

- `lib/presentation/views/note_editor/note_editor_screen.dart`: recording copy only.
- `test/notehaven_editor_ux_test.dart`: disabled audio/deferred-action regression.
- `docs/design/CODEX_V1_CONTEXT.md`: source context card.
- `docs/design/CODEX_V1_REFINEMENT_LOG.md`: this rolling record.

`dart format` ran only on the changed Dart files. Unrelated editor formatting
was restored; the changed block retains formatter output.

### Tests and stop condition

The new regression first failed because the truthful unavailable label was
absent. After the copy patch, the targeted command was:

`flutter test --no-pub test/notehaven_editor_ux_test.dart test/note_share_archive_test.dart --reporter expanded`

Result: 1 passed, 2 failed. Archive safe names and attachment byte checks passed.
The new editor test timed out in `pumpAndSettle`; the existing editor test then
timed out waiting for loaded content. These failures were not skipped or
reclassified as passes. Per the cycle contract, work stopped without a commit.
Logs: `%TEMP%/notehaven-cycle1-red.log`, `%TEMP%/notehaven-cycle1-green.log`,
`%TEMP%/notehaven-cycle1-analyze.log`. `flutter analyze --no-pub` passed with no
issues (44.6 seconds). `git diff --check` passed.

### Security wording and design discrepancy

Targeted searches found no “Everything is encrypted on-device”, “biometric
encrypted”, or equivalent on-device at-rest claim in running app text.
The empty-state Flutter copy gives a creation instruction, not an encryption
promise. Local design text does not prove what current live Stitch images say.
No authenticated Stitch session or image wording was established in this cycle,
so no remote edits were made and no Flutter security-copy fix is claimed.

Exact requested correction if that wording remains in Stitch SCREEN 10
`f68de975c4834d308f8eeeccebd187d9`: replace any “Everything is encrypted
on-device” or “biometric encrypted” assurance with “Notes are stored locally on
this device. Lock private notes with your PIN or biometrics.” Do not depict
encryption at rest as an implemented capability. The Interaction Spec's
“decrypted/viewed” wording also exceeds the established source evidence.

### Risk and final Android audit

Copy-only runtime risk is low; test evidence is unresolved. The earlier report's
recording, checklist and full Note Options claims are unsupported by inspected
source. Final audit must exercise native pickers, recording permission/error and
file lifecycle if later enabled, authorized sharing, reopen persistence and
privacy cancellation. It must independently verify screenshot protection and
security wording; no prior native success is adopted as Cycle 1 evidence.

Tools used: Git, PowerShell, ripgrep, Dart formatter, Flutter targeted tests and
analyzer, claude-mem work state. Skills: systematic debugging; UI/UX Pro Max
accessibility guidance read. Context7/Figma/Stitch were unnecessary for this
copy-only patch; none were called. No dependencies installed or agents spawned.

### Five line handoff

1. Start from `c18f6cb` plus the uncommitted Cycle 1 patch; preserve other work.
2. Investigate the focused editor test settling failure before accepting Cycle 1.
3. Keep recording unavailable; absent editor actions remain deferred.
4. Native recording/export and image-only Stitch claims remain NOT VERIFIED.
5. Do not start Cycle 2, build, merge or push without the next user instruction.

## Cycle 2 Editor save integrity and keyboard focus

Date: 24 October 2026. Starting HEAD: `c18f6cb` on
`codex/notehaven-v1-ux`. Only Cycle 2 was authorized. Cycle 1's uncommitted
audio-copy change, its test and all unrelated untracked artifacts were preserved.
Cycle 1 was not re-audited or accepted by this cycle.

### Verified behavior and isolated fix

The historical replaced-controller listener defect is already fixed:
`_replaceQuillController` cancels the old subscription and listens to
`next.document.changes`. No Quill/controller rewrite was needed.

Reproduced defect: rapid body edits followed by Back before the two-second
debounce opened the discard dialog rather than flushing normal pending edits.
The new regression failed against this behavior. `_confirmExit` now attempts
the existing save operation for dirty, unlocked, nonempty notes without a
previous save failure, then checks state again. It uses `fromAuto: true` so
navigation remains owned by Back. Locked, failed, empty or not-ready states
retain the existing discard/retry protection. Autosave timing is unchanged.

Changed Cycle 2 paths:

- `lib/presentation/views/note_editor/note_editor_screen.dart`: Back flush only.
- `test/note_editor_autosave_test.dart`: exact saved and reopened Delta assertions.
- `test/note_editor_save_order_test.dart`: rapid-edit Back, format/Insert focus
  continuity and pause/resume regressions.
- `docs/design/CODEX_V1_REFINEMENT_LOG.md`: this append; existing Cycle 1 history retained.

### Targeted evidence

Baseline editor tests: 6 passed. The rapid-edit Back regression then failed
because the discard dialog was visible. Final focused editor run: 9 passed:

`flutter test --no-pub test/note_editor_autosave_test.dart test/note_editor_save_order_test.dart --reporter expanded`

Evidence includes an existing note body edit followed by autosave/reopen with
exact Delta equality; rapid edits and immediate Back persisting the final body;
queued revisions; injected write failure displaying Save failed without Saved;
Format and Insert dismissal retaining controller identity and cursor position;
focus reacquisition and continued body editing; pending content surviving a
simulated pause/resume and subsequently saving.

New test harness setup was corrected before the passing run: route dismissal
must wait for editor removal, and Flutter lifecycle transitions include hidden
and inactive states. No existing regression was skipped. New tests advance the
widget test's fake clock for debounce and modal transitions, not wall-clock
sleeps. Existing repository completion polling was reused.

`dart format` ran only on the three changed Dart files. Existing formatting
outside the modified editor method/test block was retained to avoid broad churn.
Logs: `%TEMP%/notehaven-cycle2-baseline.log`, `notehaven-cycle2-red.log`,
`notehaven-cycle2-check.log`, `notehaven-cycle2-green.log` and
`notehaven-cycle2-analyze.log`. Analyzer/commit outcome is recorded below.

### Risk and final Android audit handoff

Scope is one Back behavior change; storage and authorization paths are reused.
The editor has no lifecycle save-flush observer: host pause/resume proves
retention while the process lives, not durable persistence if Android kills
the process before debounce completion. Immediate background flush and native
process-death behavior remain NOT VERIFIED and were not added in this cycle.
`CanvasScaffold` already applies safe areas and keyboard viewInsets. Real IME
resize, cursor composition, keyboard reopening and toolbar insets remain for
the final native audit; host focus checks are not native acceptance evidence.

Tools: Git, PowerShell, Dart formatter, Flutter editor tests/analyzer and
claude-mem work state. Skills: systematic debugging and test-driven development.
No Context7 call was needed for a new package API. No full suite, native test,
APK build, schema/dependency change, merge, push or next cycle was run.

Outcome: PASS for the targeted host scope. Analyzer reported no issues;
`git diff --check` passed. One isolated local Cycle 2 commit uses subject
`fix(editor): flush pending body edits before Back navigation`. Cycle 1 audio
copy and its test remain unstaged. This log retains Cycle 1 history as supplied.
Native-only acceptance remains explicitly outstanding for the final audit.

## Cycle 5 Bottom sheet accessibility and responsive polish

Date: 24 October 2026. Starting HEAD: `7ac6eb5`, branch
`codex/notehaven-v1-ux`. Only Cycle 5 authorized. Earlier uncommitted Cycle
1/3/4 source, tests and rolling-log entries were preserved. This cycle changes
only the existing Insert and Note Options bottom padding, one focused test file
and this log append. No design ambiguity required a Stitch call.

### Reproduced defect and minimal fix

Both sheet scroll views added keyboard insets and 16dp bottom space but omitted
the bottom safe-area padding. With a simulated 24dp gesture region, the last
action ended at y=836 on an 852dp viewport, intruding 8dp into the gesture region
that begins at y=828. The regression failed before the fix, including a repeat
with text scaling and physical insets correctly inherited by modal routes.

Both scroll views now add `MediaQuery.paddingOf(ctx).bottom` alongside their
existing keyboard inset and 16dp spacing. No action, authorization, save timing,
toolbar, animation package, theme or storage behavior was added/replaced.

Changed Cycle 5 paths:

- `lib/presentation/views/note_editor/note_editor_screen.dart`: two sheet paddings.
- `test/notehaven_sheet_accessibility_test.dart`: focused layout/accessibility tests.
- `docs/design/CODEX_V1_REFINEMENT_LOG.md`: this append only.

### Focused evidence

`flutter test --no-pub test/notehaven_sheet_accessibility_test.dart test/privacy_routes_test.dart --name 'sheet|editor direct route' --reporter expanded`

Result: 5 passed. Three sheet matrix cases cover 320x568 at 2x, 568x320 at 2x,
and 393x852 at default scale. They check actual supported action labels,
scrollability, last-action bounds above the gesture region and at least 48dp
ListTile heights. Modal routes inherit the reduced-motion flag and enlarged
text via a MediaQuery around Navigator, not just the editor subtree.

The interaction case checks sheet semantics labels, outside dismissal, focus
reacquisition, labeled toolbar controls with measured 48dp minimum bounds,
keyboard-open (200dp synthetic inset) and keyboard-closed transitions and Back
dismissal. Exactly one expanded Quill toolbar is present in Format; the modal
barrier prevents input to the underlying compact toolbar. It does not remove
that underlying toolbar from the widget tree. Automatic IME restoration and
zero-duration system motion were not established by these assertions.

Delete is absent from the implemented Note Options sheet; the test asserts
absence rather than certifying destructive styling for an unsupported action.
Recording remains disabled; no recorder or checklist implementation was added.
The existing direct-private-editor test confirms cancelled PIN authentication
denies private data before editor actions become available. This is a host
authorization regression, not native biometric acceptance.

`dart format` ran only on changed Dart files; pre-existing editor formatting
outside the modified padding blocks was retained. `git diff --check` passed.
`flutter analyze --no-pub` passed with no issues (29.6 seconds).
Outcome: PASS for targeted host checks. Only the Cycle 5 padding hunks, its
test and log append are included in its local commit. Logs:
`%TEMP%/notehaven-cycle5-red.log`, `notehaven-cycle5-check.log`,
`notehaven-cycle5-check2.log`, `notehaven-cycle5-red-confirmed.log`,
`notehaven-cycle5-green.log`, `notehaven-cycle5-analyze.log`.

Tools: Git, PowerShell, Dart formatter, focused Flutter widget/authorization
tests, analyzer, claude-mem work state. Skills: systematic debugging and TDD.
No new package/API required Context7. No full suite, APK build, native test,
schema change, merge, push or follow-on cycle was run.

### Single final audit handoff

Cycle commits: Cycle 2 `7ac6eb5`; Cycle 5 is the local commit containing this
entry, subject `fix(editor): keep sheet actions above bottom system insets`.
Cycles 1, 3 and 4 remain partial/uncommitted; no pass is implied for them.
Their audio copy, query-generation fix and outgoing-Hero patch must be reviewed
as separate outstanding work, along with test cleanup/stalls. Do not include
them silently in an accepted release or claim a clean overall regression run.

Final native scenarios: compact/landscape 2x text and gesture navigation;
keyboard open/close and focus/cursor restoration; TalkBack traversal, action
names, disabled recording and effective touch targets; system reduced motion;
private PIN/biometric cancellation and FLAG_SECURE; rapid creation, view-mode
switching, Search and drawer/rail resume; autosave reopen and process death;
authorized sharing and backup/recovery. Build only after the final audit is
separately authorized. No new APK was produced in Cycle 5.
