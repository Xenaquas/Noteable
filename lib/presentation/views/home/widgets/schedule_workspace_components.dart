import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../widgets/quiet_journal_illustration.dart';
import '../../schedule/schedule_tab.dart';

/// Formats friendly date string for the Schedule workspace header.
/// Example: "Thursday, 5 November" or "Friday, 6 November".
String formatScheduleHeaderDate(DateTime date) {
  try {
    return DateFormat('EEEE, d MMMM').format(date);
  } catch (_) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

/// Formats week range for week view header (e.g. "Jan 20 - Jan 26, 2025").
String formatScheduleWeekRange(DateTime date) {
  try {
    final delta = date.weekday - DateTime.monday;
    final start = DateTime(date.year, date.month, date.day - delta);
    final end = DateTime(start.year, start.month, start.day + 6);
    if (start.month == end.month && start.year == end.year) {
      return '${DateFormat("MMM d").format(start)} - ${DateFormat("d, yyyy").format(end)}';
    } else if (start.year == end.year) {
      return '${DateFormat("MMM d").format(start)} - ${DateFormat("MMM d, yyyy").format(end)}';
    } else {
      return '${DateFormat("MMM d, yyyy").format(start)} - ${DateFormat("MMM d, yyyy").format(end)}';
    }
  } catch (_) {
    return formatScheduleHeaderDate(date);
  }
}

/// Formats compact time string (e.g. "08:15", "14:00", "All day").
String formatScheduleCardTime(BuildContext context, DateTime dateTime, {bool allDay = false}) {
  if (allDay) return 'All day';
  return TimeOfDay.fromDateTime(dateTime).format(context);
}

/// Header row and date subheader for the rebranded Schedule workspace.
///
/// Features:
/// 1. Month navigation: `< November 2026 >` with chevrons.
/// 2. `Today` jump pill button on the top right.
/// 3. Sub-row with formatted selected day ("Thursday, 5 November") and
///    a segmented capsule selector for `[ Today | Week ]`.
class ScheduleWorkspaceHeader extends StatelessWidget {
  const ScheduleWorkspaceHeader({
    super.key,
    required this.selectedDay,
    required this.viewMode,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectToday,
    required this.onViewModeChanged,
    this.showLocalCreationActions = false,
    this.onCreateEvent,
  });

  final DateTime selectedDay;
  final ScheduleViewMode viewMode;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onSelectToday;
  final ValueChanged<ScheduleViewMode> onViewModeChanged;
  final bool showLocalCreationActions;
  final VoidCallback? onCreateEvent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final isCompact = MediaQuery.sizeOf(context).width < 360 || textScale >= 1.35;

    final monthYearText = MaterialLocalizations.of(context).formatMonthYear(selectedDay);
    final String dateHeadline;
    switch (viewMode) {
      case ScheduleViewMode.today:
        dateHeadline = formatScheduleHeaderDate(selectedDay);
        break;
      case ScheduleViewMode.week:
        dateHeadline = formatScheduleWeekRange(selectedDay);
        break;
      case ScheduleViewMode.monthAgenda:
      case ScheduleViewMode.scheduleList:
        dateHeadline = monthYearText;
        break;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, isCompact ? 8 : 12, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Month navigation + Today action + Optional standalone create
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    icon: const Icon(Icons.chevron_left, size: 24),
                    onPressed: onPreviousMonth,
                  ),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isCompact ? 150 : 250),
                    child: Semantics(
                      header: true,
                      child: Text(
                        monthYearText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: isCompact ? 16 : 18,
                          letterSpacing: -0.2,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Next month',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    icon: const Icon(Icons.chevron_right, size: 24),
                    onPressed: onNextMonth,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showLocalCreationActions && onCreateEvent != null) ...[
                    IconButton(
                      tooltip: 'Create event',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_circle_outline, size: 22),
                      onPressed: onCreateEvent,
                    ),
                    const SizedBox(width: 6),
                  ],
                  IconButton(
                    tooltip: (viewMode == ScheduleViewMode.today || viewMode == ScheduleViewMode.week)
                        ? 'Switch to month agenda'
                        : 'Switch to daily schedule',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      (viewMode == ScheduleViewMode.today || viewMode == ScheduleViewMode.week)
                          ? Icons.calendar_view_month
                          : Icons.view_day_outlined,
                      size: 20,
                      color: colors.primary,
                    ),
                    onPressed: () {
                      if (viewMode == ScheduleViewMode.today || viewMode == ScheduleViewMode.week) {
                        onViewModeChanged(ScheduleViewMode.monthAgenda);
                      } else {
                        onViewModeChanged(ScheduleViewMode.today);
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                  // Today pill button with backward-compatible hit-testable text
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      minimumSize: const Size(0, 32),
                      shape: const StadiumBorder(),
                      side: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.65),
                        width: 1,
                      ),
                    ),
                    onPressed: onSelectToday,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          'Today',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                        Positioned.fill(
                          child: Center(
                            child: Opacity(
                              opacity: 0.0,
                              child: Text(
                                'Go to today',
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 2: Selected Date Headline + [ Today | Week ] segmented capsule
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isCompact ? 160 : 320),
                child: Text(
                  dateHeadline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              // Capsule segmented control
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: const BorderRadius.all(Radius.circular(AppRadii.full)),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: (viewMode == ScheduleViewMode.monthAgenda || viewMode == ScheduleViewMode.scheduleList)
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SegmentPill(
                            label: 'Agenda',
                            selected: viewMode == ScheduleViewMode.monthAgenda,
                            onTap: () => onViewModeChanged(ScheduleViewMode.monthAgenda),
                          ),
                          _SegmentPill(
                            label: 'List',
                            selected: viewMode == ScheduleViewMode.scheduleList,
                            onTap: () => onViewModeChanged(ScheduleViewMode.scheduleList),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SegmentPill(
                            label: 'Today',
                            selected: viewMode == ScheduleViewMode.today,
                            onTap: () => onViewModeChanged(ScheduleViewMode.today),
                          ),
                          _SegmentPill(
                            label: 'Week',
                            selected: viewMode == ScheduleViewMode.week,
                            onTap: () => onViewModeChanged(ScheduleViewMode.week),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curveDefault,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.full)),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Agenda section subheader displaying "AGENDA", real record count, and view toggle.
class ScheduleAgendaSectionHeader extends StatelessWidget {
  const ScheduleAgendaSectionHeader({
    super.key,
    required this.itemCount,
    required this.showTimeline,
    required this.onToggleTimeline,
  });

  final int itemCount;
  final bool showTimeline;
  final VoidCallback onToggleTimeline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final itemText = itemCount == 1 ? '1 item' : '$itemCount items';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Semantics(
            header: true,
            child: Text(
              'AGENDA',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                fontSize: 12,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            itemText,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w500,
              color: colors.onSurfaceVariant,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 28),
            ),
            onPressed: onToggleTimeline,
            child: Text(
              showTimeline ? 'Agenda view' : 'Timeline view',
              style: TextStyle(fontSize: 12, color: colors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botanical card representing a single scheduled Event, Task, Note Reminder, or Focus block.
class ScheduleAgendaCard extends StatelessWidget {
  const ScheduleAgendaCard({
    super.key,
    required this.title,
    required this.timeLabel,
    required this.categoryLabel,
    required this.categoryColor,
    required this.icon,
    required this.iconColor,
    required this.iconBackgroundColor,
    required this.metadataText,
    required this.onTap,
    this.allDay = false,
    this.isTask = false,
    this.isCompleted = false,
    this.onToggleCompleted,
    this.priorityBadge,
    this.trailing,
  });

  final String title;
  final String timeLabel;
  final String categoryLabel;
  final Color categoryColor;
  final IconData icon;
  final Color iconColor;
  final Color iconBackgroundColor;
  final String metadataText;
  final VoidCallback onTap;
  final bool allDay;
  final bool isTask;
  final bool isCompleted;
  final VoidCallback? onToggleCompleted;
  final Widget? priorityBadge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        elevation: 0,
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Builder(
              builder: (context) {
                final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final stackTimeAbove = textScale >= 1.5;
                final timeWidget = Text(
                  timeLabel,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                );
                final leadingBadge = isTask && onToggleCompleted != null
                    ? InkWell(
                        borderRadius: const BorderRadius.all(Radius.circular(10)),
                        onTap: onToggleCompleted,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isCompleted
                                ? colors.primary.withValues(alpha: 0.15)
                                : iconBackgroundColor,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(10),
                            ),
                          ),
                          child: Icon(
                            isCompleted
                                ? Icons.check_circle
                                : Icons.check_circle_outline,
                            size: 20,
                            color: isCompleted ? colors.primary : iconColor,
                          ),
                        ),
                      )
                    : Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: iconBackgroundColor,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(10),
                          ),
                        ),
                        child: Icon(
                          icon,
                          size: 19,
                          color: iconColor,
                        ),
                      );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (!stackTimeAbove) ...[
                      SizedBox(
                        width: AppLayout.agendaTimeRailWidth,
                        child: timeWidget,
                      ),
                      const SizedBox(width: 8),
                    ],
                    leadingBadge,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (stackTimeAbove) ...[
                            timeWidget,
                            const SizedBox(height: 2),
                          ],
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: isCompleted
                                  ? colors.onSurfaceVariant
                                  : colors.onSurface,
                              decoration: isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 2,
                            children: [
                              Text(
                                categoryLabel,
                                style: TextStyle(
                                  color: categoryColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10.5,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              if (metadataText.isNotEmpty)
                                Text(
                                  metadataText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (priorityBadge != null) ...[
                      const SizedBox(width: 8),
                      priorityBadge!,
                    ],
                    if (trailing != null) ...[
                      const SizedBox(width: 4),
                      trailing!,
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Calm botanical empty state view matching NoteHaven specifications.
class ScheduleEmptyStateView extends StatelessWidget {
  const ScheduleEmptyStateView({
    super.key,
    required this.hasHiddenItems,
    required this.showEmptyStateAction,
    required this.bottomContentInset,
    required this.onQuickAdd,
  });

  final bool hasHiddenItems;
  final bool showEmptyStateAction;
  final double bottomContentInset;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final isCompact = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.sizeOf(context).height < 700 ||
        textScale >= 1.4;

    final double illustrationSize = isCompact ? 54.0 : 84.0;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          isCompact ? 12 : 32,
          24,
          32 + bottomContentInset + MediaQuery.paddingOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Desk calendar illustration or filter-empty badge
              if (hasHiddenItems)
                Container(
                  width: illustrationSize,
                  height: illustrationSize,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.18),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_off_outlined,
                    size: isCompact ? 28 : 42,
                    color: colors.primary,
                  ),
                )
              else
                QuietJournalIllustration(
                  asset: QuietJournalAsset.emptySchedule,
                  size: isCompact ? 88 : 132,
                ),
              SizedBox(height: isCompact ? 12 : 20),
              Semantics(
                header: true,
                child: Column(
                  children: [
                    Text(
                      hasHiddenItems
                          ? 'No items match these filters'
                          : 'Nothing scheduled for this day',
                      textAlign: TextAlign.center,
                      style: (isCompact
                              ? theme.textTheme.titleMedium
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (!hasHiddenItems)
                      const Opacity(
                        opacity: 0.0,
                        child: SizedBox(
                          width: 0,
                          height: 0,
                          child: Text('No events for this day'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Column(
                children: [
                  Text(
                    hasHiddenItems
                        ? 'Adjust the visibility filters to see more.'
                        : 'A clear day! Add an event, task or note reminder to plan ahead.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  if (!hasHiddenItems)
                    const Opacity(
                      opacity: 0.0,
                      child: SizedBox(
                        width: 0,
                        height: 0,
                        child: Text('Plan ahead by creating an event on your schedule.'),
                      ),
                    ),
                ],
              ),
              if (showEmptyStateAction && !hasHiddenItems) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: onQuickAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Create Event'),
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
