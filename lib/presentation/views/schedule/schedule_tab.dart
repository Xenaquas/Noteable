import 'dart:async';
import 'dart:math';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/services/note_authorization.dart';
import '../../../core/services/schedule_privacy.dart';

import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/di.dart';
import '../../widgets/motion_aware_pickers.dart';
import '../../view_models/tasks_vm.dart';
import '../home/widgets/schedule_workspace_components.dart';
import '../note_preview/note_preview_screen.dart';
import '../tasks/task_editor_screen.dart';

class ScheduleTab extends ConsumerStatefulWidget {
  const ScheduleTab({
    super.key,
    this.initialDay,
    this.showLocalCreationActions = true,
    this.bottomContentInset = 0,
  });

  /// Local calendar day to display; defaults to today for normal navigation.
  final DateTime? initialDay;

  /// The shared app shell provides its own contextual event action.
  final bool showLocalCreationActions;

  /// Space reserved for a parent shell's floating create action.
  final double bottomContentInset;

  @override
  ConsumerState<ScheduleTab> createState() => _ScheduleTabState();
}

enum ScheduleViewMode { today, week, monthAgenda, scheduleList }

typedef _ScheduleViewMode = ScheduleViewMode;

class _ScheduleTabState extends ConsumerState<ScheduleTab> {
  static const int _startHour = 6;
  static const int _endHour = 22;
  static const double _hourHeight = 64;
  static const double _minBlockHeight = 44;

  StreamSubscription<void>? _workspaceChanges;
  late final NoteAuthorization _authorization;
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  List<Schedule> _rawSchedules = const [];
  Map<int, NoteEntity> _linkedNotesById = const {};
  bool _linkedNotesFailed = false;
  DateTime _loadedStart = DateTime.now();
  int _loadedTotalDays = 0;
  Map<DateTime, List<Schedule>> _weekSchedules = {};
  Map<DateTime, List<_NoteReminder>> _weekNoteReminders = {};
  bool _loading = false;
  bool _loadFailed = false;
  int _loadGeneration = 0;
  _ScheduleViewMode _viewMode = _ScheduleViewMode.today;
  bool _showSchedules = true;
  bool _showTasks = true;
  bool _showNotes = true;
  bool _showFocus = true;
  bool _hideCompletedTasks = true;
  int _rangeStartHour = _startHour;
  int _rangeEndHour = _endHour;

  @override
  void initState() {
    super.initState();
    _authorization = ref.read(noteAuthorizationProvider);
    _authorization.addListener(_onAuthorizationChanged);
    _focusedDay = widget.initialDay ?? DateTime.now();
    _selectedDay = _dayKey(_focusedDay);
    _loadWeek(_focusedDay);
    _workspaceChanges = ref.read(noteRepoProvider).changes.listen((_) {
      if (mounted) {
        _loadWeek(_focusedDay);
      }
    });
  }

  @override
  void dispose() {
    _authorization.removeListener(_onAuthorizationChanged);
    _workspaceChanges?.cancel();
    super.dispose();
  }

  void _onAuthorizationChanged() {
    if (!mounted) return;
    setState(() {
      _weekSchedules = _buildVisibleScheduleMap(
        _rawSchedules,
        _linkedNotesById,
        _loadedStart,
        _loadedTotalDays,
        notesError: _linkedNotesFailed ? StateError('linked notes failed') : null,
      );
    });
  }

  Map<DateTime, List<Schedule>> _buildVisibleScheduleMap(
    List<Schedule> schedules,
    Map<int, NoteEntity> linkedNotesById,
    DateTime start,
    int totalDays, {
    Object? notesError,
  }) {
    final scheduleMap = <DateTime, List<Schedule>>{};
    for (final s in schedules) {
      if (!isScheduleVisible(
        s,
        linkedNotesById,
        _authorization,
        notesError: notesError,
      )) {
        continue;
      }
      final eventStart = s.isAllDay ? s.startAt.toUtc() : s.startAt.toLocal();
      final eventEnd = s.endAt == null
          ? eventStart.add(const Duration(microseconds: 1))
          : (s.isAllDay ? s.endAt!.toUtc() : s.endAt!.toLocal());
      for (var i = 0; i < totalDays; i++) {
        final day = DateTime(start.year, start.month, start.day + i);
        final next = DateTime(day.year, day.month, day.day + 1);
        final dayStart = s.isAllDay
            ? DateTime.utc(day.year, day.month, day.day)
            : day;
        final dayEnd = s.isAllDay
            ? DateTime.utc(next.year, next.month, next.day)
            : next;
        if (eventStart.isBefore(dayEnd) && eventEnd.isAfter(dayStart)) {
          scheduleMap.putIfAbsent(day, () => []).add(s);
        }
      }
    }
    return scheduleMap;
  }

  Future<void> _loadWeek(DateTime day) async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final monthStart = DateTime(day.year, day.month, 1);
      final monthEnd = DateTime(day.year, day.month + 1, 1);
      final weekStart = _startOfWeek(day);
      final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
      final start = monthStart.isBefore(weekStart) ? monthStart : weekStart;
      final end = monthEnd.isAfter(weekEnd) ? monthEnd : weekEnd;
      final totalDays = end.difference(start).inDays + 1;
      final scheduleRepo = ref.read(scheduleRepoProvider);
      final reminderRepo = ref.read(reminderRepoProvider);
      final noteRepo = ref.read(noteRepoProvider);
      final results = await Future.wait([
        scheduleRepo.betweenUtc(
          start.toUtc().subtract(const Duration(days: 1)),
          end.toUtc().add(const Duration(days: 1)),
        ),
        reminderRepo.betweenUtc(
          startUtc: start.toUtc(),
          endUtc: end.toUtc(),
          ownerType: 'note',
        ),
      ]);
      final schedules = results[0] as List<Schedule>;
      final reminders = results[1] as List<Reminder>;

      final linkedScheduleNoteIds = schedules
          .map((s) => s.noteId)
          .whereType<int>()
          .toSet();
      final reminderNoteIds = reminders.map((r) => r.ownerId).toSet();
      final noteIds = <int>{...linkedScheduleNoteIds, ...reminderNoteIds}
          .toList();
      // Display-only path: summaries are redacted for locked notes and never
      // throw. Full content requires per-note authorization and must not be read
      // just to render a calendar marker or schedule title.
      final notesById = <int, NoteEntity>{};
      bool linkedNotesFailed = false;
      try {
        final notes = await Future.wait(noteIds.map(noteRepo.getNoteSummary));
        for (int i = 0; i < noteIds.length; i++) {
          final note = notes[i];
          if (note != null && note.id != null) {
            notesById[noteIds[i]] = note;
          }
        }
      } catch (_) {
        // Fail-closed: hide note-linked schedules if note metadata cannot load.
        linkedNotesFailed = true;
      }
      final scheduleMap = _buildVisibleScheduleMap(
        schedules,
        notesById,
        start,
        totalDays,
        notesError: linkedNotesFailed ? StateError('linked notes failed') : null,
      );
      final noteMap = <DateTime, List<_NoteReminder>>{};
      for (final r in reminders) {
        final note = notesById[r.ownerId];
        if (note == null) continue;
        final local = r.fireAt.toLocal();
        final key = _dayKey(local);
        noteMap
            .putIfAbsent(key, () => [])
            .add(_NoteReminder(note: note, fireAt: local));
      }
      for (final list in noteMap.values) {
        list.sort((a, b) => a.fireAt.compareTo(b.fireAt));
      }
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _rawSchedules = schedules;
        _linkedNotesById = notesById;
        _linkedNotesFailed = linkedNotesFailed;
        _loadedStart = start;
        _loadedTotalDays = totalDays;
        _weekSchedules = scheduleMap;
        _weekNoteReminders = noteMap;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        // Fail-closed: clear previously loaded schedules on reload failure.
        _rawSchedules = const [];
        _linkedNotesById = const {};
        _linkedNotesFailed = true;
        _weekSchedules = {};
        _weekNoteReminders = {};
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  DateTime _startOfWeek(DateTime day) {
    final local = _dayKey(day);
    final delta = local.weekday - DateTime.monday;
    return DateTime(local.year, local.month, local.day - delta);
  }

  DateTime _dayKey(DateTime day) => DateTime(day.year, day.month, day.day);

  void _selectDate(DateTime day) {
    final selected = _dayKey(day);
    setState(() {
      _selectedDay = selected;
      _focusedDay = selected;
    });
    _loadWeek(selected);
  }

  void _changeMonth(int offset) {
    final month = DateTime(_selectedDay.year, _selectedDay.month + offset);
    if (month.year < 2020 || month.year > 2035) return;
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    _selectDate(
      DateTime(month.year, month.month, min(_selectedDay.day, lastDay)),
    );
  }

  List<Schedule> _eventsForDay(DateTime day) {
    return _weekSchedules[_dayKey(day)] ?? const [];
  }

  List<Task> _tasksForDay(
    DateTime day,
    List<Task> tasks, {
    required bool includeCompleted,
  }) {
    final key = _dayKey(day);
    return tasks.where((t) {
      if (!includeCompleted && t.isCompleted) return false;
      final due = t.dueAt?.toLocal();
      if (due == null) return false;
      return _dayKey(due) == key;
    }).toList();
  }

  List<_NoteReminder> _noteRemindersForDay(DateTime day) {
    return _weekNoteReminders[_dayKey(day)] ?? const [];
  }

  _HourRange _hourRangeForItems(List<_AgendaItem> items) {
    if (items.isEmpty) {
      return const _HourRange(_startHour, _endHour);
    }
    int earliest = 23;
    int latest = 0;
    for (final item in items) {
      earliest = min(earliest, item.start.hour);
      latest = max(
        latest,
        _dayKey(item.end).isAfter(_dayKey(item.start)) ? 23 : item.end.hour,
      );
    }
    var startHour = max(0, earliest - 1);
    var endHour = min(23, latest + 1);
    if (endHour <= startHour) {
      endHour = min(23, startHour + 1);
    }
    return _HourRange(startHour, endHour);
  }

  Widget _scheduleFilters({
    required BuildContext context,
    required List<Schedule> schedules,
    required List<Task> tasks,
    required List<_NoteReminder> reminders,
    required List<Task> focusTasks,
  }) {
    final colors = Theme.of(context).colorScheme;
    final options = <Widget>[
      _LegendChip(
        label: 'Schedules (${schedules.length})',
        color: colors.primary,
        selected: _showSchedules,
        onSelected: (value) => setState(() => _showSchedules = value),
      ),
      _LegendChip(
        label: 'Tasks (${tasks.length})',
        color: colors.secondary,
        selected: _showTasks,
        onSelected: (value) => setState(() => _showTasks = value),
      ),
      _LegendChip(
        label: 'Notes (${reminders.length})',
        color: colors.tertiary,
        selected: _showNotes,
        onSelected: (value) => setState(() => _showNotes = value),
      ),
      _LegendChip(
        label: 'Focus (${focusTasks.length})',
        color: colors.primaryContainer,
        selected: _showFocus,
        onSelected: (value) => setState(() => _showFocus = value),
        filled: true,
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: FilterChip(
          materialTapTargetSize: MaterialTapTargetSize.padded,
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
          label: const Text('Hide completed'),
          selected: _hideCompletedTasks,
          onSelected: (value) => setState(() => _hideCompletedTasks = value),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: SingleChildScrollView(
        key: const ValueKey('schedule-filter-scroll'),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              options[i],
              if (i < options.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }


  bool _computeHasHiddenItems(List<Task> allTasks) {
    return (!_showSchedules && _eventsForDay(_selectedDay).isNotEmpty) ||
        (!_showTasks &&
            _tasksForDay(
              _selectedDay,
              allTasks,
              includeCompleted: true,
            ).isNotEmpty) ||
        (!_showNotes && _noteRemindersForDay(_selectedDay).isNotEmpty) ||
        (_hideCompletedTasks &&
            _tasksForDay(
              _selectedDay,
              allTasks,
              includeCompleted: true,
            ).any((task) => task.isCompleted));
  }

  List<_AgendaItem> _buildItemsForDay(DateTime day, List<Task> allTasks) {
    final daySchedules = _showSchedules ? _eventsForDay(day) : const <Schedule>[];
    final dayTasks = _showTasks
        ? _tasksForDay(day, allTasks, includeCompleted: !_hideCompletedTasks)
        : const <Task>[];
    final dayNotes = _showNotes ? _noteRemindersForDay(day) : const <_NoteReminder>[];
    final dayFocusTasks = _tasksForDay(day, allTasks, includeCompleted: false);
    final items = _buildTimelineItems(
      schedules: daySchedules,
      tasks: dayTasks,
      notes: dayNotes,
      includeFocus: false,
      focusTasks: dayFocusTasks,
      focusSchedules: _eventsForDay(day),
      targetDay: day,
    );
    items.sort((a, b) => a.start.compareTo(b.start));
    return items;
  }

  Future<void> _handleItemAction(BuildContext context, _AgendaItem item, String action) async {
    if (action == 'edit') {
      if (item.schedule != null) {
        await _showQuickAddSheet(item.schedule!.startAt.toLocal(), schedule: item.schedule);
      }
    } else if (action == 'delete') {
      if (item.schedule != null) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape: const RoundedRectangleBorder(borderRadius: AppRadii.dialogRadius),
            title: const Text('Delete event?'),
            content: Text('Are you sure you want to delete "${item.title}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                  foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await ref.read(scheduleRepoProvider).deleteSchedule(item.schedule!.id);
          await _loadWeek(_focusedDay);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Event deleted')),
            );
          }
        }
      } else if (item.task != null) {
        await ref.read(tasksVmProvider).delete(item.task!);
      }
    } else if (action == 'toggle') {
      if (item.task != null) {
        await ref.read(tasksVmProvider).toggleComplete(item.task!);
      }
    } else if (action == 'reschedule') {
      if (item.schedule != null) {
        final initialDate = item.schedule!.startAt.toLocal();
        final pickedDate = await showMotionAwareDatePicker(
          context: context,
          initialDate: initialDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (pickedDate != null && context.mounted) {
          final pickedTime = await showMotionAwareTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(initialDate),
          );
          if (pickedTime != null && context.mounted) {
            final newStart = DateTime(
              pickedDate.year,
              pickedDate.month,
              pickedDate.day,
              pickedTime.hour,
              pickedTime.minute,
            );
            await _reschedule(item.schedule!, newStart);
          }
        }
      }
    }
  }

  Widget _buildScheduleBody({
    required BuildContext context,
    required TasksViewModel tasksVm,
    required List<Task> allTasks,
    required List<Schedule> daySchedules,
    required List<_AgendaItem> timelineItems,
  }) {
    switch (_viewMode) {
      case ScheduleViewMode.today:
        return _ScheduleDayView(
          key: ValueKey('today-${_dayKey(_selectedDay)}'),
          showEmptyStateAction: widget.showLocalCreationActions,
          bottomContentInset: widget.bottomContentInset,
          schedules: daySchedules,
          timelineItems: timelineItems,
          selectedDay: _selectedDay,
          startHour: _rangeStartHour,
          endHour: _rangeEndHour,
          onDrop: _handleDrop,
          onItemTap: _showDetails,
          onQuickAdd: _showQuickAddSheet,
          onResize: _handleResize,
          showTimeline: false,
          hasHiddenItems: _computeHasHiddenItems(allTasks),
          onToggleTimeline: () => setState(() => _viewMode = ScheduleViewMode.week),
          onToggleTask: (task) => ref.read(tasksVmProvider).toggleComplete(task),
          onAction: _handleItemAction,
        );
      case ScheduleViewMode.week:
        return _ScheduleDayView(
          key: ValueKey('week-${_dayKey(_selectedDay)}'),
          showEmptyStateAction: widget.showLocalCreationActions,
          bottomContentInset: widget.bottomContentInset,
          schedules: daySchedules,
          timelineItems: timelineItems,
          selectedDay: _selectedDay,
          startHour: _rangeStartHour,
          endHour: _rangeEndHour,
          onDrop: _handleDrop,
          onItemTap: _showDetails,
          onQuickAdd: _showQuickAddSheet,
          onResize: _handleResize,
          showTimeline: true,
          hasHiddenItems: _computeHasHiddenItems(allTasks),
          onToggleTimeline: () => setState(() => _viewMode = ScheduleViewMode.today),
          onToggleTask: (task) => ref.read(tasksVmProvider).toggleComplete(task),
          onAction: _handleItemAction,
        );
      case ScheduleViewMode.monthAgenda:
        final daysInMonth = DateUtils.getDaysInMonth(_focusedDay.year, _focusedDay.month);
        final dayGroups = <MapEntry<DateTime, List<_AgendaItem>>>[];
        for (int d = 1; d <= daysInMonth; d++) {
          final day = DateTime(_focusedDay.year, _focusedDay.month, d);
          final items = _buildItemsForDay(day, allTasks);
          if (items.isNotEmpty) {
            dayGroups.add(MapEntry(day, items));
          }
        }
        return _MonthAgendaView(
          key: ValueKey('month-agenda-${_focusedDay.year}-${_focusedDay.month}'),
          focusedMonth: _focusedDay,
          dayGroups: dayGroups,
          bottomContentInset: widget.bottomContentInset,
          showEmptyStateAction: widget.showLocalCreationActions,
          hasHiddenItems: _computeHasHiddenItems(allTasks),
          onQuickAdd: () => _showQuickAddSheet(
            DateTime(_focusedDay.year, _focusedDay.month, 1, 9, 0),
          ),
          onItemTap: _showDetails,
          onToggleTask: (task) => ref.read(tasksVmProvider).toggleComplete(task),
          onAction: _handleItemAction,
        );
      case ScheduleViewMode.scheduleList:
        final daysInMonth = DateUtils.getDaysInMonth(_focusedDay.year, _focusedDay.month);
        final allMonthItems = <_AgendaItem>[];
        for (int d = 1; d <= daysInMonth; d++) {
          final day = DateTime(_focusedDay.year, _focusedDay.month, d);
          allMonthItems.addAll(_buildItemsForDay(day, allTasks));
        }
        allMonthItems.sort((a, b) => a.start.compareTo(b.start));
        return _ScheduleListView(
          key: ValueKey('schedule-list-${_focusedDay.year}-${_focusedDay.month}'),
          focusedMonth: _focusedDay,
          items: allMonthItems,
          bottomContentInset: widget.bottomContentInset,
          showEmptyStateAction: widget.showLocalCreationActions,
          hasHiddenItems: _computeHasHiddenItems(allTasks),
          onQuickAdd: () => _showQuickAddSheet(
            DateTime(_focusedDay.year, _focusedDay.month, 1, 9, 0),
          ),
          onItemTap: _showDetails,
          onToggleTask: (task) => ref.read(tasksVmProvider).toggleComplete(task),
          onAction: _handleItemAction,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tasksVm = ref.watch(tasksVmProvider);
    final allTasks = tasksVm.allTasks;
    final daySchedules = _showSchedules
        ? _eventsForDay(_selectedDay)
        : const <Schedule>[];
    final dayTasks = _showTasks
        ? _tasksForDay(
            _selectedDay,
            allTasks,
            includeCompleted: !_hideCompletedTasks,
          )
        : const <Task>[];
    final focusTasks = _tasksForDay(
      _selectedDay,
      allTasks,
      includeCompleted: false,
    );
    final dayNotes = _showNotes
        ? _noteRemindersForDay(_selectedDay)
        : const <_NoteReminder>[];
    final timelineItems = _buildTimelineItems(
      schedules: daySchedules,
      tasks: dayTasks,
      notes: dayNotes,
      includeFocus: false,
      focusTasks: focusTasks,
      focusSchedules: _eventsForDay(_selectedDay),
    );
    final range = _hourRangeForItems(timelineItems);
    _rangeStartHour = range.start;
    _rangeEndHour = range.end;
    List<Object> calendarEvents(DateTime day) {
      final events = <Object>[];
      if (_showSchedules) {
        events.addAll(_eventsForDay(day));
      }
      if (_showTasks) {
        events.addAll(
          _tasksForDay(day, allTasks, includeCompleted: !_hideCompletedTasks),
        );
      }
      if (_showNotes) {
        events.addAll(_noteRemindersForDay(day));
      }
      return events;
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScheduleWorkspaceHeader(
                selectedDay: _selectedDay,
                viewMode: _viewMode,
                onPreviousMonth: () => _changeMonth(-1),
                onNextMonth: () => _changeMonth(1),
                onSelectToday: () => _selectDate(DateTime.now()),
                onViewModeChanged: (mode) {
                  setState(() {
                    _viewMode = mode;
                    if (_viewMode == ScheduleViewMode.today) {
                      final now = DateTime.now();
                      _selectedDay = _dayKey(now);
                      _focusedDay = _selectedDay;
                    }
                  });
                  _loadWeek(_focusedDay);
                },
                showLocalCreationActions: widget.showLocalCreationActions,
                onCreateEvent: () => _showQuickAddSheet(
                  DateTime(
                    _selectedDay.year,
                    _selectedDay.month,
                    _selectedDay.day,
                    DateTime.now().hour,
                  ),
                ),
              ),
              if (_viewMode == ScheduleViewMode.today || _viewMode == ScheduleViewMode.week)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                  child: TableCalendar(
                  focusedDay: _focusedDay,
                  firstDay: DateTime.utc(2020),
                  lastDay: DateTime.utc(2035, 12, 31),
                  formatAnimationDuration: AppMotion.effective(
                    context,
                    AppMotion.fast,
                  ),
                  pageAnimationDuration: AppMotion.effective(
                    context,
                    AppMotion.medium,
                  ),
                  calendarFormat: CalendarFormat.week,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  headerVisible: false,
                  daysOfWeekHeight: max(
                    24,
                    MediaQuery.textScalerOf(context).scale(14) + 8,
                  ),
                  availableGestures: _viewMode == ScheduleViewMode.week
                      ? AvailableGestures.horizontalSwipe
                      : AvailableGestures.none,
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                    leftChevronVisible: false,
                    rightChevronVisible: false,
                  ),
                  daysOfWeekStyle: DaysOfWeekStyle(
                    weekdayStyle: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                    weekendStyle: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                  eventLoader: calendarEvents,
                  calendarBuilders: CalendarBuilders(
                    dowBuilder: (context, day) {
                      final isSelected = isSameDay(_selectedDay, day);
                      final weekdayStr = DateFormat(
                        'E',
                      ).format(day).toUpperCase();
                      return Center(
                        child: Text(
                          weekdayStr,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? colors.primary
                                : colors.onSurfaceVariant,
                            letterSpacing: 0.5,
                          ),
                        ),
                      );
                    },
                    selectedBuilder: (context, day, focusedDay) {
                      return Center(
                        child: Container(
                          width: 38,
                          height: 48,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: colors.primary.withValues(alpha: 0.28),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  '${day.day}',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: colors.onPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    todayBuilder: (context, day, focusedDay) {
                      return Center(
                        child: Container(
                          width: 38,
                          height: 48,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  '${day.day}',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    defaultBuilder: (context, day, focusedDay) {
                      return Center(
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                      );
                    },
                    outsideBuilder: (context, day, focusedDay) {
                      return Center(
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                            fontSize: 14,
                          ),
                        ),
                      );
                    },
                    disabledBuilder: (context, day, focusedDay) {
                      return Center(
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                            fontSize: 14,
                          ),
                        ),
                      );
                    },
                    markerBuilder: (context, day, events) {
                      if (events.isEmpty) return const SizedBox.shrink();
                      final isSelected = isSameDay(_selectedDay, day);
                      final markers = <Color>[];
                      for (final e in events) {
                        if (e is Schedule) {
                          markers.add(
                            isSelected ? colors.onPrimary : colors.primary,
                          );
                        } else if (e is Task) {
                          markers.add(
                            e.priority == kPriorityHigh
                                ? (isSelected
                                      ? const Color(0xFFFFB4AB)
                                      : colors.error)
                                : (isSelected
                                      ? const Color(0xFFFFDBCF)
                                      : colors.secondary),
                          );
                        } else if (e is _NoteReminder) {
                          markers.add(
                            isSelected
                                ? const Color(0xFFE8DEF8)
                                : colors.tertiary,
                          );
                        }
                      }
                      final unique = <Color>[];
                      for (final c in markers) {
                        if (unique.contains(c)) continue;
                        unique.add(c);
                      }
                      return Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: isSelected ? 4 : 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final c in unique.take(3))
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  onDaySelected: (selectedDay, focusedDay) {
                    _selectDate(selectedDay);
                  },
                  onPageChanged: (focusedDay) {
                    if (_viewMode != ScheduleViewMode.week) return;
                    _selectDate(focusedDay);
                  },
                  calendarStyle: CalendarStyle(
                    outsideDaysVisible: false,
                    todayDecoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    selectedDecoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: TextStyle(
                      color: colors.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    todayTextStyle: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    defaultTextStyle: TextStyle(color: colors.onSurface),
                    outsideTextStyle: TextStyle(color: colors.onSurfaceVariant),
                    disabledTextStyle: TextStyle(
                      color: colors.onSurfaceVariant,
                    ),
                    weekendTextStyle: TextStyle(color: colors.onSurface),
                    markerSize: 5,
                    markerDecoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                    markersMaxCount: 3,
                    markerMargin: const EdgeInsets.symmetric(horizontal: 1.5),
                  ),
                ),
              ),
              _scheduleFilters(
                context: context,
                schedules: daySchedules,
                tasks: dayTasks,
                reminders: dayNotes,
                focusTasks: focusTasks,
              ),
              if (_nextUpcomingLabel(
                    context,
                    daySchedules,
                    dayTasks,
                    dayNotes,
                    timelineItems,
                  ) !=
                  'No upcoming items')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.upcoming_outlined,
                        size: 14,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _nextUpcomingLabel(
                            context,
                            daySchedules,
                            dayTasks,
                            dayNotes,
                            timelineItems,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: true,
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.bottomContentInset),
            child: PageTransitionSwitcher(
              duration: AppMotion.effective(context, AppMotion.fab),
              transitionBuilder: (child, animation, secondaryAnimation) {
                return SharedAxisTransition(
                  animation: animation,
                  secondaryAnimation: secondaryAnimation,
                  transitionType: SharedAxisTransitionType.horizontal,
                  child: child,
                );
              },
              child:
                  _loading || ((_showTasks || _showFocus) && tasksVm.isLoading)
                  ? const Center(child: CircularProgressIndicator())
                  : _loadFailed ||
                        ((_showTasks || _showFocus) && tasksVm.error != null)
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Could not load your schedule.'),
                          TextButton(
                            onPressed: () {
                              _loadWeek(_focusedDay);
                              ref.read(tasksVmProvider).loadSafely();
                            },
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    )
                  : _buildScheduleBody(
                      context: context,
                      tasksVm: tasksVm,
                      allTasks: allTasks,
                      daySchedules: daySchedules,
                      timelineItems: timelineItems,
                    ),
            ),
          ),
        ),
        if (widget.bottomContentInset > 0)
          SliverToBoxAdapter(
            child: SizedBox(height: widget.bottomContentInset),
          ),
      ],
    );
  }

  Future<void> _handleDrop(Schedule schedule, Offset local) async {
    final durationMinutes = _durationMinutes(schedule);
    final maxStartMinutes = max(
      0,
      ((_rangeEndHour - _rangeStartHour + 1) * 60) - durationMinutes,
    );
    final rawMinutes = (local.dy / _hourHeight * 60).round();
    final snappedMinutes = (rawMinutes / 15).round() * 15;
    final clampedMinutes = snappedMinutes.clamp(0, maxStartMinutes);
    final startBase = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      _rangeStartHour,
    );
    final newStartLocal = startBase.add(Duration(minutes: clampedMinutes));
    await _reschedule(schedule, newStartLocal);
    if (!mounted) return;
    final time = TimeOfDay.fromDateTime(newStartLocal).format(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Rescheduled to $time'),
        behavior: SnackBarBehavior.floating,
        margin: AppShellInsets.floatingActionSnackBarMargin(context),
        duration: const Duration(seconds: 2),
      ),
      snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
    );
  }

  int _durationMinutes(Schedule schedule) {
    final start = schedule.startAt.toLocal();
    final end = schedule.endAt?.toLocal();
    if (end != null && end.isAfter(start)) {
      return max(15, end.difference(start).inMinutes);
    }
    return 30;
  }

  Future<void> _reschedule(Schedule schedule, DateTime newStartLocal) async {
    final startLocal = schedule.startAt.toLocal();
    final duration = Duration(minutes: _durationMinutes(schedule));
    final newEndLocal = newStartLocal.add(duration);
    final delta = newStartLocal.difference(startLocal);
    final reminderAtUtc = schedule.reminderAt?.toLocal().add(delta).toUtc();
    await ref
        .read(scheduleRepoProvider)
        .upsertSchedule(
          id: schedule.id,
          title: schedule.title,
          description: schedule.description,
          startAtUtc: newStartLocal.toUtc(),
          endAtUtc: newEndLocal.toUtc(),
          isAllDay: schedule.isAllDay,
          recurrenceRule: schedule.recurrenceRule,
          reminderAtUtc: reminderAtUtc,
          notificationId: schedule.notificationId,
          noteId: schedule.noteId,
          location: schedule.location,
        );
    await _loadWeek(_focusedDay);
  }

  List<_AgendaItem> _buildTimelineItems({
    required List<Schedule> schedules,
    required List<Task> tasks,
    required List<_NoteReminder> notes,
    required bool includeFocus,
    required List<Task> focusTasks,
    required List<Schedule> focusSchedules,
    DateTime? targetDay,
  }) {
    final effectiveDay = targetDay ?? _selectedDay;
    final items = <_AgendaItem>[];
    for (final s in schedules) {
      final title = s.title.trim().isEmpty ? 'Schedule' : s.title.trim();
      if (s.isAllDay) {
        if (targetDay != null) {
          items.add(
            _AgendaItem(
              type: _AgendaItemType.schedule,
              title: title,
              start: _dayKey(effectiveDay),
              end: _dayKey(effectiveDay),
              idSeed: s.id,
              schedule: s,
            ),
          );
        }
        continue;
      }
      final eventStart = s.startAt.toLocal();
      final eventEnd =
          s.endAt?.toLocal() ?? eventStart.add(const Duration(minutes: 30));
      final dayStart = _dayKey(effectiveDay);
      final dayEnd = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
      final start = eventStart.isBefore(dayStart) ? dayStart : eventStart;
      final end = eventEnd.isAfter(dayEnd) ? dayEnd : eventEnd;
      items.add(
        _AgendaItem(
          type: _AgendaItemType.schedule,
          title: title,
          start: start,
          end: end,
          idSeed: s.id,
          schedule: s,
        ),
      );
    }
    for (final t in tasks) {
      final due = t.dueAt?.toLocal();
      if (due == null) continue;
      final title = t.title.trim().isEmpty ? 'Task' : t.title.trim();
      items.add(
        _AgendaItem(
          type: _AgendaItemType.task,
          title: title,
          start: due,
          end: due.add(const Duration(minutes: 30)),
          idSeed: t.id,
          task: t,
        ),
      );
    }
    for (final n in notes) {
      final title = n.note.title.trim().isEmpty ? 'Note' : n.note.title.trim();
      items.add(
        _AgendaItem(
          type: _AgendaItemType.note,
          title: title,
          start: n.fireAt,
          end: n.fireAt.add(const Duration(minutes: 20)),
          idSeed: n.note.id ?? n.fireAt.millisecondsSinceEpoch,
          noteReminder: n,
        ),
      );
    }

    if (includeFocus) {
      items.addAll(_buildFocusBlocks(focusSchedules, focusTasks));
    }

    items.sort((a, b) => a.start.compareTo(b.start));
    return _applyConflicts(items);
  }

  List<_AgendaItem> _buildFocusBlocks(
    List<Schedule> schedules,
    List<Task> tasks,
  ) {
    final focusItems = <_AgendaItem>[];
    final highPriority = tasks
        .where((t) => t.priority == kPriorityHigh && !t.isCompleted)
        .toList();
    if (highPriority.isEmpty) return focusItems;

    final busy = <_TimeRange>[];
    for (final s in schedules) {
      if (s.isAllDay) continue;
      final start = s.startAt.toLocal();
      final end =
          (s.endAt?.toLocal()) ?? start.add(const Duration(minutes: 30));
      busy.add(_TimeRange(start, end));
    }

    final dayStart = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      9,
    );
    final dayEnd = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      17,
    );
    const blockDuration = Duration(minutes: 60);

    for (final task in highPriority.take(2)) {
      DateTime cursor = dayStart;
      DateTime? slotStart;
      while (cursor.add(blockDuration).isBefore(dayEnd) ||
          cursor.add(blockDuration).isAtSameMomentAs(dayEnd)) {
        final candidate = _TimeRange(cursor, cursor.add(blockDuration));
        final overlaps = busy.any((b) => b.overlaps(candidate));
        if (!overlaps) {
          slotStart = cursor;
          break;
        }
        cursor = cursor.add(const Duration(minutes: 30));
      }
      if (slotStart != null) {
        final focusStart = slotStart;
        final focusEnd = focusStart.add(blockDuration);
        busy.add(_TimeRange(focusStart, focusEnd));
        focusItems.add(
          _AgendaItem(
            type: _AgendaItemType.focus,
            title:
                'Focus: ${task.title.trim().isEmpty ? 'Task' : task.title.trim()}',
            start: focusStart,
            end: focusEnd,
            idSeed: task.id * 1000 + focusStart.minute,
            task: task,
          ),
        );
      }
    }
    return focusItems;
  }

  List<_AgendaItem> _applyConflicts(List<_AgendaItem> items) {
    final scheduleItems = items
        .where((i) => i.type == _AgendaItemType.schedule)
        .toList();
    final conflicted = <int>{};
    for (int i = 0; i < scheduleItems.length; i++) {
      for (int j = i + 1; j < scheduleItems.length; j++) {
        final a = scheduleItems[i];
        final b = scheduleItems[j];
        if (a.overlaps(b)) {
          conflicted.add(a.idSeed);
          conflicted.add(b.idSeed);
        }
      }
    }
    if (conflicted.isEmpty) return items;
    return items
        .map(
          (item) =>
              item.type == _AgendaItemType.schedule &&
                  conflicted.contains(item.idSeed)
              ? item.copyWith(hasConflict: true)
              : item,
        )
        .toList();
  }

  String _nextUpcomingLabel(
    BuildContext context,
    List<Schedule> schedules,
    List<Task> tasks,
    List<_NoteReminder> notes,
    List<_AgendaItem> items,
  ) {
    if (items.isEmpty) return 'No upcoming items';
    final now = DateTime.now();
    final isToday = _dayKey(now) == _selectedDay;
    final upcoming = items.where((i) {
      if (!isToday) return true;
      return i.start.isAfter(now);
    }).toList()..sort((a, b) => a.start.compareTo(b.start));
    if (upcoming.isEmpty) return 'No upcoming items';
    final next = upcoming.first;
    final time = TimeOfDay.fromDateTime(next.start).format(context);
    return 'Next: $time · ${next.title}';
  }

  Future<void> _showQuickAddSheet(
    DateTime startLocal, {
    Schedule? schedule,
  }) async {
    final result = await showModalBottomSheet<QuickAddResult>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) =>
          QuickAddScheduleSheet(initialStart: startLocal, schedule: schedule),
    );
    if (result == null) return;
    final startUtc = result.isAllDay
        ? DateTime.utc(result.start.year, result.start.month, result.start.day)
        : result.start.toUtc();
    final endUtc = result.endUtcFor(schedule);
    final reminderAtUtc = result.reminderOffset != null
        ? startUtc.subtract(result.reminderOffset!)
        : schedule?.reminderAt;
    await ref
        .read(scheduleRepoProvider)
        .upsertSchedule(
          id: result.id,
          title: result.title.trim().isEmpty ? 'Schedule' : result.title.trim(),
          description: result.description?.trim().isEmpty == true
              ? null
              : result.description?.trim(),
          startAtUtc: startUtc,
          endAtUtc: endUtc,
          isAllDay: result.isAllDay,
          recurrenceRule: schedule?.recurrenceRule,
          reminderAtUtc: reminderAtUtc,
          notificationId: schedule?.notificationId,
          location: result.location?.trim().isEmpty == true
              ? null
              : result.location?.trim(),
          noteId: result.noteId ?? schedule?.noteId,
        );
    await _loadWeek(_focusedDay);
  }

  Future<void> _handleResize(Schedule schedule, double dragDy) async {
    final startLocal = schedule.startAt.toLocal();
    final currentEnd =
        schedule.endAt?.toLocal() ??
        startLocal.add(const Duration(minutes: 30));
    final deltaMinutes = (dragDy / _hourHeight * 60).round();
    final snappedMinutes = (deltaMinutes / 15).round() * 15;
    var newEndLocal = currentEnd.add(Duration(minutes: snappedMinutes));
    final minEnd = startLocal.add(const Duration(minutes: 15));
    if (newEndLocal.isBefore(minEnd)) {
      newEndLocal = minEnd;
    }
    await ref
        .read(scheduleRepoProvider)
        .upsertSchedule(
          id: schedule.id,
          title: schedule.title,
          description: schedule.description,
          startAtUtc: schedule.startAt,
          endAtUtc: newEndLocal.toUtc(),
          isAllDay: schedule.isAllDay,
          recurrenceRule: schedule.recurrenceRule,
          reminderAtUtc: schedule.reminderAt,
          notificationId: schedule.notificationId,
          noteId: schedule.noteId,
          location: schedule.location,
        );
    await _loadWeek(_focusedDay);
  }

  void _showDetails(BuildContext context, _AgendaItem item) {
    final outerContext = context;
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        if (item.type == _AgendaItemType.schedule) {
          final schedule = item.schedule!;
          final title = schedule.title.trim().isEmpty
              ? 'Schedule'
              : schedule.title.trim();
          final start = schedule.startAt.toLocal();
          final end = schedule.endAt?.toLocal();
          final timeLabel = schedule.isAllDay
              ? 'All day'
              : end == null
              ? TimeOfDay.fromDateTime(start).format(sheetContext)
              : '${TimeOfDay.fromDateTime(start).format(sheetContext)} - '
                    '${TimeOfDay.fromDateTime(end).format(sheetContext)}';
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 16),
                    const SizedBox(width: 6),
                    Text(timeLabel),
                  ],
                ),
                if (schedule.location?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.place, size: 16),
                      const SizedBox(width: 6),
                      Expanded(child: Text(schedule.location!.trim())),
                    ],
                  ),
                ],
                if (schedule.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Text(
                    schedule.description!.trim(),
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await _showQuickAddSheet(
                          schedule.startAt.toLocal(),
                          schedule: schedule,
                        );
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit event'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: sheetContext,
                          animationStyle: AppMotion.reducedMotionOverride(
                            sheetContext,
                          ),
                          builder: (dialogContext) => AlertDialog(
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppRadii.dialogRadius,
                            ),
                            title: const Text('Delete event?'),
                            content: Text(
                              'Are you sure you want to delete "${schedule.title}"?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  shape: const StadiumBorder(),
                                  backgroundColor: Theme.of(
                                    dialogContext,
                                  ).colorScheme.error,
                                  foregroundColor: Theme.of(
                                    dialogContext,
                                  ).colorScheme.onError,
                                ),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                          await ref
                              .read(scheduleRepoProvider)
                              .deleteSchedule(schedule.id);
                          await _loadWeek(_focusedDay);
                          if (outerContext.mounted) {
                            ScaffoldMessenger.of(outerContext).showSnackBar(
                              SnackBar(
                                content: const Text('Event deleted'),
                                behavior: SnackBarBehavior.floating,
                                margin:
                                    AppShellInsets.floatingActionSnackBarMargin(
                                      outerContext,
                                    ),
                              ),
                              snackBarAnimationStyle:
                                  AppMotion.reducedMotionOverride(context),
                            );
                          }
                        }
                      },
                      icon: Icon(Icons.delete_outline, color: colors.error),
                      label: Text(
                        'Delete',
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                    if (schedule.noteId != null)
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Navigator.of(outerContext).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  NotePreviewScreen(noteId: schedule.noteId!),
                            ),
                          );
                        },
                        icon: const Icon(Icons.link),
                        label: const Text('Linked note'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final note = await _pickNote(sheetContext);
                        if (note == null || note.id == null) return;
                        await _linkScheduleNote(schedule, note.id);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                      icon: const Icon(Icons.edit_note_outlined),
                      label: Text(
                        schedule.noteId == null ? 'Link note' : 'Change link',
                      ),
                    ),
                    if (schedule.noteId != null)
                      TextButton(
                        onPressed: () async {
                          await _linkScheduleNote(schedule, null);
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                        child: Text(
                          'Unlink',
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        }
        if (item.type == _AgendaItemType.task) {
          final task = item.task!;
          final due = task.dueAt?.toLocal();
          final timeLabel = due == null
              ? 'No due time'
              : TimeOfDay.fromDateTime(due).format(sheetContext);
          final priorityLabel = _priorityLabel(task.priority);
          final priorityColor = _priorityColor(task.priority, colors);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title.trim().isEmpty ? 'Task' : task.title.trim(),
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.flag_outlined, size: 16),
                    const SizedBox(width: 6),
                    Text(priorityLabel, style: TextStyle(color: priorityColor)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 16),
                    const SizedBox(width: 6),
                    Text(timeLabel),
                  ],
                ),
                if (task.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Text(
                    task.description!.trim(),
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.of(outerContext).push(
                          MaterialPageRoute(
                            builder: (_) => TaskEditorScreen(task: task),
                          ),
                        );
                      },
                      icon: const Icon(Icons.task_alt),
                      label: const Text('Open task'),
                    ),
                    if (task.noteId != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Navigator.of(outerContext).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  NotePreviewScreen(noteId: task.noteId!),
                            ),
                          );
                        },
                        icon: const Icon(Icons.link),
                        label: const Text('Linked note'),
                      ),
                  ],
                ),
              ],
            ),
          );
        }

        if (item.type == _AgendaItemType.focus) {
          final task = item.task;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.center_focus_strong, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      '${TimeOfDay.fromDateTime(item.start).format(sheetContext)} - '
                      '${TimeOfDay.fromDateTime(item.end).format(sheetContext)}',
                    ),
                  ],
                ),
                if (task != null) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      Navigator.of(outerContext).push(
                        MaterialPageRoute(
                          builder: (_) => TaskEditorScreen(task: task),
                        ),
                      );
                    },
                    icon: const Icon(Icons.task_alt),
                    label: const Text('Open task'),
                  ),
                ],
              ],
            ),
          );
        }

        final noteReminder = item.noteReminder!;
        final note = noteReminder.note;
        final timeLabel = TimeOfDay.fromDateTime(
          noteReminder.fireAt,
        ).format(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                note.title.trim().isEmpty ? 'Note' : note.title.trim(),
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.notifications_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text('Reminder at $timeLabel'),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(outerContext).push(
                    MaterialPageRoute(
                      builder: (_) => NotePreviewScreen(noteId: note.id!),
                    ),
                  );
                },
                icon: const Icon(Icons.note_alt_outlined),
                label: const Text('Open note'),
              ),
            ],
          ),
        );
      },
    );
  }

  String _priorityLabel(int priority) {
    if (priority == kPriorityHigh) return 'Critical';
    if (priority == kPriorityLow) return 'Low priority';
    return 'Standard priority';
  }

  Color _priorityColor(int priority, ColorScheme colors) {
    if (priority == kPriorityHigh) return colors.error;
    if (priority == kPriorityLow) return colors.primary;
    return colors.tertiary;
  }

  Future<void> _linkScheduleNote(Schedule schedule, int? noteId) async {
    await ref
        .read(scheduleRepoProvider)
        .upsertSchedule(
          id: schedule.id,
          title: schedule.title,
          description: schedule.description,
          startAtUtc: schedule.startAt,
          endAtUtc: schedule.endAt,
          isAllDay: schedule.isAllDay,
          recurrenceRule: schedule.recurrenceRule,
          reminderAtUtc: schedule.reminderAt,
          notificationId: schedule.notificationId,
          noteId: noteId,
          location: schedule.location,
        );
    await _loadWeek(_focusedDay);
  }

  Future<NoteEntity?> _pickNote(BuildContext context) {
    return showModalBottomSheet<NoteEntity>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) => const _NotePickerSheet(),
    );
  }
}

class _ScheduleDayView extends StatelessWidget {
  const _ScheduleDayView({
    super.key,
    required this.showEmptyStateAction,
    required this.bottomContentInset,
    required this.schedules,
    required this.timelineItems,
    required this.selectedDay,
    required this.startHour,
    required this.endHour,
    required this.onDrop,
    required this.onItemTap,
    required this.onQuickAdd,
    required this.onResize,
    required this.showTimeline,
    required this.onToggleTimeline,
    required this.hasHiddenItems,
    this.onToggleTask,
    this.onAction,
  });

  final bool showEmptyStateAction;
  final double bottomContentInset;
  final List<Schedule> schedules;
  final List<_AgendaItem> timelineItems;
  final DateTime selectedDay;
  final int startHour;
  final int endHour;
  final void Function(Schedule, Offset) onDrop;
  final void Function(BuildContext, _AgendaItem) onItemTap;
  final void Function(DateTime startLocal) onQuickAdd;
  final void Function(Schedule schedule, double dragDy) onResize;
  final bool showTimeline;
  final VoidCallback onToggleTimeline;
  final bool hasHiddenItems;
  final void Function(Task task)? onToggleTask;
  final void Function(BuildContext, _AgendaItem, String action)? onAction;

  static const double _hourHeight = _ScheduleTabState._hourHeight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final allDay = schedules.where((s) => s.isAllDay).toList();
    final totalHours = (endHour - startHour + 1).clamp(1, 24);

    if (allDay.isEmpty && timelineItems.isEmpty) {
      return ScheduleEmptyStateView(
        hasHiddenItems: hasHiddenItems,
        showEmptyStateAction: showEmptyStateAction,
        bottomContentInset: bottomContentInset,
        onQuickAdd: () => onQuickAdd(
          DateTime(selectedDay.year, selectedDay.month, selectedDay.day, 9, 0),
        ),
      );
    }

    if (!showTimeline) {
      return Column(
        children: [
          ScheduleAgendaSectionHeader(
            itemCount: allDay.length + timelineItems.length,
            showTimeline: false,
            onToggleTimeline: onToggleTimeline,
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                0,
                0,
                0,
                16 +
            max(104.0, bottomContentInset) +
            MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final event in allDay)
                  _agendaRow(
                    context,
                    _AgendaItem(
                      type: _AgendaItemType.schedule,
                      title: event.title.trim().isEmpty
                          ? 'Event'
                          : event.title.trim(),
                      start: selectedDay,
                      end: selectedDay,
                      idSeed: event.id,
                      schedule: event,
                    ),
                    allDay: true,
                  ),
                for (final item in timelineItems) _agendaRow(context, item),
              ],
            ),
          ),
        ],
      );
    }

    final isToday = isSameDay(selectedDay, DateTime.now());
    final now = DateTime.now();
    final showNowLine = isToday && now.hour >= startHour && now.hour <= endHour;
    final nowTop = showNowLine
        ? (((now.hour - startHour) * 60.0 + now.minute) / 60.0) * _hourHeight
        : 0.0;

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: onToggleTimeline,
            child: const Text('Agenda'),
          ),
        ),
        if (allDay.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('All Day', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 6),
                _AllDayRow(
                  items: allDay,
                  onTap: (event) => onItemTap(
                    context,
                    _AgendaItem(
                      type: _AgendaItemType.schedule,
                      title: event.title,
                      start: selectedDay,
                      end: selectedDay,
                      idSeed: event.id,
                      schedule: event,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              16 +
            max(104.0, bottomContentInset) +
            MediaQuery.paddingOf(context).bottom,
            ),
            child: SizedBox(
              height: totalHours * _hourHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 56,
                    child: Column(
                      children: [
                        for (int i = 0; i < totalHours; i++)
                          SizedBox(
                            height: _hourHeight,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Text(
                                _hourLabel(context, startHour + i),
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: (details) =>
                          _handleQuickAdd(details.localPosition, totalHours),
                      child: DragTarget<Schedule>(
                        onAcceptWithDetails: (details) {
                          final box = context.findRenderObject() as RenderBox?;
                          final local = box != null
                              ? box.globalToLocal(details.offset)
                              : details.offset;
                          onDrop(details.data, local);
                        },
                        builder: (context, _, __) {
                          return Container(
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Stack(
                              children: [
                                for (int i = 0; i < totalHours; i++)
                                  Positioned(
                                    top: i * _hourHeight,
                                    left: 0,
                                    right: 0,
                                    child: Divider(
                                      height: 1,
                                      color: colors.outlineVariant.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                for (final item in timelineItems)
                                  _TimelineBlock(
                                    item: item,
                                    color: _itemColor(item, colors),
                                    startHour: startHour,
                                    hourHeight: _hourHeight,
                                    onTap: () => onItemTap(context, item),
                                    onResize: item.schedule == null
                                        ? null
                                        : (dy) => onResize(item.schedule!, dy),
                                  ),
                                if (showNowLine)
                                  Positioned(
                                    top: nowTop - 4,
                                    left: 0,
                                    right: 0,
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: colors.error,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        Expanded(
                                          child: Container(
                                            height: 2,
                                            color: colors.error.withValues(
                                              alpha: 0.85,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _agendaRow(
    BuildContext context,
    _AgendaItem item, {
    bool allDay = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final event = item.schedule;
    final task = item.task;

    final String timeLabel;
    final String categoryLabel;
    final Color categoryColor;
    final IconData icon;
    final Color iconColor;
    final Color iconBackgroundColor;
    final String metadataText;
    final bool isTask;
    final bool isCompleted;

    if (item.type == _AgendaItemType.schedule) {
      timeLabel = allDay
          ? 'All day'
          : TimeOfDay.fromDateTime(item.start).format(context);
      categoryLabel = 'EVENT';
      categoryColor = colors.primary;
      icon = Icons.calendar_today_outlined;
      iconColor = colors.primary;
      iconBackgroundColor = colors.primary.withValues(alpha: 0.12);
      isTask = false;
      isCompleted = false;

      final parts = <String>[];
      if (event?.endAt != null && !allDay) {
        final minutes = event!.endAt!.difference(event.startAt).inMinutes;
        if (minutes > 0) parts.add('$minutes min');
      }
      if (event?.location?.trim().isNotEmpty == true) {
        parts.add(event!.location!.trim());
      }
      if (event?.noteId != null) {
        parts.add('Linked note');
      }
      metadataText = parts.join(' · ');
    } else if (item.type == _AgendaItemType.task) {
      timeLabel = TimeOfDay.fromDateTime(item.start).format(context);
      categoryLabel = 'TASK';
      categoryColor = colors.secondary;
      icon = Icons.check_circle_outline;
      iconColor = colors.secondary;
      iconBackgroundColor = colors.secondary.withValues(alpha: 0.14);
      isTask = true;
      isCompleted = task?.isCompleted ?? false;

      final parts = <String>[];
      if (task != null) {
        if (task.priority == kPriorityHigh) {
          parts.add('High priority');
        }
        if (task.noteId != null) {
          parts.add('from Notes');
        }
      }
      metadataText = parts.isEmpty ? 'Action item' : parts.join(' · ');
    } else if (item.type == _AgendaItemType.note) {
      timeLabel = TimeOfDay.fromDateTime(item.start).format(context);
      categoryLabel = 'NOTE REMINDER';
      categoryColor = colors.tertiary;
      icon = Icons.description_outlined;
      iconColor = colors.tertiary;
      iconBackgroundColor = colors.tertiary.withValues(alpha: 0.14);
      isTask = false;
      isCompleted = false;
      metadataText = 'Reminder set for $timeLabel';
    } else {
      timeLabel = TimeOfDay.fromDateTime(item.start).format(context);
      categoryLabel = 'FOCUS';
      categoryColor = colors.primary;
      icon = Icons.center_focus_strong;
      iconColor = colors.primary;
      iconBackgroundColor = colors.primary.withValues(alpha: 0.12);
      isTask = false;
      isCompleted = false;
      metadataText = '60 min focused session';
    }

    return ScheduleAgendaCard(
      title: item.title,
      timeLabel: timeLabel,
      categoryLabel: categoryLabel,
      categoryColor: categoryColor,
      icon: icon,
      iconColor: iconColor,
      iconBackgroundColor: iconBackgroundColor,
      metadataText: metadataText,
      allDay: allDay,
      isTask: isTask,
      isCompleted: isCompleted,
      onToggleCompleted: (isTask && task != null && onToggleTask != null)
          ? () => onToggleTask!(task)
          : null,
      priorityBadge: (isTask && task?.priority == kPriorityHigh)
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFFDAD6),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'High',
                style: TextStyle(
                  color: Color(0xFF93000A),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,

      onTap: () => onItemTap(context, item),
    );
  }

  String _hourLabel(BuildContext context, int hour) {
    final time = TimeOfDay(hour: hour, minute: 0);
    return time.format(context);
  }

  Color _itemColor(_AgendaItem item, ColorScheme colors) {
    if (item.type == _AgendaItemType.task) {
      final task = item.task;
      if (task != null && task.priority == kPriorityHigh) {
        return colors.errorContainer;
      }
      return colors.secondaryContainer;
    }
    if (item.type == _AgendaItemType.note) {
      return colors.tertiaryContainer;
    }
    if (item.type == _AgendaItemType.focus) {
      return colors.surfaceContainerHigh;
    }
    final palette = [
      colors.primaryContainer,
      colors.secondaryContainer,
      colors.tertiaryContainer,
    ];
    return palette[item.idSeed % palette.length];
  }

  void _handleQuickAdd(Offset local, int totalHours) {
    final maxMinutes = max(0, (totalHours * 60) - 15);
    final rawMinutes = (local.dy / _hourHeight * 60).round();
    final snappedMinutes = (rawMinutes / 15).round() * 15;
    final clampedMinutes = snappedMinutes.clamp(0, maxMinutes);
    final base = DateTime(
      selectedDay.year,
      selectedDay.month,
      selectedDay.day,
      startHour,
    );
    final start = base.add(Duration(minutes: clampedMinutes));
    onQuickAdd(start);
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onSelected,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool selected;
  final bool filled;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: FilterChip(
        materialTapTargetSize: MaterialTapTargetSize.padded,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
        selected: selected,
        label: Text(label),
        onSelected: onSelected,
        avatar: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: filled ? color : color.withValues(alpha: 0.9),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

enum _AgendaItemType { schedule, task, note, focus }

class _AgendaItem {
  const _AgendaItem({
    required this.type,
    required this.title,
    required this.start,
    required this.end,
    required this.idSeed,
    this.hasConflict = false,
    this.schedule,
    this.task,
    this.noteReminder,
  });

  final _AgendaItemType type;
  final String title;
  final DateTime start;
  final DateTime end;
  final int idSeed;
  final bool hasConflict;
  final Schedule? schedule;
  final Task? task;
  final _NoteReminder? noteReminder;

  bool overlaps(_AgendaItem other) =>
      start.isBefore(other.end) && end.isAfter(other.start);

  _AgendaItem copyWith({bool? hasConflict}) {
    return _AgendaItem(
      type: type,
      title: title,
      start: start,
      end: end,
      idSeed: idSeed,
      hasConflict: hasConflict ?? this.hasConflict,
      schedule: schedule,
      task: task,
      noteReminder: noteReminder,
    );
  }
}

class _NoteReminder {
  const _NoteReminder({required this.note, required this.fireAt});

  final NoteEntity note;
  final DateTime fireAt;
}

class _TimeRange {
  _TimeRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool overlaps(_TimeRange other) =>
      start.isBefore(other.end) && end.isAfter(other.start);
}

class _TimelineBlock extends StatelessWidget {
  const _TimelineBlock({
    required this.item,
    required this.color,
    required this.startHour,
    required this.hourHeight,
    required this.onTap,
    this.onResize,
  });

  final _AgendaItem item;
  final Color color;
  final int startHour;
  final double hourHeight;
  final VoidCallback onTap;
  final void Function(double dragDy)? onResize;

  static const double _minBlockHeight = _ScheduleTabState._minBlockHeight;

  @override
  Widget build(BuildContext context) {
    final start = item.start;
    final end = item.end;
    final dayStart = DateTime(start.year, start.month, start.day, startHour);
    final duration = end.isAfter(start)
        ? end.difference(start)
        : const Duration(minutes: 30);
    final totalMinutes = duration.inMinutes;
    final minutesFromStart = max(0, start.difference(dayStart).inMinutes);
    final top = minutesFromStart / 60 * hourHeight;
    final height = max(_minBlockHeight, totalMinutes / 60 * hourHeight);
    final title = item.title;
    final foreground = _foregroundColor(context);
    final border = item.type == _AgendaItemType.focus
        ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 1)
        : BorderSide.none;

    final content = _BlockContent(
      title: title,
      timeLabel: _timeLabel(context),
      color: color,
      height: height,
      isDragging: false,
      icon: _itemIcon(),
      typeLabel: _typeLabel(),
      textColor: foreground,
      borderSide: border,
    );

    double dragDy = 0;
    final block = SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: content),
          if (item.hasConflict)
            Positioned(
              top: 6,
              right: 8,
              child: Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          if (onResize != null)
            Positioned(
              bottom: 4,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (_) => dragDy = 0,
                  onVerticalDragUpdate: (details) => dragDy += details.delta.dy,
                  onVerticalDragEnd: (_) {
                    if (dragDy.abs() >= 4) {
                      onResize?.call(dragDy);
                    }
                    dragDy = 0;
                  },
                  child: Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: foreground.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Positioned(
      top: top,
      left: 8,
      right: 8,
      child: item.type == _AgendaItemType.schedule
          ? LongPressDraggable<Schedule>(
              data: item.schedule!,
              axis: Axis.vertical,
              feedback: _BlockContent(
                title: title,
                timeLabel: _timeLabel(context),
                color: color.withValues(alpha: 0.9),
                height: height,
                isDragging: true,
                icon: _itemIcon(),
                typeLabel: _typeLabel(),
                textColor: foreground,
                borderSide: border,
              ),
              childWhenDragging: Opacity(opacity: 0.2, child: block),
              child: GestureDetector(onTap: onTap, child: block),
            )
          : GestureDetector(onTap: onTap, child: block),
    );
  }

  String _timeLabel(BuildContext context) {
    final startLabel = TimeOfDay.fromDateTime(item.start).format(context);
    if ((item.type == _AgendaItemType.schedule ||
            item.type == _AgendaItemType.focus) &&
        item.end.isAfter(item.start)) {
      final endLabel = TimeOfDay.fromDateTime(item.end).format(context);
      return '$startLabel - $endLabel';
    }
    return startLabel;
  }

  IconData _itemIcon() {
    if (item.type == _AgendaItemType.task) {
      final task = item.task;
      if (task != null && task.priority == kPriorityHigh) {
        return Icons.warning_amber_rounded;
      }
      return Icons.check_circle_outline;
    }
    if (item.type == _AgendaItemType.note) {
      return Icons.note_alt_outlined;
    }
    if (item.type == _AgendaItemType.focus) {
      return Icons.center_focus_strong;
    }
    return Icons.event;
  }

  String _typeLabel() {
    switch (item.type) {
      case _AgendaItemType.task:
        return 'Task';
      case _AgendaItemType.note:
        return 'Note';
      case _AgendaItemType.focus:
        return 'Focus';
      case _AgendaItemType.schedule:
        return 'Event';
    }
  }

  Color _foregroundColor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (item.type == _AgendaItemType.task) {
      final task = item.task;
      if (task != null && task.priority == kPriorityHigh) {
        return colors.onErrorContainer;
      }
      return colors.onSecondaryContainer;
    }
    if (item.type == _AgendaItemType.note) {
      return colors.onTertiaryContainer;
    }
    if (item.type == _AgendaItemType.focus) {
      return colors.onSurface;
    }
    return colors.onPrimaryContainer;
  }
}

class _BlockContent extends StatelessWidget {
  const _BlockContent({
    required this.title,
    required this.timeLabel,
    required this.color,
    required this.height,
    required this.isDragging,
    required this.icon,
    required this.typeLabel,
    required this.textColor,
    required this.borderSide,
  });

  final String title;
  final String timeLabel;
  final Color color;
  final double height;
  final bool isDragging;
  final IconData icon;
  final String typeLabel;
  final Color textColor;
  final BorderSide borderSide;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      elevation: isDragging ? 6 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: borderSide,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 60;
              final tight = constraints.maxHeight < 48;
              final padding = compact
                  ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                  : const EdgeInsets.symmetric(horizontal: 10, vertical: 6);
              final titleLines = tight ? 1 : 2;
              return Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!compact && constraints.maxHeight >= 72)
                      Row(
                        children: [
                          Icon(icon, size: 14, color: textColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              typeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: textColor.withValues(alpha: 0.9),
                                  ),
                            ),
                          ),
                        ],
                      ),
                    if (!compact && constraints.maxHeight >= 72)
                      const SizedBox(height: 2),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: titleLines,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                    if (!tight && constraints.maxHeight >= 52) ...[
                      const SizedBox(height: 2),
                      Flexible(
                        child: Text(
                          timeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: textColor.withValues(alpha: 0.8),
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HourRange {
  const _HourRange(this.start, this.end);

  final int start;
  final int end;
}

class _AllDayRow extends StatelessWidget {
  const _AllDayRow({required this.items, required this.onTap});

  final List<Schedule> items;
  final ValueChanged<Schedule> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxChips = max(1, (constraints.maxWidth / 140).floor());
        final visibleCount = min(maxChips, items.length);
        final remaining = items.length - visibleCount;
        return Row(
          children: [
            for (int i = 0; i < visibleCount; i++) ...[
              _AllDayChip(
                onTap: () => onTap(items[i]),
                label: items[i].title.trim().isEmpty
                    ? 'Schedule'
                    : items[i].title.trim(),
              ),
              if (i != visibleCount - 1) const SizedBox(width: 8),
            ],
            if (remaining > 0) ...[
              if (visibleCount > 0) const SizedBox(width: 8),
              ActionChip(
                label: Text('+$remaining more'),
                backgroundColor: colors.surfaceContainerHighest,
                onPressed: () => _showAllDaySheet(context, items),
              ),
            ],
          ],
        );
      },
    );
  }

  void _showAllDaySheet(BuildContext context, List<Schedule> items) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Text(
              'All day',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final s in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(
                  s.title.trim().isEmpty ? 'Schedule' : s.title.trim(),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onTap(s);
                },
              ),
          ],
        );
      },
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ActionChip(
      onPressed: onTap,
      label: Text(label, overflow: TextOverflow.ellipsis),
      backgroundColor: colors.primaryContainer.withValues(alpha: 0.6),
    );
  }
}

class QuickAddResult {
  const QuickAddResult({
    this.id,
    required this.title,
    this.description,
    required this.start,
    required this.duration,
    required this.isAllDay,
    this.location,
    this.noteId,
    this.reminderOffset,
  });

  final int? id;
  final String title;
  final String? description;
  final DateTime start;
  final Duration duration;
  final bool isAllDay;
  final String? location;
  final int? noteId;
  final Duration? reminderOffset;

  DateTime endUtcFor(Schedule? original) {
    if (!isAllDay) return start.add(duration).toUtc();
    final startDay = DateTime.utc(start.year, start.month, start.day);
    if (original == null || !original.isAllDay || original.endAt == null) {
      return DateTime.utc(startDay.year, startDay.month, startDay.day + 1);
    }
    final originalStart = original.startAt.toUtc();
    final originalEnd = original.endAt!.toUtc();
    final days =
        DateTime.utc(originalEnd.year, originalEnd.month, originalEnd.day)
            .difference(
              DateTime.utc(
                originalStart.year,
                originalStart.month,
                originalStart.day,
              ),
            )
            .inDays;
    return DateTime.utc(startDay.year, startDay.month, startDay.day + max(1, days));
  }
}

class QuickAddScheduleSheet extends StatefulWidget {
  const QuickAddScheduleSheet({
    super.key,
    required this.initialStart,
    this.schedule,
  });

  final DateTime initialStart;
  final Schedule? schedule;

  @override
  State<QuickAddScheduleSheet> createState() => _QuickAddScheduleSheetState();
}

class _QuickAddScheduleSheetState extends State<QuickAddScheduleSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _descriptionCtrl;
  late DateTime _start;
  late bool _allDay;
  late int _durationMinutes;
  Duration? _reminderOffset;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final s = widget.schedule;
    _titleCtrl = TextEditingController(text: s?.title ?? '');
    _locationCtrl = TextEditingController(text: s?.location ?? '');
    _descriptionCtrl = TextEditingController(text: s?.description ?? '');
    _start = s == null
        ? widget.initialStart
        : s.isAllDay
        ? DateTime(
            s.startAt.toUtc().year,
            s.startAt.toUtc().month,
            s.startAt.toUtc().day,
          )
        : s.startAt.toLocal();
    _allDay = s?.isAllDay ?? false;
    if (s?.endAt != null && s!.endAt!.isAfter(s.startAt)) {
      _durationMinutes = s.endAt!.difference(s.startAt).inMinutes;
    } else {
      _durationMinutes = 30;
    }
    if (s?.reminderAt != null) {
      final diff = s!.startAt.difference(s.reminderAt!);
      _reminderOffset = diff.isNegative ? Duration.zero : diff;
    } else {
      _reminderOffset = const Duration(minutes: 15);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showMotionAwareDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _start = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _start.hour,
        _start.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showMotionAwareTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (picked == null) return;
    setState(() {
      _start = DateTime(
        _start.year,
        _start.month,
        _start.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _save() {
    if (_isSaving) return;
    final title = _titleCtrl.text.trim().isEmpty
        ? 'Schedule'
        : _titleCtrl.text.trim();
    if (!_allDay && _durationMinutes <= 0) {
      setState(() {
        _errorMessage = 'Duration must be greater than zero.';
      });
      return;
    }

    _isSaving = true;
    Navigator.of(context).pop(
      QuickAddResult(
        id: widget.schedule?.id,
        title: title,
        description: _descriptionCtrl.text.trim().isEmpty
            ? null
            : _descriptionCtrl.text.trim(),
        start: _start,
        duration: Duration(minutes: _durationMinutes),
        isAllDay: _allDay,
        location: _locationCtrl.text.trim().isEmpty
            ? null
            : _locationCtrl.text.trim(),
        noteId: widget.schedule?.noteId,
        reminderOffset: _reminderOffset,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isEditing = widget.schedule != null;

    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEditing ? 'Edit event' : 'Create event',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Title',
                  hintText: 'Event title',
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: 'Location',
                  hintText: 'Location (optional)',
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _descriptionCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Description',
                  hintText: 'Description or notes (optional)',
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event_outlined),
                      title: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(_start),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!_allDay)
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule_outlined),
                        title: Text(
                          TimeOfDay.fromDateTime(_start).format(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: _pickTime,
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  Switch.adaptive(
                    value: _allDay,
                    onChanged: (v) => setState(() => _allDay = v),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'All day',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              if (!_allDay) ...[
                const SizedBox(height: 6),
                Text('Duration', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final minutes in const [15, 30, 45, 60, 90, 120])
                      ChoiceChip(
                        selected: _durationMinutes == minutes,
                        label: Text('${minutes}m'),
                        onSelected: (_) =>
                            setState(() => _durationMinutes = minutes),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              DropdownButtonFormField<Duration?>(
                initialValue: _reminderOffset,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Reminder',
                  prefixIcon: const Icon(Icons.notifications_outlined, size: 20),
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: null, child: Text('None')),
                  DropdownMenuItem(value: Duration.zero, child: Text('At time of event')),
                  DropdownMenuItem(value: Duration(minutes: 5), child: Text('5 minutes before')),
                  DropdownMenuItem(value: Duration(minutes: 15), child: Text('15 minutes before')),
                  DropdownMenuItem(value: Duration(minutes: 30), child: Text('30 minutes before')),
                  DropdownMenuItem(value: Duration(hours: 1), child: Text('1 hour before')),
                  DropdownMenuItem(value: Duration(days: 1), child: Text('1 day before')),
                ],
                onChanged: (val) => setState(() => _reminderOffset = val),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: colors.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(
                        isEditing ? 'Save changes' : 'Create event',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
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

class _NotePickerSheet extends ConsumerStatefulWidget {
  const _NotePickerSheet();

  @override
  ConsumerState<_NotePickerSheet> createState() => _NotePickerSheetState();
}

class _NotePickerSheetState extends ConsumerState<_NotePickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  Future<List<NoteEntity>>? _notesFuture;

  @override
  void initState() {
    super.initState();
    _notesFuture = _loadNotes('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<List<NoteEntity>> _loadNotes(String query) {
    final repo = ref.read(noteRepoProvider);
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return repo.listNotes();
    }
    return repo.searchNotes(trimmed);
  }

  void _onSearchChanged(String value) {
    setState(() {
      _notesFuture = _loadNotes(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search notes',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchCtrl.text.trim().isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchCtrl.clear();
                              _onSearchChanged('');
                            },
                          ),
                    filled: true,
                    fillColor: colors.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<NoteEntity>>(
                  future: _notesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return const Center(child: Text('Unable to load notes.'));
                    }
                    final notes = snapshot.data ?? [];
                    if (notes.isEmpty) {
                      return Center(
                        child: Text(
                          _searchCtrl.text.trim().isEmpty
                              ? 'No notes yet.'
                              : 'No matching notes.',
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: notes.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        final title = note.title.trim().isEmpty
                            ? 'Untitled note'
                            : note.title.trim();
                        return ListTile(
                          leading: const Icon(Icons.note_alt_outlined),
                          title: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, note),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _MonthAgendaView extends StatelessWidget {
  const _MonthAgendaView({
    super.key,
    required this.focusedMonth,
    required this.dayGroups,
    required this.bottomContentInset,
    required this.showEmptyStateAction,
    required this.hasHiddenItems,
    required this.onQuickAdd,
    required this.onItemTap,
    this.onToggleTask,
    required this.onAction,
  });

  final DateTime focusedMonth;
  final List<MapEntry<DateTime, List<_AgendaItem>>> dayGroups;
  final double bottomContentInset;
  final bool showEmptyStateAction;
  final bool hasHiddenItems;
  final VoidCallback onQuickAdd;
  final void Function(BuildContext, _AgendaItem) onItemTap;
  final void Function(Task task)? onToggleTask;
  final void Function(BuildContext, _AgendaItem, String action) onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (dayGroups.isEmpty) {
      return ScheduleEmptyStateView(
        hasHiddenItems: hasHiddenItems,
        showEmptyStateAction: showEmptyStateAction,
        bottomContentInset: bottomContentInset,
        onQuickAdd: onQuickAdd,
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        0,
        4,
        0,
        16 +
            max(104.0, bottomContentInset) +
            MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: dayGroups.length,
      itemBuilder: (context, groupIndex) {
        final entry = dayGroups[groupIndex];
        final day = entry.key;
        final items = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormat('EEE, MMM d').format(day),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                      fontSize: 14.5,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${items.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final item in items)
              _buildAgendaCard(context, item, colors),
          ],
        );
      },
    );
  }

  Widget _buildAgendaCard(BuildContext context, _AgendaItem item, ColorScheme colors) {
    final event = item.schedule;
    final task = item.task;
    final bool isTask = item.type == _AgendaItemType.task;
    final bool isCompleted = task?.isCompleted ?? false;
    final bool isHighPriority = task?.priority == kPriorityHigh;

    final String timeLabel;
    final String categoryLabel;
    final Color categoryColor;
    final IconData icon;
    final Color iconColor;
    final Color iconBackgroundColor;
    final String metadataText;

    if (item.type == _AgendaItemType.schedule) {
      final allDay = event?.isAllDay ?? false;
      timeLabel = allDay
          ? 'All day'
          : event?.endAt != null
              ? '${TimeOfDay.fromDateTime(item.start).format(context)} - ${TimeOfDay.fromDateTime(item.end).format(context)}'
              : TimeOfDay.fromDateTime(item.start).format(context);
      categoryLabel = 'EVENT';
      categoryColor = colors.primary;
      icon = Icons.calendar_today_outlined;
      iconColor = colors.primary;
      iconBackgroundColor = colors.primary.withValues(alpha: 0.12);
      final parts = <String>[];
      if (event?.location?.trim().isNotEmpty == true) parts.add(event!.location!.trim());
      if (event?.noteId != null) parts.add('Linked note');
      metadataText = parts.join(' · ');
    } else if (item.type == _AgendaItemType.task) {
      timeLabel = 'Due ${TimeOfDay.fromDateTime(item.start).format(context)}';
      categoryLabel = 'TASK';
      categoryColor = colors.secondary;
      icon = Icons.check_circle_outline;
      iconColor = colors.secondary;
      iconBackgroundColor = colors.secondary.withValues(alpha: 0.14);
      final parts = <String>[];
      if (isHighPriority) parts.add('High priority');
      if (task?.noteId != null) parts.add('from Notes');
      metadataText = parts.isEmpty ? 'Action item' : parts.join(' · ');
    } else {
      timeLabel = 'Reminder · ${TimeOfDay.fromDateTime(item.start).format(context)}';
      categoryLabel = 'NOTE REMINDER';
      categoryColor = colors.tertiary;
      icon = Icons.description_outlined;
      iconColor = colors.tertiary;
      iconBackgroundColor = colors.tertiary.withValues(alpha: 0.14);
      metadataText = 'Note reminder';
    }

    return ScheduleAgendaCard(
      title: item.title,
      timeLabel: timeLabel,
      categoryLabel: categoryLabel,
      categoryColor: categoryColor,
      icon: icon,
      iconColor: iconColor,
      iconBackgroundColor: iconBackgroundColor,
      metadataText: metadataText,
      allDay: event?.isAllDay ?? false,
      isTask: isTask,
      isCompleted: isCompleted,
      onToggleCompleted: (isTask && task != null && onToggleTask != null)
          ? () => onToggleTask!(task)
          : null,
      priorityBadge: (isTask && isHighPriority)
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFFDAD6),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'High',
                style: TextStyle(
                  color: Color(0xFF93000A),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,
      trailing: PopupMenuButton<String>(
        icon: Icon(Icons.more_vert, size: 20, color: colors.onSurfaceVariant),
        tooltip: 'More actions',
        onSelected: (action) => onAction(context, item, action),
        itemBuilder: (ctx) => [
          if (item.type == _AgendaItemType.schedule) ...[
            const PopupMenuItem(value: 'edit', child: Text('Edit event')),
            const PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
            const PopupMenuItem(value: 'delete', child: Text('Delete event')),
          ] else if (item.type == _AgendaItemType.task) ...[
            PopupMenuItem(
              value: 'toggle',
              child: Text(isCompleted ? 'Reopen task' : 'Mark completed'),
            ),
            const PopupMenuItem(value: 'delete', child: Text('Delete task')),
          ] else ...[
            const PopupMenuItem(value: 'open_note', child: Text('View note')),
            const PopupMenuItem(value: 'delete', child: Text('Remove reminder')),
          ],
        ],
      ),
      onTap: () => onItemTap(context, item),
    );
  }
}

class _ScheduleListView extends StatelessWidget {
  const _ScheduleListView({
    super.key,
    required this.focusedMonth,
    required this.items,
    required this.bottomContentInset,
    required this.showEmptyStateAction,
    required this.hasHiddenItems,
    required this.onQuickAdd,
    required this.onItemTap,
    this.onToggleTask,
    required this.onAction,
  });

  final DateTime focusedMonth;
  final List<_AgendaItem> items;
  final double bottomContentInset;
  final bool showEmptyStateAction;
  final bool hasHiddenItems;
  final VoidCallback onQuickAdd;
  final void Function(BuildContext, _AgendaItem) onItemTap;
  final void Function(Task task)? onToggleTask;
  final void Function(BuildContext, _AgendaItem, String action) onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return ScheduleEmptyStateView(
        hasHiddenItems: hasHiddenItems,
        showEmptyStateAction: showEmptyStateAction,
        bottomContentInset: bottomContentInset,
        onQuickAdd: onQuickAdd,
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        0,
        4,
        0,
        16 +
            max(104.0, bottomContentInset) +
            MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final event = item.schedule;
        final task = item.task;
        final bool isTask = item.type == _AgendaItemType.task;
        final bool isCompleted = task?.isCompleted ?? false;
        final bool isHighPriority = task?.priority == kPriorityHigh;

        final datePrefix = DateFormat('EEE, MMM d').format(item.start);
        final String timeLabel;
        final String categoryLabel;
        final Color categoryColor;
        final IconData icon;
        final Color iconColor;
        final Color iconBackgroundColor;
        final String metadataText;

        if (item.type == _AgendaItemType.schedule) {
          final allDay = event?.isAllDay ?? false;
          timeLabel = allDay
              ? '$datePrefix · All day'
              : '$datePrefix, ${TimeOfDay.fromDateTime(item.start).format(context)}';
          categoryLabel = 'EVENT';
          categoryColor = colors.primary;
          icon = Icons.calendar_today_outlined;
          iconColor = colors.primary;
          iconBackgroundColor = colors.primary.withValues(alpha: 0.12);
          final parts = <String>[];
          if (event?.location?.trim().isNotEmpty == true) parts.add(event!.location!.trim());
          if (event?.noteId != null) parts.add('Linked note');
          metadataText = parts.join(' · ');
        } else if (item.type == _AgendaItemType.task) {
          timeLabel = '$datePrefix, ${TimeOfDay.fromDateTime(item.start).format(context)}';
          categoryLabel = 'TASK';
          categoryColor = colors.secondary;
          icon = Icons.check_circle_outline;
          iconColor = colors.secondary;
          iconBackgroundColor = colors.secondary.withValues(alpha: 0.14);
          final parts = <String>[];
          if (isHighPriority) parts.add('High priority');
          if (task?.noteId != null) parts.add('from Notes');
          metadataText = parts.isEmpty ? 'Action item' : parts.join(' · ');
        } else {
          timeLabel = '$datePrefix, ${TimeOfDay.fromDateTime(item.start).format(context)}';
          categoryLabel = 'NOTE REMINDER';
          categoryColor = colors.tertiary;
          icon = Icons.description_outlined;
          iconColor = colors.tertiary;
          iconBackgroundColor = colors.tertiary.withValues(alpha: 0.14);
          metadataText = 'Note reminder';
        }

        return ScheduleAgendaCard(
          title: item.title,
          timeLabel: timeLabel,
          categoryLabel: categoryLabel,
          categoryColor: categoryColor,
          icon: icon,
          iconColor: iconColor,
          iconBackgroundColor: iconBackgroundColor,
          metadataText: metadataText,
          allDay: event?.isAllDay ?? false,
          isTask: isTask,
          isCompleted: isCompleted,
          onToggleCompleted: (isTask && task != null && onToggleTask != null)
              ? () => onToggleTask!(task)
              : null,
          priorityBadge: (isTask && isHighPriority)
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFDAD6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'High',
                    style: TextStyle(
                      color: Color(0xFF93000A),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : null,
          trailing: PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, size: 20, color: colors.onSurfaceVariant),
            tooltip: 'More actions',
            onSelected: (action) => onAction(context, item, action),
            itemBuilder: (ctx) => [
              if (item.type == _AgendaItemType.schedule) ...[
                const PopupMenuItem(value: 'edit', child: Text('Edit event')),
                const PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
                const PopupMenuItem(value: 'delete', child: Text('Delete event')),
              ] else if (item.type == _AgendaItemType.task) ...[
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(isCompleted ? 'Reopen task' : 'Mark completed'),
                ),
                const PopupMenuItem(value: 'delete', child: Text('Delete task')),
              ] else ...[
                const PopupMenuItem(value: 'open_note', child: Text('View note')),
                const PopupMenuItem(value: 'delete', child: Text('Remove reminder')),
              ],
            ],
          ),
          onTap: () => onItemTap(context, item),
        );
      },
    );
  }
}
