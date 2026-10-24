# UX-01A — Notes Landing & Discovery Refinement

Date: 24 October 2026 (Asia/Calcutta). Result: **PASS for focused host/source scope**.

## Baseline and authority

- Branch: `codex/notehaven-v1-ux`.
- Starting HEAD: `1bb3ab51f7a73ba328b19e698eaa2df7c4c12828`.
- Index and tracked working tree were clean. Existing untracked builds, design documents, audit evidence and test artifacts were preserved and excluded from this commit.
- No applicable `AGENTS.md` was found in the workspace, its checked ancestors, or the source/test directories.
- Read the final independent re-audit's Decision A: **GO WITH CONDITIONS**. Its loaded-host CI result (283/287), inconclusive serial diagnostic, documentation discrepancies, unused audio permission and native privacy/recovery follow-ups remain unresolved. This cycle does not establish a global regression PASS or release readiness.
- Inspected the real HomeScreen Notes pane, HomeViewModel sorting/preferences, category entity/storage, SearchScreen route, NoteCard, responsive/discovery/navigation tests, `lib/app/app.dart`, and `lib/core/themes/app_theme.dart`.
- Used the relevant landing/search/capture portions of the Interaction Spec, Action Inventory, Active Flutter Design System and Stitch-to-Flutter mapping. Source takes precedence over stale claims about search-category chips and responsive rail behavior. No separately named approved Flow Brief was found locally; the user's detailed UX-01A brief and existing notes-first interaction specification supplied the approved scope.

## Design reference and decisions

Reference: `projects/16546446983880634630/screens/06c6215d6fa348b49505731283ee0be4` (Notes Landing).

Stitch MCP `get_screen` returned **Authentication required**. Remote design readback was **not performed**. Inspected the independently verified local image `docs/design/review-evidence/stitch-1.png`; its screen ID is corroborated in `INDEPENDENT_DESIGN_REVIEW.md`. No remote screen was generated or edited.

The screen answers “Which note do I need, or what do I want to capture?” with the note feed as the main content. Its actual objects are notes, stored categories, pin/lock states, dates and attachment indicators. Search and direct capture remain one tap away. No statistics, cloud promises, tags or notebooks were added.

Applied the requested design, design-taste-frontend, ui-ux-pro-max and ponytail skills to this existing native screen. Retained the approved composition, palette and type rather than dealing a new visual direction. The UI/UX search script failed because its installed `core` module is missing; bundled accessibility/native guidelines supplied the fallback. Browser DOM inspection scripts do not validate a native Flutter widget tree; Flutter layout, semantics, route tests and host image inspection were used instead.

## Changed files

- `lib/presentation/views/home/home_screen.dart`
- `lib/presentation/widgets/note_card.dart` (needed for compact metadata, semantic colors and redaction)
- `test/notes_landing_ux_01a_test.dart` (one focused new test file)
- `docs/design/UX_01A_NOTES_LANDING_REPORT.md`
- `docs/evidence/ux-01a/`: four synthetic host PNGs and the focused verification logs.

## Implemented improvements

1. Notes now has a compact NoteHaven app-bar title and a full-width, minimum 56dp search button in the scroll surface. The icon and visible label form a named semantic button. It opens the existing SearchScreen; search debounce, SQL, privacy filtering and content-type filters are unchanged. Landing itself has no text input or autofocus.
2. Replaced the Notes greeting panel with search. Pinned and Recent notes have semantic section headings, consistent 16dp phone/24dp larger-pane gutters, and one scroll surface. Empty sections are omitted. Each note appears once. Presentation groups pinned notes first and preserves the selected ViewModel order within both groups; the underlying sorted collection and preferences are unchanged.
3. Cards use semantic surfaces, outline colors and category tones. Pinned cards have a primary outline and pin icon. Removed decorative folder placeholders, resting card shadows and metadata blur. List titles have more room; grid category/date metadata wraps; attachment indicators retain bounded text and wrapping. Card heights remain content-driven.
4. Locked cards mount only a redacted lock placeholder, including when a caller supplies raw private fields. Private title, body, category, attachments, date and image are not mounted beneath a blur. Authorization and storage behavior are unchanged.
5. Enlarged text reduces grid columns; compact enlarged-text tabs scroll so labels remain usable. Existing direct capture, overflow actions, long press, image media and navigation routes remain available.
6. Feed transitions use 180ms and card state transitions 160ms. Reduced motion disables the affected animations. Outgoing AnimatedSwitcher feeds retain `HeroMode(enabled: false)` and are offstage, so their duplicate controls/semantics cannot participate in navigation. Existing note Hero/OpenContainer navigation is retained.

App colors still come from ThemeData. DynamicColorBuilder, the pine-teal fallback, dark mode and user personalization code were not modified. There is no application ARB/generated string catalog: the app has Material/Quill localization delegates and locale settings, while screen copy uses inline strings. New section labels follow that existing convention; an app-copy localization catalog remains a separate opportunity.

## Before/after evidence

These are **host widget renders with synthetic fixture data**, the pine-teal seed schemes and locally loaded SDK Roboto/Material Icons. They are not Android screenshots and include host debug/elevation artifacts. The fixture contains three notes (one pinned, one public recent, one locked), fixed public dates/categories, and a private attachment sentinel. It never reads the user's workspace database. Baseline images were rendered from starting HEAD's two production files; the refinement was restored byte-for-byte afterward. FLAG_SECURE was untouched.

| View | Before | After |
| --- | --- | --- |
| 393 × 852, light, 1× | [Before](../evidence/ux-01a/before-393-light.png) | [After](../evidence/ux-01a/after-393-light.png) |
| 320 × 568, dark, 2× | [Before](../evidence/ux-01a/before-320-dark-2x.png) | [After](../evidence/ux-01a/after-320-dark-2x.png) |

Visual inspection: at 320dp/2× the formerly truncated search label is fully readable, the large greeting is gone, and the first note starts approximately 170 logical pixels earlier. At 393dp the first card moves slightly down to make room for a meaningful section heading; the pinned card moves ahead of Recent. Both edges align. Category and date remain secondary to the title. At 2×, the brand title can ellipsize and later tabs require horizontal scrolling; the complete search label and all actions remain available. Large text naturally requires vertical scrolling. No vanity counts or unsupported category controls were introduced.

## Verification

| Check | Result / evidence |
| --- | --- |
| Five focused files, serial (`--concurrency=1`) | **30 passed**; `targeted-tests.log` |
| Existing responsive workspace tests, `--plain-name 'home fits'` | **4 passed**; `existing-responsive.log` |
| Final new landing tests with SDK fonts and after captures | **12 passed**; `after-render-and-matrix.log` |
| Starting-HEAD host renders | **2 passed**; `before-render.log` |
| `flutter analyze --no-pub` | **No issues found**; `analyze.log` |
| `git diff --check` | **PASS**, no output |

The five focused files were `notes_landing_ux_01a_test.dart`, `notehaven_home_ux_test.dart`, `notehaven_discovery_test.dart`, `phase5_search_test.dart` and `notehaven_navigation_resilience_test.dart`. The final focused new file also verifies actual long-press pinning, the search button's semantics, retained view preference and keyboard dismissal after Back.

Coverage includes 320dp (1.8×/2×), 360dp (2×), 393dp (1×), 568×320 landscape (2×), 800dp (2×), and 1280dp (2×), each in light/dark and grid/list with reduced motion. The pre-existing responsive cases add enlarged-text Home coverage. Assertions cover default Notes, selected sort order, unique partitioning, omitted empty Pinned, card metadata with five attachment types, private UI/semantics redaction, rapid grid/list switches immediately followed by Search and note navigation, Back, one-tap capture, existing drawer/rail behavior and absence of framework layout/Hero exceptions.

During development, harness failures were corrected: Google Fonts fetching was replaced with offline seed schemes/optional SDK fonts; semantics handles are disposed before test completion; layout scrolling avoids accidentally starting pull-to-refresh; fixture pin setup avoids competing repository reloads; preview navigation waits for real asynchronous loading before settling. No production workaround was added for these harness issues. All reported final checks passed.

## Limits and next cycle

- No emulator/device was attached (`adb devices` empty). DTD found no running debug process; hot reload returned no active app connection. Native Dynamic Color, TalkBack, IME and physical-device acceptance were not executed. Dark/light host rendering and preserved theme wiring are the evidence levels here.
- No full 287-test suite was run. The independent audit's CI finding remains open. No new DeepSeek Harness/ZCode independent review is claimed.
- Source changes to shared NoteCard also affect its existing consumers; focused home/discovery/navigation checks passed, but this cycle does not claim visual review of every consumer or every custom image/background and user color combination.
- Remaining UX-01B opportunities: define true category filtering with persisted category semantics; decide where its controls belong; establish localized app-copy resources; review wider-screen use of the existing secondary pane. Search's All/Notes/Tasks chips remain content-type filters.
- **Exact recommendation:** submit this local UX-01A commit and its evidence for independent review. After that review and separate user authorization, scope UX-01B's category discovery contract before implementation. Carry the existing CI/native audit conditions forward. UX-01B readiness: **YES for separately approved scoping**, not automatic execution.
- One focused local commit only. No push, merge, release, application-ID change or subsequent milestone.

## Acceptance checklist (host/source scope)

- [x] Search entry is obvious and opens the existing SearchScreen.
- [x] Pinned and Recent notes have clear hierarchy.
- [x] Grid/list and selected sort behavior are preserved within sections.
- [x] New Note remains a direct one-tap action.
- [x] Locked-note content is redacted in UI and semantics.
- [x] No overflow at 320dp or 2× text scaling in targeted checks.
- [x] Dynamic Color wiring is preserved; dark-theme host checks pass.
- [x] No duplicate Hero transitions or navigation regressions in targeted checks.
