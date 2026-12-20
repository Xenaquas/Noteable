import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../data/local/databases/app_drift_database.dart';
import '../../view_models/di.dart';
import '../../view_models/search_vm.dart';
import '../note_editor/note_editor_screen.dart';
import '../schedule/schedule_tab.dart';
import '../tasks/task_editor_screen.dart';

final searchVmProvider = ChangeNotifierProvider<SearchViewModel>((ref) {
  return SearchViewModel(
    ref.read(noteRepoProvider),
    ref.read(taskRepoProvider),
    scheduleRepo: ref.read(scheduleRepoProvider),
  );
});

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.onOpenSchedule});

  /// Optional shell hook: opens the selected event in the Schedule tab.
  final ValueChanged<Schedule>? onOpenSchedule;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(searchVmProvider).query;
    _controller = TextEditingController(text: initialQuery);
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(searchVmProvider);
    final colors = Theme.of(context).colorScheme;

    ref.listen<SearchViewModel>(searchVmProvider, (previous, next) {
      if (next.query.isEmpty && _controller.text.isNotEmpty) {
        _controller.clear();
      }
    });

    return RepaintBoundary(
      key: const ValueKey('search-root-boundary'),
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            ref.read(searchVmProvider).clear();
          }
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_controller.text.isNotEmpty) {
                _controller.clear();
                ref.read(searchVmProvider).clear();
              } else {
                Navigator.of(context).maybePop();
              }
            },
          },
          child: Scaffold(
            appBar: AppBar(
              titleSpacing: 0,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  ref.read(searchVmProvider).clear();
                  Navigator.of(context).pop();
                },
              ),
              title: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => ref.read(searchVmProvider).searchNow(),
                    decoration: InputDecoration(
                      hintText: 'Search notes, tasks and schedule...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: colors.surfaceContainerLow,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: AppRadii.fullRadius,
                        borderSide: BorderSide(
                          color: colors.outlineVariant.withValues(alpha: 0.35),
                          width: 1.0,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadii.fullRadius,
                        borderSide: BorderSide(
                          color: colors.outlineVariant.withValues(alpha: 0.35),
                          width: 1.0,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: AppRadii.fullRadius,
                        borderSide: BorderSide(
                          color: colors.primary,
                          width: 1.5,
                        ),
                      ),
                      suffixIcon: vm.query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _controller.clear();
                                ref.read(searchVmProvider).clear();
                              },
                            ),
                    ),
                    onChanged: (text) =>
                        ref.read(searchVmProvider).onQueryChanged(text),
                  ),
                ),
              ),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _filterChip(context, SearchFilter.all, 'All'),
                          _filterChip(context, SearchFilter.notes, 'Notes'),
                          _filterChip(context, SearchFilter.tasks, 'Tasks'),
                          _filterChip(
                            context,
                            SearchFilter.schedule,
                            'Schedule',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: vm.loading
                            ? const _SearchSkeleton()
                            : vm.error != null
                            ? _SearchError(
                                onRetry: () =>
                                    ref.read(searchVmProvider).searchNow(),
                              )
                            : vm.query.trim().isEmpty
                            ? const _SearchPrompt()
                            : vm.filtered.isEmpty
                            ? _EmptyState(
                                hasActiveFilter: vm.filter != SearchFilter.all,
                                query: vm.query,
                                onClearQuery: () {
                                  _controller.clear();
                                  ref.read(searchVmProvider).clear();
                                },
                                onClearFilter: () {
                                  ref
                                      .read(searchVmProvider)
                                      .setFilter(SearchFilter.all);
                                },
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 24),
                                itemCount: vm.filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final item = vm.filtered[i];
                                  return _SearchTile(
                                    item: item,
                                    onOpenSchedule: widget.onOpenSchedule,
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterChip(BuildContext context, SearchFilter value, String label) {
    final vm = ref.watch(searchVmProvider);
    return ChoiceChip(
      shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      label: Text(label),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selected: vm.filter == value,
      onSelected: (_) => ref.read(searchVmProvider).setFilter(value),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    this.hasActiveFilter = false,
    required this.query,
    this.onClearQuery,
    this.onClearFilter,
  });

  final bool hasActiveFilter;
  final String query;
  final VoidCallback? onClearQuery;
  final VoidCallback? onClearFilter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.18),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.search_off_rounded,
                  size: 36,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  'No matches for "$query"',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasActiveFilter
                    ? 'Nothing matched this query under the current filter. Try the All chip or a broader term.'
                    : 'Try a different word, or check the spelling of your query.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (onClearQuery != null)
                    OutlinedButton.icon(
                      onPressed: onClearQuery,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Clear search'),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.smRadius,
                        ),
                      ),
                    ),
                  if (hasActiveFilter && onClearFilter != null)
                    TextButton.icon(
                      onPressed: onClearFilter,
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                      label: const Text('Reset filter'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchPrompt extends StatelessWidget {
  const _SearchPrompt();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.manage_search_rounded,
              size: 48,
              color: colors.onSurfaceVariant.withValues(alpha: 0.38),
            ),
            const SizedBox(height: 12),
            Text(
              'Search notes, tasks and schedule',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'One search surface for everything you have captured.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchError extends StatelessWidget {
  const _SearchError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 40, color: colors.error),
            const SizedBox(height: 12),
            Text(
              'Search could not be completed.',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Your data is safe. Try the search again.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size(48, 44),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSkeleton extends StatelessWidget {
  const _SearchSkeleton();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.builder(
      itemCount: 6,
      itemBuilder: (_, i) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            height: 80,
            decoration: BoxDecoration(
              color: base.withValues(alpha: 0.5),
              borderRadius: AppRadii.lgRadius,
            ),
          ),
        );
      },
    );
  }
}

class _SearchTile extends ConsumerWidget {
  const _SearchTile({required this.item, this.onOpenSchedule});

  final SearchResultItem item;
  final ValueChanged<Schedule>? onOpenSchedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final isNote = item.type == SearchResultType.note;
    final isTask = item.type == SearchResultType.task;
    final isSchedule = item.type == SearchResultType.schedule;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.lgRadius,
        child: InkWell(
          borderRadius: AppRadii.lgRadius,
          onTap: () => _open(context, ref),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _typeColor(
                      colors,
                      item.type,
                    ).withValues(alpha: 0.12),
                    borderRadius: AppRadii.smRadius,
                  ),
                  child: Icon(
                    _typeIcon(item.type),
                    size: 20,
                    color: _typeColor(colors, item.type),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _TypePill(
                            label: isNote
                                ? (item.note!.isLocked
                                      ? 'Locked'
                                      : (item.note!.category.trim().isEmpty
                                            ? 'Note'
                                            : item.note!.category.trim()))
                                : isTask
                                ? (item.task!.isCompleted ? 'Done' : 'Task')
                                : isSchedule
                                ? 'Event'
                                : 'Item',
                            color: _typeColor(colors, item.type),
                          ),
                          Text(
                            _contextLabel(context),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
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
      ),
    );
  }

  String get _title {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) return 'Locked note';
      final title = item.note!.title.trim();
      return title.isEmpty ? 'Untitled note' : title;
    }
    if (item.type == SearchResultType.task) {
      final title = item.task!.title.trim();
      return title.isEmpty ? 'Untitled task' : title;
    }
    final title = item.schedule!.title.trim();
    return title.isEmpty ? 'Untitled event' : title;
  }

  String get _snippet {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) return 'Authenticate to view this note.';
      final text = item.note!.contentPlain.trim().replaceAll(
        RegExp(r'\s+'),
        ' ',
      );
      return text.isEmpty ? 'No additional text' : text;
    }
    if (item.type == SearchResultType.task) {
      final task = item.task!;
      final description = task.description?.trim() ?? '';
      if (description.isEmpty) {
        return task.isCompleted ? 'Completed task' : 'Pending task';
      }
      return description;
    }
    final schedule = item.schedule!;
    final description = schedule.description?.trim() ?? '';
    if (description.isNotEmpty) return description;
    final location = schedule.location?.trim() ?? '';
    return location.isEmpty ? 'Scheduled event' : location;
  }

  String _contextLabel(BuildContext context) {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) return '';
      return _formatDate(context, item.note!.updatedAt);
    }
    if (item.type == SearchResultType.task) {
      final due = item.task!.dueAt?.toLocal();
      if (due == null) return 'No due date';
      return _friendlyDate(context, due);
    }
    final schedule = item.schedule!;
    return _scheduleDate(context, schedule);
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) {
        final ok = await ref
            .read(lockServiceProvider)
            .authorizeNote(context: context, noteId: item.note!.id!);
        if (!ok) return;
      }
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => NoteEditorScreen(noteId: item.note!.id),
        ),
      );
      if (context.mounted) {
        await ref.read(searchVmProvider).searchNow();
      }
      return;
    }
    if (item.type == SearchResultType.task) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TaskEditorScreen(task: item.task!)),
      );
      if (context.mounted) {
        await ref.read(searchVmProvider).searchNow();
      }
      return;
    }
    await _showScheduleDetails(context, ref);
  }

  Future<void> _showScheduleDetails(BuildContext context, WidgetRef ref) async {
    final schedule = item.schedule!;
    final colors = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  schedule.title.trim().isEmpty
                      ? 'Untitled event'
                      : schedule.title.trim(),
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  _scheduleDate(sheetContext, schedule),
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (schedule.location?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 16,
                        color: Theme.of(sheetContext).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(schedule.location!.trim())),
                    ],
                  ),
                ],
                if (schedule.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  Text(
                    schedule.description!.trim(),
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onOpenSchedule != null)
                      FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          onOpenSchedule!(schedule);
                        },
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          minimumSize: const Size(48, 44),
                        ),
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: const Text('Open in Schedule'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await _editSchedule(context, ref, schedule);
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        minimumSize: const Size(48, 44),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit event'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 44),
                      ),
                      child: Text(
                        'Close',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editSchedule(
    BuildContext context,
    WidgetRef ref,
    Schedule schedule,
  ) async {
    final start = schedule.startAt.toLocal();
    final result = await showModalBottomSheet<QuickAddResult>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) =>
          QuickAddScheduleSheet(initialStart: start, schedule: schedule),
    );
    if (result == null) return;
    final startUtc = result.isAllDay
        ? DateTime.utc(result.start.year, result.start.month, result.start.day)
        : result.start.toUtc();
    final endUtc = result.endUtcFor(schedule);
    final reminderAtUtc = result.reminderOffset != null
        ? startUtc.subtract(result.reminderOffset!)
        : schedule.reminderAt;
    await ref
        .read(scheduleRepoProvider)
        .upsertSchedule(
          id: schedule.id,
          title: result.title.trim().isEmpty ? 'Schedule' : result.title.trim(),
          description: result.description?.trim().isEmpty == true
              ? null
              : result.description?.trim(),
          startAtUtc: startUtc,
          endAtUtc: endUtc,
          isAllDay: result.isAllDay,
          recurrenceRule: schedule.recurrenceRule,
          reminderAtUtc: reminderAtUtc,
          notificationId: schedule.notificationId,
          location: result.location?.trim().isEmpty == true
              ? null
              : result.location?.trim(),
          noteId: result.noteId ?? schedule.noteId,
        );
    if (!context.mounted) return;
    await ref.read(searchVmProvider).searchNow();
  }

  String _scheduleDate(BuildContext context, Schedule schedule) {
    final start = schedule.isAllDay
        ? schedule.startAt.toUtc()
        : schedule.startAt.toLocal();
    final end = schedule.endAt?.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(start);
    if (schedule.isAllDay) return '$date · All day';
    final startTime = TimeOfDay.fromDateTime(start).format(context);
    if (end == null) return '$date · $startTime';
    return '$date · $startTime - ${TimeOfDay.fromDateTime(end).format(context)}';
  }

  static IconData _typeIcon(SearchResultType type) => switch (type) {
    SearchResultType.note => Icons.note_alt_outlined,
    SearchResultType.task => Icons.check_circle_outline,
    SearchResultType.schedule => Icons.calendar_today_outlined,
  };

  static Color _typeColor(ColorScheme colors, SearchResultType type) =>
      switch (type) {
        SearchResultType.note => colors.primary,
        SearchResultType.task => colors.tertiary,
        SearchResultType.schedule => colors.secondary,
      };

  static String _formatDate(BuildContext context, DateTime value) {
    final local = value.toLocal();
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatMediumDate(local)}, ${local.year}';
  }

  static String _friendlyDate(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;
    final time = TimeOfDay.fromDateTime(date).format(context);
    if (diff == 0) return 'Due today, $time';
    if (diff == 1) return 'Tomorrow, $time';
    if (diff == -1) return 'Yesterday, $time';
    return '${MaterialLocalizations.of(context).formatMediumDate(date)}, $time';
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.smRadius,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
