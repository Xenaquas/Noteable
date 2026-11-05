# Goldfish Annotated Review Report

**Status:** resolved with the documented U17 and Android acceptance deferrals
**Target:** `docs/rebrand/SIGNATURE.md`, `docs/rebrand/QA_MATRIX.md`, and the Phase 5 implementation/evidence
**Review date:** 2026-11-05
**Reviewers:** Isolated EGM design critic and implementation-readiness persona, each given the installed persona and matching standard in a fresh context.

The four supplied text files were work transcripts. The original Claude/Gemini audits and eight original screenshots were not available, so neither reviewer claimed to validate those unseen references. DeepSeek, ZCode, and ARTEMIS were not in the available tool registry.

## Prioritized Findings & AI Suggestions

### 1. [EGM Design Critic] — Severity: High

* **Affected scope:** [`SIGNATURE.md`](../../SIGNATURE.md#L35-L60), [`app_theme.dart`](../../../../lib/core/themes/app_theme.dart), [`app.dart`](../../../../lib/app/app.dart)
* **Discrepancy description:** The signature lacked documented alternatives, and production theme transitions were not reduced-motion-aware.
* **Rationale:** A design contract should record meaningful trade-offs, and the motion preference must affect the app itself rather than only a test fixture.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** The signature now compares palette, font-delivery, styling-authority, and wide-navigation alternatives. `App` reads reduced-motion state and sets the theme transition to zero when required; a production `App` widget test verifies switching.
* ***Proposed Edit:*** Applied in `SIGNATURE.md`, `lib/app/app.dart`, and `test/phase5_settings_test.dart`.

### 2. [EGM Design Critic / Implementation Readiness] — Severity: Medium

* **Affected scope:** [`phase5_schedule_test.dart`](../../../../test/phase5_schedule_test.dart#L145-L265), [`schedule_tab.dart`](../../../../lib/presentation/views/schedule/schedule_tab.dart#L426-L475), [`QA_MATRIX.md`](../../QA_MATRIX.md#L15)
* **Discrepancy description:** Initial contrast evidence covered calendar date labels but did not cover the selected Focus legend chip under dynamic colors.
* **Rationale:** U4 includes both calendar dates and focus chips; source inspection alone did not establish chip text contrast.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** S13 checks dynamic light/dark date contrast. Added S14 reads the rendered selected `FilterChip` label and background and checks AA contrast in both dynamic brightness schemes. S14 passes.
* ***Proposed Edit:*** Applied in `test/phase5_schedule_test.dart`; the QA matrix now cites S14.

### 3. [EGM Design Critic / Implementation Readiness] — Severity: Medium

* **Affected scope:** [`settings_screen.dart`](../../../../lib/presentation/views/settings/settings_screen.dart#L951-L980), [`SIGNATURE.md`](../../SIGNATURE.md#L52-L54), [`QA_MATRIX.md`](../../QA_MATRIX.md#L28)
* **Discrepancy description:** The font picker constructed a Google Fonts preview for every row, which could initiate loading for all font options when opening the sheet. The previous verification claim also overstated actual rendering coverage.
* **Rationale:** The choices are not bundled and their non-Roboto output/offline delivery has not been rendered and accepted.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** Removed the preview callback so the picker lists names without eagerly requesting each font. The rendered Quill test now covers the verified Roboto path and combined text scaling. The six existing Google Fonts-backed options are preserved and honestly marked **DEFERRED** for actual glyph/offline verification; no dependency or assets were added.
* ***Proposed Edit:*** Applied in `settings_screen.dart`, `test/notehaven_theme_ux_04b_test.dart`, `SIGNATURE.md`, `QA_MATRIX.md`, and `HANDOFF.md`. The underlying U17 verification remains an explicit deferral.

### 4. [EGM Design Critic] — Severity: Medium

* **Affected scope:** [`QA_MATRIX.md`](../../QA_MATRIX.md#L13), [`phase4_task_editor_test.dart`](../../../../test/phase4_task_editor_test.dart#L335), [`evidence/phase5/README.md`](README.md#L18-L21)
* **Discrepancy description:** Earlier U2 wording implied a cold-start artifact that was not present.
* **Rationale:** A source and host-widget test do not prove the Android startup notification behavior.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** The matrix now states the source/host evidence only and preserves Android confirmation as pending. The test verifies the inexact-alarm notice appears only after saving a task with a reminder. The evidence index explicitly says there is no startup log artifact.
* ***Proposed Edit:*** Applied in `QA_MATRIX.md` and the evidence README.

### 5. [EGM Design Critic] — Severity: Low

* **Affected scope:** [`settings_screen.dart`](../../../../lib/presentation/views/settings/settings_screen.dart#L1372-L1416), [`SIGNATURE.md`](../../SIGNATURE.md#L25-L33)
* **Discrepancy description:** Material You explanatory copy did not clearly preserve saved custom accent precedence.
* **Rationale:** A stored accent remains higher priority than automatic palette selection.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** Settings now states saved accent first, enabled Material You second, and Pine Teal fallback last.
* ***Proposed Edit:*** Applied in the theme sheet copy and signature precedence contract.

### 6. [EGM Design Critic / Implementation Readiness] — Severity: Medium

* **Affected scope:** [`HANDOFF.md`](../../HANDOFF.md#L8-L25), [`evidence/phase5/README.md`](README.md#L5-L16), [`IMPLEMENTATION_LOG.md`](../../IMPLEMENTATION_LOG.md#L62-L78)
* **Discrepancy description:** The handoff used to claim every U finding passed, emulator filenames/heading could imply final-source captures, and final build/test evidence lagged the candidate.
* **Rationale:** Design and readiness verdicts must match the evidence actually collected.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** The handoff now scopes UI DESIGN PASS and names U17 as deferred, identifies the latest installed-session capture as pre-final, and records Android QA as PARTIAL. The full suite, analyzer, and arm64 build were rerun; the final APK hash and 388-test count are recorded. Schedule and Settings captures remain historical, and no final APK installation is claimed.
* ***Proposed Edit:*** Applied in the handoff, implementation log, and evidence index.

### 7. [EGM Implementation Readiness] — Severity: Medium

* **Affected scope:** [`HANDOFF.md`](../../HANDOFF.md#L12-L16), [`IMPLEMENTATION_LOG.md`](../../IMPLEMENTATION_LOG.md#L72-L75)
* **Discrepancy description:** A `SECURITY REGRESSION: FAIL (QA handling)` label could be read as a product source-security finding.
* **Rationale:** The incident is a QA data-preservation boundary failure; no auth or locked-content authorization path was changed.
* ***AI Suggestion:*** PROPOSE FIX
* ***Justification:*** The handoff now reports **SECURITY REGRESSION: NOT VERIFIED** and separately reports **QA DATA-PRESERVATION INCIDENT: FAIL** with the version-downgrade/uninstall facts and possible data loss.
* ***Proposed Edit:*** Applied in `HANDOFF.md`.

## Resolution summary

- Accepted and applied: 7 findings.
- Contested: 0.
- Escalated: 0.
- Declined: 0.
- Remaining acceptance limitations: U17 non-Roboto glyph/offline behavior; no final-build Android install/journey, physical device, ARTEMIS trace, or original screenshot comparison. These are stated in the QA matrix and handoff rather than reported as passes.

The isolated reviewers did not run tests or modify files. Verification evidence comes from the parent run recorded in `IMPLEMENTATION_LOG.md`.
