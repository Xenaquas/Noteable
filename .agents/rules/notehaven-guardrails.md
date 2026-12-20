---
trigger: always_on
description: Permanent architectural, privacy, UI layout, and verification guardrails for NoteHaven (xenaquas/noteable), reconciled with Template 03A-R scoped FLAG_SECURE policy.
---

# NoteHaven Project Guardrails (`xenaquas/noteable`)

## 1. Exact Directory Structure

- Views live strictly under `lib/presentation/views/` (`home/`, `note_editor/`, `note_preview/`, `tasks/`, `schedule/`, `search/`, `settings/`, `attachments/`, `about/`).
- ViewModels live under `lib/presentation/view_models/`.
- Reusable widgets live under `lib/presentation/widgets/`.
- Active theme lives strictly in `lib/core/themes/app_theme.dart` (never `lib/core/theme/` or `lib/features/`).

## 2. Non-Negotiable Privacy & Security Invariants

- Never weaken or bypass `lib/core/services/note_authorization.dart`, `lock_service.dart`, `pin_store.dart`, `auth_service.dart`, or `lib/presentation/widgets/privacy_host.dart`.
- Enforce fail-closed `FLAG_SECURE` capture protection in `android/app/src/main/kotlin/com/example/digital_memory/MainActivity.kt` for all private/authenticated/PIN/biometric/recovery routes, transitions, and recent-app snapshots (scoped `FLAG_SECURE` when proven fail-closed, or global `FLAG_SECURE` fallback).
- Keep `.github/workflows/flutter-privacy.yml` passing at all times.
- Locked notes and their attachments must remain redacted via `ExcludeSemantics` and hidden from unauthenticated `SearchScreen`, `AttachmentsScreen`, `HomeDashboard`, and `_openVault` queries (including hiding `lockedCount` and empty/nonempty vault state before auth).

## 3. UI Layout & Scroll Clearance Rules

- Every scrollable tab view in `home_screen.dart`, `tasks_screen.dart`, and `schedule_tab.dart` MUST include at least `bottom: 104.0` padding so floating action buttons never overlap content.
- Never stack two formatting toolbars simultaneously in `note_editor_screen.dart`.
- All icon buttons, checkboxes, and filter chips must maintain >= 48x48dp touch targets and pass `flutter-build-responsive-layout` checks at 1.8x and 2.0x text scaling across 320x568 through 1280x800 viewports.

## 4. Verification Gate

- Always use the Dart & Flutter MCP (`dart mcp-server`) to run `flutter analyze --no-pub` (0 diagnostics) and `flutter test` before marking any task complete.
