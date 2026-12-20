import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../data/local/databases/app_drift_database.dart';
import '../../../view_models/tasks_vm.dart';

const List<String> _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Formats friendly due date string matching NoteHaven't "The Quiet Journal" design.
/// Examples: "Due today, 4:00 PM", "Due tomorrow, 9:30 AM", "Due Friday, 5:00 PM".
String formatFriendlyDueDate(BuildContext context, DateTime dueLocal, bool isOverdue) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(dueLocal.year, dueLocal.month, dueLocal.day);
  final diff = target.difference(today).inDays;
  final time = TimeOfDay.fromDateTime(dueLocal).format(context);

  if (diff == 0) {
    return 'Due today, $time';
  } else if (diff == 1) {
    return 'Due tomorrow, $time';
  } else if (diff == -1) {
    return 'Due yesterday, $time';
  } else if (diff < -1) {
    final monthName = _monthNames[dueLocal.month - 1];
    return 'Due $monthName ${dueLocal.day}, $time';
  } else if (diff <= 6) {
    final weekday = _weekdayNames[dueLocal.weekday - 1];
    return 'Due $weekday, $time';
  } else {
    final monthName = _monthNames[dueLocal.month - 1];
    return 'Due $monthName ${dueLocal.day}, $time';
  }
}

/// Formats friendly completion timestamp matching the design references.
/// Examples: "Completed today, 9:15 AM", "Completed yesterday".
String formatFriendlyCompletedDate(DateTime completedLocal) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(completedLocal.year, completedLocal.month, completedLocal.day);
  final diff = target.difference(today).inDays;
  
  final hour12 = completedLocal.hour > 12
      ? completedLocal.hour - 12
      : (completedLocal.hour == 0 ? 12 : completedLocal.hour);
  final amPm = completedLocal.hour >= 12 ? 'PM' : 'AM';
  final minuteStr = completedLocal.minute.toString().padLeft(2, '0');
  final timeStr = '$hour12:$minuteStr $amPm';

  if (diff == 0) {
    return 'Completed today, $timeStr';
  } else if (diff == -1) {
    return 'Completed yesterday';
  } else {
    final monthName = _monthNames[completedLocal.month - 1];
    return 'Completed $monthName ${completedLocal.day}';
  }
}

/// Header for the Tasks Workspace: headline "Tasks", subtitle "Your tasks, plans and action items."
/// and optional total count.
class TasksWorkspaceHeader extends StatelessWidget {
  const TasksWorkspaceHeader({
    super.key,
    required this.totalCount,
  });

  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Tasks',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: colors.onSurface,
                ),
              ),
              if (totalCount > 0)
                Text(
                  '$totalCount ${totalCount == 1 ? "task" : "tasks"}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Your tasks, plans and action items.',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Filter chips row for Tasks: All, Pending, Done, Priority.
/// Pine Teal active fill, warm paper unselected container, 48dp touch target.
class TaskFilterBar extends StatelessWidget {
  const TaskFilterBar({
    super.key,
    required this.activeFilter,
    required this.onFilterSelected,
  });

  final TaskFilter activeFilter;
  final ValueChanged<TaskFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    final filters = const [
      (label: 'All', filter: TaskFilter.all),
      (label: 'Pending', filter: TaskFilter.active),
      (label: 'Done', filter: TaskFilter.done),
      (label: 'Priority', filter: TaskFilter.priority),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final item in filters) ...[
            _TaskFilterChip(
              label: item.label,
              isSelected: activeFilter == item.filter,
              onTap: () => onFilterSelected(item.filter),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _TaskFilterChip extends StatelessWidget {
  const _TaskFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final backgroundColor = isSelected
        ? colors.primary
        : (isDark ? colors.surfaceContainerLow : colors.surfaceContainerLowest);

    final foregroundColor = isSelected ? colors.onPrimary : colors.onSurfaceVariant;

    final borderColor = isSelected
        ? Colors.transparent
        : colors.outlineVariant.withValues(alpha: 0.5);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label filter',
      child: Material(
        color: backgroundColor,
        shape: StadiumBorder(
          side: BorderSide(color: borderColor, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uppercase tracked section header with right-aligned task counts (e.g. PENDING 4 tasks).
class TaskSectionHeader extends StatelessWidget {
  const TaskSectionHeader({
    super.key,
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: colors.onSurfaceVariant,
              ),
            ),
            Text(
              '$count ${count == 1 ? "task" : "tasks"}',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular completion checkbox with 48dp minimum touch target.
class TaskCheckbox extends StatelessWidget {
  const TaskCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final VoidCallback onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final borderColor = value ? colors.primary : colors.outline.withValues(alpha: 0.6);
    final fillColor = value ? colors.primary : Colors.transparent;

    return Semantics(
      checked: value,
      label: semanticLabel ?? (value ? 'Mark task as pending' : 'Mark task as completed'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.effective(context, AppMotion.fast),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: fillColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 2),
              ),
              child: value
                  ? Icon(Icons.check, size: 15, color: colors.onPrimary)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Responsive Task Card displaying circular checkbox, title, due date/completion timestamp,
/// priority badge, linked note count, and subtask progress.
class TaskCardItem extends StatelessWidget {
  const TaskCardItem({
    super.key,
    required this.task,
    required this.subtasks,
    required this.onToggle,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onOpenLinkedNote,
  });

  final Task task;
  final List<TaskSubtask> subtasks;
  final Future<void> Function() onToggle;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;
  final VoidCallback? onOpenLinkedNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final due = task.dueAt?.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue = due != null &&
        !task.isCompleted &&
        DateTime(due.year, due.month, due.day).isBefore(today);

    final dueLabel = task.dueAt != null
        ? formatFriendlyDueDate(context, task.dueAt!.toLocal(), isOverdue)
        : null;

    final completedLabel = task.isCompleted
        ? formatFriendlyCompletedDate(task.updatedAt.toLocal())
        : null;

    final completedSubtasksCount = subtasks.where((s) => s.isCompleted).length;
    final totalSubtasksCount = subtasks.length;
    final hasSubtasks = totalSubtasksCount > 0;

    final isHighPriority = task.priority == kPriorityHigh && !task.isCompleted;
    final hasLinkedNote = task.noteId != null;

    final cardBg = task.isCompleted
        ? (isDark ? colors.surfaceContainerLow.withValues(alpha: 0.5) : colors.surfaceContainerLow)
        : (isDark ? colors.surfaceContainerLowest : colors.surfaceContainerLowest);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Slidable(
        key: key ?? ValueKey('slidable-${task.id}'),
        startActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: 0.25,
          children: [
            SlidableAction(
              onPressed: (_) => onEdit(),
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              icon: Icons.edit_outlined,
              label: 'Edit',
            ),
          ],
        ),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: 0.25,
          children: [
            SlidableAction(
              onPressed: (_) => onDelete(),
              backgroundColor: colors.errorContainer,
              foregroundColor: colors.onErrorContainer,
              icon: Icons.delete_outline,
              label: 'Delete',
            ),
          ],
        ),
        child: Material(
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  TaskCheckbox(
                    value: task.isCompleted,
                    onChanged: () => onToggle(),
                    semanticLabel: 'Mark task ${task.title} as ${task.isCompleted ? "pending" : "completed"}',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: task.isCompleted
                                ? colors.onSurface.withValues(alpha: 0.45)
                                : colors.onSurface,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (task.isCompleted && completedLabel != null)
                          Text(
                            completedLabel,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        else if (!task.isCompleted && dueLabel != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 13,
                                color: isOverdue ? colors.error : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  dueLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: isOverdue ? colors.error : colors.onSurfaceVariant,
                                    fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  // Trailing metadata stack
                  if (isHighPriority || hasLinkedNote || hasSubtasks) ...[
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isHighPriority) ...[
                          _PriorityPill(),
                          if (hasLinkedNote || hasSubtasks) const SizedBox(height: 6),
                        ],
                        if (hasLinkedNote || hasSubtasks)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (hasLinkedNote) ...[
                                _LinkedNotePill(onTap: onOpenLinkedNote),
                                if (hasSubtasks) const SizedBox(width: 6),
                              ],
                              if (hasSubtasks)
                                _SubtaskMiniProgress(
                                  completed: completedSubtasksCount,
                                  total: totalSubtasksCount,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    // Coral / peach container with deep terracotta text as per design spec
    final containerColor = isDark
        ? colors.errorContainer.withValues(alpha: 0.3)
        : const Color(0xFFFDF1EC);

    final textColor = isDark
        ? colors.error
        : const Color(0xFFC05621);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: containerColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag, size: 10, color: textColor),
          const SizedBox(width: 3),
          Text(
            'HIGH',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkedNotePill extends StatelessWidget {
  const _LinkedNotePill({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.description_outlined,
          size: 13,
          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        const SizedBox(width: 2),
        Text(
          '1',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: content,
      ),
    );
  }
}

class _SubtaskMiniProgress extends StatelessWidget {
  const _SubtaskMiniProgress({
    required this.completed,
    required this.total,
  });

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ratio = total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 38,
          height: 3.5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: ratio,
              backgroundColor: colors.outlineVariant.withValues(alpha: 0.4),
              valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          '$completed/$total',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Calm botanical empty state when no tasks exist.
class TasksEmptyState extends StatelessWidget {
  const TasksEmptyState({
    super.key,
    required this.onAddTask,
  });

  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.task_alt_outlined,
                size: 36,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No tasks yet',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add a task to stay organized and keep track of your plans.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAddTask,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add task'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty state when active filter yields zero results.
class TasksFilteredEmptyState extends StatelessWidget {
  const TasksFilteredEmptyState({
    super.key,
    required this.filter,
    required this.onClearFilter,
  });

  final TaskFilter filter;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final (title, subtitle) = switch (filter) {
      TaskFilter.active => (
          'No pending tasks',
          'All caught up! Great job finishing your tasks.'
        ),
      TaskFilter.done => (
          'No completed tasks',
          'Completed tasks will appear here as you check them off.'
        ),
      TaskFilter.priority => (
          'No high priority tasks',
          'You have no pending tasks marked with high priority.'
        ),
      TaskFilter.all => ('No tasks found', 'No tasks match the current view.'),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_list_off_outlined,
              size: 40,
              color: colors.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onClearFilter,
              style: OutlinedButton.styleFrom(
                shape: const StadiumBorder(),
              ),
              child: const Text('Show all tasks'),
            ),
          ],
        ),
      ),
    );
  }
}
