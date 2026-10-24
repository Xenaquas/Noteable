# NoteHaven — Visual Difference & Bidirectional Design Reconciliation Report

**Document Version:** 1.0.0
**Audit Date:** October 23, 2026
**Auditor:** Antigravity (Principal Flutter UI Engineer)
**Baseline Flutter Commit:** `c18f6cb`
**Stitch Project Reference:** `projects/16546446983880634630`

---

## 1. Executive Summary

This report establishes the **bidirectional design reconciliation** between the revised Google Stitch design prototypes and the running Flutter Android application.

Rather than treating discrepancies as failures, each difference is analyzed and categorized into its precise technical provenance:
1. **Flutter Implementation Defect:** A defect in Flutter code where the UI fails to match an approved design specification.
2. **Stitch Design Specification Defect:** A defect in the Stitch prototype where the mockup misrepresents supported Android capabilities, accessibility standards, or the active database taxonomy.
3. **Intentional Android Adaptive Behavior:** Differences arising from native Android platform conventions (dynamic color, keyboard insets, gesture pill).
4. **Platform / Theme Variation:** Visual shifts caused by device-specific factors (wallpaper seed tinting, dark/light contrast ratios).

---

## 2. Bidirectional Difference Classification Register

| Screen / Component | Observed Difference | Stitch Representation | Flutter Running Reality | Provenance Classification | Action Taken / Resolution |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **SCREEN 01 (Notes Landing)** | **Category Taxonomy** | Earlier Concept B rendered `#tags` and categories like `Projects`, `Reading`, `Journal`. | NoteHaven database strictly supports `Personal`, `Work`, `Ideas`. | **Stitch Design Spec Defect** | **Corrected in Stitch:** Screen 01 and Screen 02 updated to restrict category chips strictly to `Personal`, `Work`, `Ideas`. |
| **SCREEN 01 & 03** | **Color Palette Tint** | Stitch mockups render static pine teal `#2D6A6A` on warm off-white `#FBFDF9`. | On Android 12+, `DynamicColorBuilder` harmonizes palette with user wallpaper (e.g. indigo `#40508F` on device capture). | **Intentional Android Adaptive Behavior** | **Documented & Preserved:** Android dynamic color is a core platform expectation. Static seed `#2D6A6A` serves as fallback when dynamic color is absent. |
| **SCREEN 03 (Note Editor)** | **Toolbar Positioning** | Previous exploratory diagrams proposed moving toolbar from top to bottom. | `_BottomToolbar` is already docked at the bottom above the keyboard. | **Stitch Design Spec Defect (Historical)** | **Reconciled:** Preserved the native Flutter bottom toolbar architecture and focused refinements on the modal bottom sheets. |
| **SCREEN 01 (NoteCard)** | **Compact Card Attachment Stacking** | Stitch mockups show generous horizontal space for tags and dates. | On small viewports ($\le 360\text{ dp}$) with $\ge 1.8\times$ text, horizontal rows overflowed. | **Flutter Implementation Defect** | **Corrected in Flutter:** Refactored `_AttachmentRow` in [note_card.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/widgets/note_card.dart) to a vertical `Column` layout with `Flexible` truncation. Verified in `test/responsive_routes_test.dart`. |
| **SCREEN 06 (Smart FAB)** | **Compact Viewport FAB Width** | Stitch renders Extended FAB with full text label `'New note'`. | On ultra-compact screens ($< 420\text{ dp}$) at $> 1.5\times$ text scale, text label caused horizontal overflow. | **Intentional Android Adaptive Behavior** | **Implemented in Flutter:** In [home_screen.dart:453](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L453), FAB conditionally renders as circular standard FAB on compact scaled screens. |
| **SCREEN 02 (Search)** | **Private Note Handling** | Standard design concepts typically display full text snippet results. | NoteHaven enforces strict redaction: locked notes show lock glyph and 'Unlock to view content' with zero body preview. | **Stitch Design Spec Alignment** | **Persisted in Stitch:** Screen 02 (`8d05da849d3340a99fca4e534b1c94cc`) explicitly models the redacted locked-note card format. |
| **SCREEN 07 (Drawer)** | **Drawer Item Links** | Earlier drawer mockups showed non-functional destinations (`History`, `Categories`, `Tags`). | Production app had dead links. | **Flutter Implementation Defect** | **Corrected in Flutter:** Connected drawer tabs to `_tabController`, removed dead History route, added functional 'Private notes' routing to `LockedNotesPage`. |

---

## 3. Screen-by-Screen Reconciliation Summary

### Screen 01: Notes Landing
- **Stitch:** `06c6215d6fa348b49505731283ee0be4`
- **Flutter:** [home_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart) (`_NotesPane`)
- **Status:** **RECONCILED (PASS)**. Notes is default landing tab (Index 1). Pinned notes render at top. One-tap FAB opens blank note editor.

### Screen 02: Search & Filtering
- **Stitch:** `8d05da849d3340a99fca4e534b1c94cc`
- **Flutter:** [search_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/search/search_screen.dart)
- **Status:** **RECONCILED (PASS)**. Inset search header, debounced queries, category filter chips (`Personal`, `Work`, `Ideas`), locked notes redacted.

### Screen 03: Note Editor
- **Stitch:** `36bd1b3cb1064e0ba82fa0896fc15945`
- **Flutter:** [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart)
- **Status:** **RECONCILED (PASS)**. Top bar has Back, Pin, Lock, More. Canvas has borderless title and rich Quill body. Docked bottom toolbar.

### Screen 04: Insert Bottom Sheet
- **Stitch:** `2d9d8c5f38b7474197f0a8b1a96de15e`
- **Flutter:** [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart#L595)
- **Status:** **RECONCILED (PARTIAL)**. Modal sheet offers verified attachment choices: `Files`, `Photo from gallery`, `Video from gallery`, and `Capture photo`. Audio voice memo recording is deferred for V1; non-actionable tile is explicitly marked unavailable (`onTap: null`). Checklist insertion block is deferred; Quill list formatting is used.

### Screen 05: Note Options Bottom Sheet
- **Stitch:** `896924b4c65249aeb8802c963f98fab6`
- **Flutter:** [note_editor_screen.dart](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/note_editor/note_editor_screen.dart#L1272)
- **Status:** **RECONCILED (PARTIAL)**. In-editor sheet provides Metadata, Save, Category selector (`Personal`, `Work`, `Ideas`), and Lock toggle. Contextual operations are partitioned by screen: Reminder is operational on `NotePreviewScreen`; Share/Export (PDF/ZIP) and Delete with Undo are operational on the Home note menu and Preview screen; in-editor Find and note duplication are deferred.

### Screen 06: Smart Creation FAB
- **Stitch:** `ef6af2a1e10040d4be37aa2e2e2c382f`
- **Flutter:** [home_screen.dart:453](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L453)
- **Status:** **RECONCILED (PASS)**. One-tap primary note creation, speed dial expansion for Text note, Task, and Schedule event (checklist creation chip omitted/deferred).

### Screen 07: Navigation Drawer
- **Stitch:** `5f1c44880b1c4646a9c17dbc0fa031ce`
- **Flutter:** [home_screen.dart:2939](file:///A:/Android%20Flutter/digital_memory/lib/presentation/views/home/home_screen.dart#L2939)
- **Status:** **RECONCILED (PASS)**. Reconstructed with verified destinations: Notes, All, Tasks, Schedule, Private notes, File Manager, Settings, About.

---
*End of Visual Difference & Bidirectional Design Reconciliation Report.*
