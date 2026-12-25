# Phase 05A — Slice (a): Home/Today Capture Loop & Local-Date Boundaries

**Base RC Candidate:** `integration/nh-rc-combined-2026-12-25` @ `97f90acb76b211cea720b36b380edd807cc729e4 (ported from original frozen commit on 4e8bfa0)`  
**Feature Branch:** `integration/nh-phase06r-consolidated-2026-12-25` (orig: `feat/nh-phase05a-home-today` @ `fef234d`)  
**Release Gate Status:** **NO-GO** (host verification passes; Antigravity runtime/CI + Phase 04A/04B native gates + owner preview acceptance remain required).

---

## 1. Selected Slice & Measurable Use Case

- **Slice:** **(a) Home/Today + consistent contextual create & local-date boundaries** (preserving Quiet Journal typography/tokens, existing navigation, existing `Focus Today` and `Upcoming Schedule` sections, and fail-closed locked-note privacy).
- **Existing Component Paths Modified:**
  - `lib/presentation/views/home/widgets/home_dashboard.dart`
  - `lib/presentation/views/home/home_screen.dart`

## 2. Demonstrated Gaps Fixed (Zero Cosmetic Churn)

1. **Stale Home `Upcoming Schedule` after contextual event creation:** `HomeScreen._createSchedule()` incremented `_scheduleRevision` for `ScheduleTab` but never invalidated `homeTodaySchedulesProvider`. Added `ref.invalidate(homeTodaySchedulesProvider)` immediately after `upsertSchedule`.
2. **All-day UTC-midnight timezone boundary bug:** Canonical all-day events stored at `DateTime.utc(Y, M, D)` shifted to the previous local day in negative UTC offsets when `.toLocal()` was applied directly, and could fall outside `betweenUtc(today.toUtc(), windowEnd.toUtc())`. Added `_allDayCalendarDate()` (preserving exact UTC-midnight calendar dates while staying compatible with local-converted timestamps) and padded `homeTodaySchedulesProvider`'s DB query window by `±1 day` while `filterVisibleTodaySchedules` enforces exact local calendar boundaries.
3. **Midnight rollover / resume staleness:** `HomeScreen.didChangeAppLifecycleState(resumed)` previously refreshed only notes. It now also refreshes `tasksVmProvider.loadSafely()` and invalidates `homeTodaySchedulesProvider`.
4. **Consistent contextual create & honest copy:** Added optional `onCreateEvent` to `HomeDashboard` (wired from `_AllPane` -> `_createSchedule`) so empty `Upcoming Schedule` provides a direct `'Add event'` CTA alongside `'Create your first note'` and `'Add task'`. Updated `_FocusEmpty` subtitle from misleading `'Add a high-priority task.'` to `'Tasks due today or overdue appear here.'`.
5. **Accessibility & parity:** Raised Home empty/retry CTAs (`Create your first note`, `Add task`, `Add event`, `Retry`) to full `48x48dp` minimum touch targets, replaced raw `'Loading schedule…'` text with `_UpcomingScheduleSkeleton` + `Semantics(label: 'Loading upcoming schedule')`, added unified `Semantics` label on `_UpcomingScheduleRow`, and passed consistent `now` into `_FocusTaskRow`.

## 3. Invariants Preserved

- Zero duplicate `Focus Today` or `Upcoming Schedule` widgets; zero schema or dependency changes.
- Locked, missing, loading, or errored note-linked schedules remain hidden fail-closed.
- `Focus Today` never silently reschedules, completes, or deletes tasks.
