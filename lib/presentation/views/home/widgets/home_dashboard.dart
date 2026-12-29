import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/services/note_authorization.dart';
import '../../../../core/services/schedule_privacy.dart';
import '../../../../data/local/databases/app_drift_database.dart';
import '../../../../domain/entities/note_entity.dart';
import '../../../view_models/di.dart';
import '../../../view_models/home_vm.dart';
import '../../../view_models/tasks_vm.dart';
import '../../../widgets/quiet_journal_illustration.dart';
import '../../../widgets/smooth_refresh_indicator.dart';

/// Upcoming schedule events for today and tomorrow (local calendar days).
final homeTodaySchedulesProvider = FutureProvider.autoDispose<List<Schedule>>((
  ref,
) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final windowEnd = today.add(const Duration(days: 2));
  // Pad the UTC query window by +/-1 day so canonical UTC-midnight all-day
  // events are never dropped across positive/negative timezone offsets;
  // filterVisibleTodaySchedules enforces the exact local calendar window.
  return ref
      .read(scheduleRepoProvider)
      .betweenUtc(
        today.subtract(const Duration(days: 1)).toUtc(),
        windowEnd.add(const Duration(days: 1)).toUtc(),
      );
});

/// Filters events for the Home Today view:
/// - Fail-closed privacy: excludes any event linked to a note when notes are
///   still loading, failed to load, the linked note is missing/unresolved, or
///   the linked note is locked without an active read grant.
/// - Preserves unlinked events and events linked to confirmed unlocked notes.
/// - Preserves local calendar boundaries (today and tomorrow).
/// - Sorts all-day events first, then chronologically by start time.
List<Schedule> filterVisibleTodaySchedules(
  List<Schedule> schedules,
  List<NoteEntity> notes,
  NoteAuthorization authorization,
  DateTime now, {
  bool notesLoading = false,
  Object? notesError,
}) {
  final notesById = <int, NoteEntity>{
    for (final note in notes)
      if (note.id != null) note.id!: note,
  };
  final today = DateTime(now.year, now.month, now.day);
  final windowEnd = today.add(const Duration(days: 2));

  final visible = schedules.where((event) {
    if (!isScheduleVisible(
      event,
      notesById,
      authorization,
      notesLoading: notesLoading,
      notesError: notesError,
    )) {
      return false;
    }
    final startLocal = event.startAt.toLocal();
    final endLocal = event.endAt?.toLocal() ??
        (event.isAllDay
            ? DateTime(startLocal.year, startLocal.month, startLocal.day)
                .add(const Duration(days: 1))
            : startLocal);
    if (event.isAllDay) {
      final startDay = _allDayCalendarDate(event.startAt);
      final endDay = event.endAt != null
          ? _allDayCalendarDate(event.endAt!)
          : startDay.add(const Duration(days: 1));
      return endDay.isAfter(today) && startDay.isBefore(windowEnd);
    }
    return !endLocal.isBefore(today) && startLocal.isBefore(windowEnd);
  }).toList();

  visible.sort((a, b) {
    if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
    final byStart = a.startAt.compareTo(b.startAt);
    if (byStart != 0) return byStart;
    return a.id.compareTo(b.id);
  });
  return visible.take(4).toList();
}

/// Resolves the calendar date for an all-day schedule timestamp.
///
/// Canonical all-day events are persisted at exact UTC midnight
/// (`YYYY-MM-DDT00:00:00Z`) and must keep their calendar date across all
/// timezone offsets. Non-midnight timestamps fall back to local calendar date.
DateTime _allDayCalendarDate(DateTime value) {
  final utc = value.toUtc();
  if (utc.hour == 0 &&
      utc.minute == 0 &&
      utc.second == 0 &&
      utc.millisecond == 0 &&
      utc.microsecond == 0) {
    return DateTime(utc.year, utc.month, utc.day);
  }
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Filters and orders tasks for the Home Focus Today section using exact local
/// calendar-day boundaries without mutating any task record:
/// - Active tasks due today or overdue come first (earliest due, then priority).
/// - Completed tasks due today follow so users retain completion context.
List<Task> filterFocusTodayTasks(List<Task> tasks, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));

  bool dueToday(Task task) {
    final due = task.dueAt?.toLocal();
    if (due == null) return false;
    return !due.isBefore(today) && due.isBefore(tomorrow);
  }

  bool overdue(Task task) {
    final due = task.dueAt?.toLocal();
    return due != null && due.isBefore(today) && !task.isCompleted;
  }

  int compareDue(Task a, Task b) {
    final aDue = a.dueAt?.toLocal();
    final bDue = b.dueAt?.toLocal();
    if (aDue == null && bDue == null) return 0;
    if (aDue == null) return 1;
    if (bDue == null) return -1;
    final due = aDue.compareTo(bDue);
    if (due != 0) return due;
    final byPriority = a.priority.compareTo(b.priority);
    if (byPriority != 0) return byPriority;
    return a.id.compareTo(b.id);
  }

  final active =
      tasks
          .where(
            (task) => !task.isCompleted && (dueToday(task) || overdue(task)),
          )
          .toList()
        ..sort(compareDue);
  final completed =
      tasks.where((task) => task.isCompleted && dueToday(task)).toList()
        ..sort(compareDue);

  return [...active, ...completed].take(5).toList();
}

/// Home / All dashboard.
///
/// Composed from the app's live notes and task providers only. The greeting
/// and date are derived from the device's local clock; Focus Today is derived
/// from tasks due today (or overdue) in the local time zone, never from sample
/// data.
class HomeDashboard extends ConsumerWidget {
  const HomeDashboard({
    super.key,
    required this.onOpenNote,
    required this.onOpenTaskEditor,
    required this.onShowNotes,
    required this.onShowTasks,
    this.onShowSchedule,
    required this.onCreateNote,
    required this.onCreateTask,
    this.onCreateEvent,
    required this.onOpenAttachments,
    required this.onOpenVault,
    required this.onRefresh,
  });

  final void Function(NoteEntity note) onOpenNote;
  final Future<void> Function({Task? task}) onOpenTaskEditor;
  final VoidCallback onShowNotes;
  final VoidCallback onShowTasks;
  final VoidCallback? onShowSchedule;
  final VoidCallback onCreateNote;
  final VoidCallback onCreateTask;
  final VoidCallback? onCreateEvent;
  final VoidCallback onOpenAttachments;
  final VoidCallback onOpenVault;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesVm = ref.watch(homeVmProvider);
    final tasksVm = ref.watch(tasksVmProvider);
    final now = DateTime.now();
    final recentNotes = _recentNotes(notesVm.notes);
    final focusTasks = filterFocusTodayTasks(tasksVm.allTasks, now);
    final auth = ref.watch(noteAuthorizationProvider);
    final todaySchedulesAsync = ref.watch(homeTodaySchedulesProvider);
    final publicNoteCount = notesVm.notes.where((note) => !note.isLocked).length;
    final attachmentCount = notesVm.notes
        .where((note) => !note.isLocked)
        .fold<int>(
          0,
          (total, note) => total + notesVm.attachmentsFor(note.id).length,
        );

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final vaultUnlocked = auth.vaultGranted;
        final lockedCount = vaultUnlocked
            ? notesVm.notes.where((note) => note.isLocked).length
            : 0;

        return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18.5;
        final twoColumn = width >= 900 && !largeText;
        final gutter = width >= 720 ? 24.0 : 16.0;

        final recentSection = _RecentNotesSection(
          notes: recentNotes,
          isLoading: notesVm.isLoading,
          error: notesVm.error,
          onOpenNote: onOpenNote,
          onSeeAll: onShowNotes,
          onCreateNote: onCreateNote,
          onRetry: () => ref.read(homeVmProvider).loadNotes(),
        );

        final focusSection = _FocusTodaySection(
          tasks: focusTasks,
          now: now,
          isLoading: tasksVm.isLoading,
          error: tasksVm.error,
          onOpenTask: (task) => onOpenTaskEditor(task: task),
          onAddTask: onCreateTask,
          onSeeAll: onShowTasks,
          onRetry: () => ref.read(tasksVmProvider).loadSafely(),
          onToggle: (task) => _toggleTask(context, ref, task),
        );

        final upcomingSection = _UpcomingScheduleSection(
          schedulesAsync: todaySchedulesAsync,
          notes: notesVm.notes,
          notesLoading: notesVm.isLoading,
          notesError: notesVm.error,
          authorization: auth,
          now: now,
          onSeeAll: onShowSchedule,
          onCreateEvent: onCreateEvent,
          onRetry: () => ref.invalidate(homeTodaySchedulesProvider),
        );

        final quickAccess = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SectionHeader(title: 'Quick Access'),
            _QuickAccessSection(
              publicNoteCount: publicNoteCount,
              attachmentCount: attachmentCount,
              lockedCount: lockedCount,
              vaultUnlocked: vaultUnlocked,
              onShowNotes: onShowNotes,
              onOpenAttachments: onOpenAttachments,
              onOpenVault: onOpenVault,
            ),
          ],
        );

        final greeting = _GreetingHeader(now: now);

        final body = twoColumn
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  greeting,
                  const SizedBox(height: AppSpacing.xxl),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: recentSection),
                      const SizedBox(width: AppSpacing.xxl),
                      Expanded(flex: 2, child: focusSection),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  upcomingSection,
                  const SizedBox(height: AppSpacing.xxl),
                  quickAccess,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  greeting,
                  const SizedBox(height: AppSpacing.xxl),
                  recentSection,
                  const SizedBox(height: AppSpacing.xxl),
                  focusSection,
                  const SizedBox(height: AppSpacing.xxl),
                  upcomingSection,
                  const SizedBox(height: AppSpacing.xxl),
                  quickAccess,
                ],
              );

        return SmoothRefreshIndicator(
          onRefresh: onRefresh,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              gutter,
              12,
              gutter,
              math.max(
                104.0,
                AppShellInsets.floatingActionContentClearance(context) + 20.0,
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: body,
              ),
            ),
          ),
        );
      },
    );
      },
    );
  }

  Future<void> _toggleTask(
    BuildContext context,
    WidgetRef ref,
    Task task,
  ) async {
    HapticFeedback.lightImpact();
    final wasCompleted = task.isCompleted;
    final ok = await ref.read(tasksVmProvider).toggleCompleteSafe(task);
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not update task. Please try again.'),
          behavior: SnackBarBehavior.floating,
          margin: AppShellInsets.floatingActionSnackBarMargin(context),
        ),
        snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(wasCompleted ? 'Task marked pending' : 'Task completed'),
        behavior: SnackBarBehavior.floating,
        margin: AppShellInsets.floatingActionSnackBarMargin(context),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            ref.read(tasksVmProvider).setComplete(task.id, wasCompleted);
          },
        ),
      ),
      snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
    );
  }

  List<NoteEntity> _recentNotes(List<NoteEntity> notes) {
    final sorted = [...notes]
      ..sort((a, b) {
        final aDate = a.updatedAt.isAfter(a.createdAt)
            ? a.updatedAt
            : a.createdAt;
        final bDate = b.updatedAt.isAfter(b.createdAt)
            ? b.updatedAt
            : b.createdAt;
        return bDate.compareTo(aDate);
      });
    return sorted.take(4).toList();
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final dateLabel = '${localizations.formatMediumDate(now)}, ${now.year}';
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final showArtwork = textScale <= 1.4;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _greeting(now.hour),
                    style: textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  dateLabel,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
          if (showArtwork)
            const Padding(
              padding: EdgeInsets.only(bottom: 2),
              child: _SereneLandscapeArtwork(),
            ),
        ],
      ),
    );
  }

  String _greeting(int hour) {
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 17) return 'Good afternoon';
    if (hour >= 17 && hour < 22) return 'Good evening';
    return 'Good night';
  }
}

/// Calm, restrained botanical landscape artwork matching the NoteHaven blueprint.
class _SereneLandscapeArtwork extends StatelessWidget {
  const _SereneLandscapeArtwork();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(116, 48),
        painter: _SereneLandscapePainter(
          hillFarColor: colors.primaryContainer.withValues(alpha: 0.45),
          hillNearColor: colors.primary.withValues(alpha: 0.28),
          treeColor: colors.primary.withValues(alpha: 0.55),
          sunColor: const Color(0xFFF3C27A).withValues(alpha: 0.65),
        ),
      ),
    );
  }
}

class _SereneLandscapePainter extends CustomPainter {
  const _SereneLandscapePainter({
    required this.hillFarColor,
    required this.hillNearColor,
    required this.treeColor,
    required this.sunColor,
  });

  final Color hillFarColor;
  final Color hillNearColor;
  final Color treeColor;
  final Color sunColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Gentle warm sun rising behind distant hill
    final sunPaint =
        Paint()
          ..color = sunColor
          ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.42, size.height * 0.44),
      10,
      sunPaint,
    );

    // Distant soft hill (curved path)
    final farHillPaint =
        Paint()
          ..color = hillFarColor
          ..style = PaintingStyle.fill;
    final farPath =
        Path()
          ..moveTo(0, size.height * 0.75)
          ..quadraticBezierTo(
            size.width * 0.35,
            size.height * 0.32,
            size.width * 0.72,
            size.height * 0.68,
          )
          ..quadraticBezierTo(
            size.width * 0.88,
            size.height * 0.82,
            size.width,
            size.height * 0.78,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(farPath, farHillPaint);

    // Near gentle hill
    final nearHillPaint =
        Paint()
          ..color = hillNearColor
          ..style = PaintingStyle.fill;
    final nearPath =
        Path()
          ..moveTo(size.width * 0.15, size.height)
          ..quadraticBezierTo(
            size.width * 0.55,
            size.height * 0.58,
            size.width * 0.85,
            size.height * 0.72,
          )
          ..quadraticBezierTo(
            size.width * 0.94,
            size.height * 0.76,
            size.width,
            size.height * 0.70,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(size.width * 0.15, size.height)
          ..close();
    canvas.drawPath(nearPath, nearHillPaint);

    // Pine trees on the near ridge (stylized soft triangles)
    final treePaint =
        Paint()
          ..color = treeColor
          ..style = PaintingStyle.fill;
    void drawTree(double cx, double baseY, double h, double w) {
      final p =
          Path()
            ..moveTo(cx, baseY - h)
            ..lineTo(cx - w / 2, baseY)
            ..lineTo(cx + w / 2, baseY)
            ..close();
      canvas.drawPath(p, treePaint);
    }

    drawTree(size.width * 0.74, size.height * 0.75, 13, 7);
    drawTree(size.width * 0.81, size.height * 0.78, 17, 8);
    drawTree(size.width * 0.88, size.height * 0.77, 11, 6);
  }

  @override
  bool shouldRepaint(covariant _SereneLandscapePainter oldDelegate) {
    return oldDelegate.hillFarColor != hillFarColor ||
        oldDelegate.hillNearColor != hillNearColor ||
        oldDelegate.treeColor != treeColor ||
        oldDelegate.sunColor != sunColor;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _RecentNotesSection extends StatelessWidget {
  const _RecentNotesSection({
    required this.notes,
    required this.isLoading,
    required this.error,
    required this.onOpenNote,
    required this.onSeeAll,
    required this.onCreateNote,
    required this.onRetry,
  });

  final List<NoteEntity> notes;
  final bool isLoading;
  final Object? error;
  final ValueChanged<NoteEntity> onOpenNote;
  final VoidCallback onSeeAll;
  final VoidCallback onCreateNote;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final showSkeleton = isLoading && notes.isEmpty;

    Widget content;
    if (showSkeleton) {
      content = const _RecentNotesSkeleton();
    } else if (error != null && notes.isEmpty) {
      content = _InlineError(
        message: 'Notes could not be loaded.',
        onRetry: onRetry,
      );
    } else if (notes.isEmpty) {
      content = _RecentNotesEmpty(onCreateNote: onCreateNote);
    } else {
      content = _RecentNotesGrid(notes: notes, onOpenNote: onOpenNote);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Recent Notes',
          actionLabel: notes.isEmpty ? null : 'See all',
          onAction: notes.isEmpty ? null : onSeeAll,
        ),
        content,
      ],
    );
  }
}

class _RecentNotesGrid extends StatelessWidget {
  const _RecentNotesGrid({required this.notes, required this.onOpenNote});

  final List<NoteEntity> notes;
  final ValueChanged<NoteEntity> onOpenNote;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18.5;
        final wide = constraints.maxWidth >= 900;
        final columns = notes.length == 1
            ? 1
            : largeText
            ? 1
            : constraints.maxWidth >= 520
            ? 2
            : constraints.maxWidth >= 340
            ? 2
            : 1;

        if (columns == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < notes.length; i++) ...[
                _RecentNoteCard(
                  note: notes[i],
                  onTap: () => onOpenNote(notes[i]),
                ),
                if (i != notes.length - 1) const SizedBox(height: 10),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < notes.length; i += columns) {
          final rowNotes = notes.skip(i).take(columns).toList();
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: 10),
                    Expanded(
                      child: j < rowNotes.length
                          ? _RecentNoteCard(
                              note: rowNotes[j],
                              onTap: () => onOpenNote(rowNotes[j]),
                              compact: !wide,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
          if (i + columns < notes.length) {
            rows.add(const SizedBox(height: 10));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _RecentNoteCard extends StatelessWidget {
  const _RecentNoteCard({
    required this.note,
    required this.onTap,
    this.compact = false,
  });

  final NoteEntity note;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final locked = note.isLocked;
    final title = locked
        ? 'Locked note'
        : note.title.trim().isEmpty
        ? 'Untitled note'
        : note.title.trim();
    final body = locked
        ? 'Tap to authenticate and read.'
        : note.contentPlain.trim().isEmpty
        ? 'Start writing your next thought.'
        : note.contentPlain.trim().replaceAll(RegExp(r'\s+'), ' ');
    final date = locked ? null : _formatDate(context, note.updatedAt);

    return Semantics(
      button: true,
      label: locked
          ? 'Locked note. Tap to authenticate.'
          : 'Note $title. ${date ?? ''}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadii.lgRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.lgRadius,
          child: Container(
            padding: EdgeInsets.all(compact ? 12 : 14),
            decoration: BoxDecoration(
              borderRadius: AppRadii.lgRadius,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: AppRadii.smRadius,
                      ),
                      child: Icon(
                        locked
                            ? Icons.lock_outline
                            : (note.category.toLowerCase().contains('reading') ||
                               note.category.toLowerCase().contains('book') ||
                               note.title.toLowerCase().contains('reading'))
                            ? Icons.menu_book_outlined
                            : Icons.sticky_note_2_outlined,
                        size: 17,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  date ?? 'Private',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatDate(BuildContext context, DateTime value) {
    final local = value.toLocal();
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatMediumDate(local)}, ${local.year}';
  }
}

class _RecentNotesEmpty extends StatelessWidget {
  const _RecentNotesEmpty({required this.onCreateNote});

  final VoidCallback onCreateNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_stories_outlined,
              color: colors.onPrimaryContainer,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No notes yet',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Capture the first thought and it will appear here.',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onCreateNote,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Create your first note'),
          ),
        ],
      ),
    );
  }
}

class _RecentNotesSkeleton extends StatelessWidget {
  const _RecentNotesSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 142,
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: AppRadii.lgRadius,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FocusTodaySection extends StatelessWidget {
  const _FocusTodaySection({
    required this.tasks,
    required this.now,
    required this.isLoading,
    required this.error,
    required this.onOpenTask,
    required this.onAddTask,
    required this.onSeeAll,
    required this.onRetry,
    required this.onToggle,
  });

  final List<Task> tasks;
  final DateTime now;
  final bool isLoading;
  final Object? error;
  final ValueChanged<Task> onOpenTask;
  final VoidCallback onAddTask;
  final VoidCallback onSeeAll;
  final VoidCallback onRetry;
  final ValueChanged<Task> onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Focus Today',
          actionLabel: tasks.isEmpty ? null : 'All tasks',
          onAction: tasks.isEmpty ? null : onSeeAll,
        ),
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: isLoading && tasks.isEmpty
              ? const _FocusSkeleton()
              : error != null && tasks.isEmpty
              ? _InlineError(
                  message: 'Tasks could not be loaded.',
                  onRetry: onRetry,
                )
              : tasks.isEmpty
              ? _FocusEmpty(onAddTask: onAddTask)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < tasks.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 16,
                          endIndent: 16,
                          color: colors.outlineVariant.withValues(alpha: 0.35),
                        ),
                      _FocusTaskRow(
                        task: tasks[i],
                        now: now,
                        onOpen: () => onOpenTask(tasks[i]),
                        onToggle: () => onToggle(tasks[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _FocusTaskRow extends StatelessWidget {
  const _FocusTaskRow({
    required this.task,
    required this.now,
    required this.onOpen,
    required this.onToggle,
  });

  final Task task;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final due = task.dueAt?.toLocal();
    final dueLabel = _dueLabel(context, due, task.isCompleted);
    final overdue =
        due != null &&
        !task.isCompleted &&
        due.isBefore(now.subtract(const Duration(minutes: 1)));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Semantics(
                key: ValueKey('focus-toggle-${task.id}'),
                button: true,
                checked: task.isCompleted,
                label: task.isCompleted
                    ? 'Mark ${task.title} incomplete'
                    : 'Mark ${task.title} complete',
                onTap: onToggle,
                excludeSemantics: true,
                child: InkResponse(
                  onTap: onToggle,
                  radius: 24,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: task.isCompleted
                              ? colors.primary
                              : Colors.transparent,
                          border: Border.all(
                            color: task.isCompleted
                                ? colors.primary
                                : colors.outline,
                            width: 1.8,
                          ),
                        ),
                        child: task.isCompleted
                            ? Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: colors.onPrimary,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      task.title.trim().isEmpty ? 'Untitled task' : task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: task.isCompleted
                            ? colors.onSurfaceVariant
                            : colors.onSurface,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: overdue
                              ? colors.error
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            dueLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: overdue
                                  ? colors.error
                                  : colors.onSurfaceVariant,
                              fontWeight: overdue
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (task.priority == kPriorityHigh) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'High',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.onErrorContainer,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _dueLabel(BuildContext context, DateTime? due, bool completed) {
    if (completed) return 'Completed';
    if (due == null) return 'No date';
    final today = DateTime(now.year, now.month, now.day);
    final dueDate = DateTime(due.year, due.month, due.day);
    final time = TimeOfDay.fromDateTime(due).format(context);
    if (dueDate == today) return 'Due today, $time';
    if (dueDate.isBefore(today)) {
      final localizations = MaterialLocalizations.of(context);
      return 'Overdue · ${localizations.formatMediumDate(due)}, $time';
    }
    return '${MaterialLocalizations.of(context).formatMediumDate(due)}, $time';
  }
}

class _FocusEmpty extends StatelessWidget {
  const _FocusEmpty({required this.onAddTask});

  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.bolt_rounded, color: colors.primary, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No focus tasks',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tasks due today or overdue appear here.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: onAddTask,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    foregroundColor: colors.primary,
                  ),
                  child: const Text(
                    'Add task',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusSkeleton extends StatelessWidget {
  const _FocusSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 12,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 10,
                        width: 120,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _QuickAccessSection extends StatelessWidget {
  const _QuickAccessSection({
    required this.publicNoteCount,
    required this.attachmentCount,
    required this.lockedCount,
    required this.vaultUnlocked,
    required this.onShowNotes,
    required this.onOpenAttachments,
    required this.onOpenVault,
  });

  final int publicNoteCount;
  final int attachmentCount;
  final int lockedCount;
  final bool vaultUnlocked;
  final VoidCallback onShowNotes;
  final VoidCallback onOpenAttachments;
  final VoidCallback onOpenVault;

  @override
  Widget build(BuildContext context) {
    final notesCard = _QuickAccessTile(
      key: const ValueKey('bento-notes'),
      title: 'Notes',
      subtitle: publicNoteCount == 1 ? '1 note' : '$publicNoteCount notes',
      icon: Icons.sticky_note_2_outlined,
      onTap: onShowNotes,
    );
    final vaultCard = _QuickAccessTile(
      key: const ValueKey('bento-locked-vault'),
      title: 'Locked Vault',
      subtitle: !vaultUnlocked
          ? 'Authenticate to open'
          : lockedCount == 0
          ? 'No locked notes'
          : '$lockedCount locked ${lockedCount == 1 ? 'note' : 'notes'}',
      icon: !vaultUnlocked || lockedCount == 0
          ? Icons.lock_outline_rounded
          : Icons.lock_rounded,
      onTap: onOpenVault,
    );
    final mediaCard = _QuickAccessTile(
      key: const ValueKey('bento-media-files'),
      title: 'Media Files',
      subtitle: attachmentCount == 1 ? '1 file' : '$attachmentCount files',
      icon: Icons.folder_open_outlined,
      onTap: onOpenAttachments,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18.5;
        if (constraints.maxWidth >= 520 && !largeText) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: notesCard),
                const SizedBox(width: 10),
                Expanded(child: vaultCard),
                const SizedBox(width: 10),
                Expanded(child: mediaCard),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            notesCard,
            const SizedBox(height: 8),
            vaultCard,
            const SizedBox(height: 8),
            mediaCard,
          ],
        );
      },
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: AppRadii.mdRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: AppRadii.mdRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: AppRadii.smRadius,
                ),
                child: Icon(icon, size: 18, color: colors.onPrimaryContainer),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.45),
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: colors.error.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurface),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _UpcomingScheduleSection extends StatelessWidget {
  const _UpcomingScheduleSection({
    required this.schedulesAsync,
    required this.notes,
    required this.notesLoading,
    required this.notesError,
    required this.authorization,
    required this.now,
    required this.onSeeAll,
    this.onCreateEvent,
    required this.onRetry,
  });

  final AsyncValue<List<Schedule>> schedulesAsync;
  final List<NoteEntity> notes;
  final bool notesLoading;
  final Object? notesError;
  final NoteAuthorization authorization;
  final DateTime now;
  final VoidCallback? onSeeAll;
  final VoidCallback? onCreateEvent;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = schedulesAsync.whenData(
      (list) => filterVisibleTodaySchedules(
        list,
        notes,
        authorization,
        now,
        notesLoading: notesLoading,
        notesError: notesError,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Upcoming Schedule',
          actionLabel: onSeeAll != null ? 'All events' : null,
          onAction: onSeeAll,
        ),
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: items.when(
            loading: () => const _UpcomingScheduleSkeleton(),
            error: (_, _) => _InlineError(
              message: 'Schedule could not be loaded.',
              onRetry: onRetry,
            ),
            data: (events) => events.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const QuietJournalIllustration(
                          asset: QuietJournalAsset.emptySchedule,
                          size: 64,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'No events scheduled for today or tomorrow.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                              if (onCreateEvent != null) ...[
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: onCreateEvent,
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    foregroundColor: colors.primary,
                                  ),
                                  child: const Text(
                                    'Add event',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < events.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            indent: 16,
                            endIndent: 16,
                            color: colors.outlineVariant.withValues(alpha: 0.35),
                          ),
                        _UpcomingScheduleRow(
                          event: events[i],
                          now: now,
                          onTap: onSeeAll,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _UpcomingScheduleRow extends StatelessWidget {
  const _UpcomingScheduleRow({
    required this.event,
    required this.now,
    required this.onTap,
  });

  final Schedule event;
  final DateTime now;
  final VoidCallback? onTap;

  String _timeLabel(BuildContext context) {
    final startLocal = event.startAt.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final startDay = event.isAllDay
        ? _allDayCalendarDate(event.startAt)
        : DateTime(startLocal.year, startLocal.month, startLocal.day);
    final dayPrefix = startDay == tomorrow
        ? 'Tomorrow · '
        : startDay.isBefore(today)
            ? 'Ongoing · '
            : '';
    if (event.isAllDay) return '${dayPrefix}All day';
    return '$dayPrefix${TimeOfDay.fromDateTime(startLocal).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final timeLabel = _timeLabel(context);
    final title = event.title.trim().isEmpty ? 'Untitled event' : event.title;
    return Semantics(
      button: onTap != null,
      label: '$title, $timeLabel',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  event.isAllDay
                      ? Icons.calendar_today_outlined
                      : Icons.schedule_rounded,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeLabel,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpcomingScheduleSkeleton extends StatelessWidget {
  const _UpcomingScheduleSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading upcoming schedule',
      excludeSemantics: true,
      child: Column(
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 12,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 10,
                          width: 96,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
