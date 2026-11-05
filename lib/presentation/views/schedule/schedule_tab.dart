import 'dart:async';
import 'dart:math';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/constants/app_tokens.dart';

import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/di.dart';
import '../../view_models/tasks_vm.dart';
import '../note_preview/note_preview_screen.dart';
import '../tasks/task_editor_screen.dart';

class ScheduleTab extends ConsumerStatefulWidget {
  const ScheduleTab({
    super.key,
    this.initialDay,
    this.showLocalCreationActions = true,
  });

  /// Local calendar day to display; defaults to today for normal navigation.
  final DateTime? initialDay;

  /// The shared app shell provides its own contextual event action.
  final bool showLocalCreationActions;

  @override
  ConsumerState<ScheduleTab> createState() => _ScheduleTabState();
}

enum _ScheduleViewMode { today, week }

class _ScheduleTabState extends ConsumerState<ScheduleTab> {
  static const int _startHour = 6;
  static const int _endHour = 22;
  static const double _hourHeight = 64;
  static const double _minBlockHeight = 44;

  StreamSubscription<void>? _workspaceChanges;
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  Map<DateTime, List<Schedule>> _weekSchedules = {};
  Map<DateTime, List<_NoteReminder>> _weekNoteReminders = {};
  bool _loading = false;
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
    _focusedDay = widget.initialDay ?? DateTime.now();
    _selectedDay = _dayKey(_focusedDay);
    _loadWeek(_focusedDay);
    _workspaceChanges=ref.read(noteRepoProvider).changes.listen((_) {
      if(mounted) { _loadWeek(_focusedDay); }
    });
  }

  @override
  void dispose() { _workspaceChanges?.cancel();super.dispose(); }

  Future<void> _loadWeek(DateTime day) async {
    setState(() => _loading = true);
    final start = _startOfWeek(day);
    final end = start.add(const Duration(days: 7));
    final scheduleRepo = ref.read(scheduleRepoProvider);
    final reminderRepo = ref.read(reminderRepoProvider);
    final noteRepo = ref.read(noteRepoProvider);
    final results = await Future.wait([
      scheduleRepo.betweenUtc(start.toUtc(), end.toUtc()),
      reminderRepo.betweenUtc(
        startUtc: start.toUtc(),
        endUtc: end.toUtc(),
        ownerType: 'note',
      ),
    ]);
    final schedules = results[0] as List<Schedule>;
    final reminders = results[1] as List<Reminder>;
    final scheduleMap = <DateTime, List<Schedule>>{};
    for (final s in schedules) {
      final local = s.startAt.toLocal();
      final key = _dayKey(local);
      scheduleMap.putIfAbsent(key, () => []).add(s);
    }

    final noteIds = reminders.map((r) => r.ownerId).toSet().toList();
    // Display-only path: summaries are redacted for locked notes and never
    // throw. Full content requires per-note authorization and must not be read
    // just to render a calendar marker.
    final notes = await Future.wait(noteIds.map(noteRepo.getNoteSummary));
    final notesById = <int, NoteEntity>{};
    for (int i = 0; i < noteIds.length; i++) {
      final note = notes[i];
      if (note != null && note.id != null) {
        notesById[noteIds[i]] = note;
      }
    }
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
    if (!mounted) return;
    setState(() {
      _weekSchedules = scheduleMap;
      _weekNoteReminders = noteMap;
      _loading = false;
    });
  }

  DateTime _startOfWeek(DateTime day) {
    final local = _dayKey(day);
    final delta = local.weekday - DateTime.monday;
    return local.subtract(Duration(days: delta));
  }

  DateTime _dayKey(DateTime day) => DateTime(day.year, day.month, day.day);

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
      latest = max(latest, item.end.hour);
    }
    var startHour = max(0, earliest - 1);
    var endHour = min(23, latest + 1);
    if (endHour <= startHour) {
      endHour = min(23, startHour + 1);
    }
    return _HourRange(startHour, endHour);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tasksVm = ref.watch(tasksVmProvider);
    final allTasks = tasksVm.allTasks;
    final daySchedules =
        _showSchedules ? _eventsForDay(_selectedDay) : const <Schedule>[];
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
    final dayNotes =
        _showNotes ? _noteRemindersForDay(_selectedDay) : const <_NoteReminder>[];
    final timelineItems = _buildTimelineItems(
      schedules: daySchedules,
      tasks: dayTasks,
      notes: dayNotes,
      includeFocus: _showFocus,
      focusTasks: focusTasks,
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
          _tasksForDay(
            day,
            allTasks,
            includeCompleted: !_hideCompletedTasks,
          ),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Schedule',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(width: 4),
                        if (widget.showLocalCreationActions)
                          IconButton(
                            tooltip: 'Create event',
                            icon: const Icon(Icons.add_circle_outline, size: 20),
                            onPressed: () => _showQuickAddSheet(DateTime(
                              _selectedDay.year,
                              _selectedDay.month,
                              _selectedDay.day,
                              DateTime.now().hour,
                            )),
                          ),
                      ],
                    ),
                    SegmentedButton<_ScheduleViewMode>(
                      segments: const [
                        ButtonSegment(
                          value: _ScheduleViewMode.today,
                          label: Text('Today'),
                          icon: Icon(Icons.today_outlined),
                        ),
                        ButtonSegment(
                          value: _ScheduleViewMode.week,
                          label: Text('Week'),
                          icon: Icon(Icons.calendar_view_week_outlined),
                        ),
                      ],
                      selected: {_viewMode},
                      onSelectionChanged: (value) {
                        setState(() {
                          _viewMode = value.first;
                          if (_viewMode == _ScheduleViewMode.today) {
                            final now = DateTime.now();
                            _selectedDay = _dayKey(now);
                            _focusedDay = _selectedDay;
                          }
                        });
                        _loadWeek(_focusedDay);
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                child: TableCalendar(
                  focusedDay: _focusedDay,
                  firstDay: DateTime.utc(2020),
                  lastDay: DateTime.utc(2030),
                  formatAnimationDuration:
                      AppMotion.effective(context, AppMotion.fast),
                  pageAnimationDuration:
                      AppMotion.effective(context, AppMotion.medium),
                  calendarFormat: CalendarFormat.week,
                  daysOfWeekHeight:
                      max(24, MediaQuery.textScalerOf(context).scale(14) + 8),
                  availableGestures: _viewMode == _ScheduleViewMode.week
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
                    markerBuilder: (context, day, events) {
                      if (events.isEmpty) return const SizedBox.shrink();
                      final markers = <Color>[];
                      for (final e in events) {
                        if (e is Schedule) {
                          markers.add(colors.primary);
                        } else if (e is Task) {
                          markers.add(
                            e.priority == kPriorityHigh
                                ? colors.error
                                : colors.secondary,
                          );
                        } else if (e is _NoteReminder) {
                          markers.add(colors.tertiary);
                        }
                      }
                      final unique = <Color>[];
                      for (final c in markers) {
                        if (unique.contains(c)) continue;
                        unique.add(c);
                      }
                      return Align(
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final c in unique.take(3))
                              Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1.5),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                    color: c, shape: BoxShape.circle),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  enabledDayPredicate: _viewMode == _ScheduleViewMode.week
                      ? null
                      : (day) => isSameDay(day, _selectedDay),
                  onDaySelected: (selectedDay, focusedDay) {
                    if (_viewMode != _ScheduleViewMode.week) return;
                    setState(() {
                      _selectedDay = _dayKey(selectedDay);
                      _focusedDay = focusedDay;
                    });
                  },
                  onPageChanged: (focusedDay) {
                    if (_viewMode != _ScheduleViewMode.week) return;
                    _focusedDay = focusedDay;
                    _loadWeek(focusedDay);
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
                    defaultTextStyle: TextStyle(
                      color: colors.onSurface,
                    ),
                    outsideTextStyle: TextStyle(
                      color: colors.onSurfaceVariant,
                    ),
                    disabledTextStyle: TextStyle(
                      color: colors.onSurfaceVariant,
                    ),
                    weekendTextStyle: TextStyle(
                      color: colors.onSurface,
                    ),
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: Row(
                  children: [
                    _LegendChip(
                      label: daySchedules.isEmpty
                          ? 'Events'
                          : 'Events (${daySchedules.length})',
                      color: colors.primary,
                      selected: _showSchedules,
                      onSelected: (v) => setState(() => _showSchedules = v),
                    ),
                    const SizedBox(width: 8),
                    _LegendChip(
                      label:
                          dayTasks.isEmpty ? 'Tasks' : 'Tasks (${dayTasks.length})',
                      color: colors.secondary,
                      selected: _showTasks,
                      onSelected: (v) => setState(() => _showTasks = v),
                    ),
                    const SizedBox(width: 8),
                    _LegendChip(
                      label: dayNotes.isEmpty
                          ? 'Reminders'
                          : 'Reminders (${dayNotes.length})',
                      color: colors.tertiary,
                      selected: _showNotes,
                      onSelected: (v) => setState(() => _showNotes = v),
                    ),
                    const SizedBox(width: 8),
                    _LegendChip(
                      label: focusTasks.isEmpty
                          ? 'Focus'
                          : 'Focus (${focusTasks.length})',
                      color: colors.primaryContainer,
                      selected: _showFocus,
                      onSelected: (v) => setState(() => _showFocus = v),
                      filled: true,
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadii.smRadius,
                      ),
                      label: const Text('Hide completed'),
                      selected: _hideCompletedTasks,
                      onSelected: (v) =>
                          setState(() => _hideCompletedTasks = v),
                    ),
                  ],
                ),
              ),
              if (_nextUpcomingLabel(
                      context, daySchedules, dayTasks, dayNotes, timelineItems) !=
                  'No upcoming items')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(
                    children: [
                      Icon(Icons.upcoming_outlined,
                          size: 14, color: colors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _nextUpcomingLabel(context, daySchedules, dayTasks,
                              dayNotes, timelineItems),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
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
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _ScheduleDayView(
                    key: ValueKey(_dayKey(_selectedDay)),
                    showEmptyStateAction: widget.showLocalCreationActions,
                    schedules: daySchedules,
                    timelineItems: timelineItems,
                    selectedDay: _selectedDay,
                    startHour: _rangeStartHour,
                    endHour: _rangeEndHour,
                    onDrop: _handleDrop,
                    onItemTap: _showDetails,
                    onQuickAdd: _showQuickAddSheet,
                    onResize: _handleResize,
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleDrop(Schedule schedule, Offset local) async {
    final durationMinutes = _durationMinutes(schedule);
    final maxStartMinutes =
        max(0, ((_rangeEndHour - _rangeStartHour + 1) * 60) - durationMinutes);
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
        duration: const Duration(seconds: 2),
      ),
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
    final reminderAtUtc =
        schedule.reminderAt?.toLocal().add(delta).toUtc();
    await ref.read(scheduleRepoProvider).upsertSchedule(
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
  }) {
    final items = <_AgendaItem>[];
    for (final s in schedules) {
      if (s.isAllDay) continue;
      final title = s.title.trim().isEmpty ? 'Schedule' : s.title.trim();
      final start = s.startAt.toLocal();
      final end =
          (s.endAt?.toLocal()) ?? start.add(const Duration(minutes: 30));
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
      final title = n.note.title.trim().isEmpty
          ? 'Note'
          : n.note.title.trim();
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
      items.addAll(_buildFocusBlocks(schedules, focusTasks));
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
      final end = (s.endAt?.toLocal()) ??
          start.add(const Duration(minutes: 30));
      busy.add(_TimeRange(start, end));
    }

    final dayStart =
        DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day, 9);
    final dayEnd =
        DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day, 17);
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
            title: 'Focus: ${task.title.trim().isEmpty ? 'Task' : task.title.trim()}',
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
    final scheduleItems =
        items.where((i) => i.type == _AgendaItemType.schedule).toList();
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
          (item) => item.type == _AgendaItemType.schedule &&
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
    }).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (upcoming.isEmpty) return 'No upcoming items';
    final next = upcoming.first;
    final time = TimeOfDay.fromDateTime(next.start).format(context);
    return 'Next: $time · ${next.title}';
  }

  Future<void> _showQuickAddSheet(DateTime startLocal, {Schedule? schedule}) async {
    final result = await showModalBottomSheet<QuickAddResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius),
      builder: (_) => QuickAddScheduleSheet(
        initialStart: startLocal,
        schedule: schedule,
      ),
    );
    if (result == null) return;
    final startUtc = result.isAllDay
        ? DateTime.utc(
            result.start.year,
            result.start.month,
            result.start.day,
          )
        : result.start.toUtc();
    final endUtc = result.isAllDay
        ? DateTime.utc(
            result.start.year,
            result.start.month,
            result.start.day,
          ).add(const Duration(days: 1))
        : result.start.add(result.duration).toUtc();
    await ref.read(scheduleRepoProvider).upsertSchedule(
          id: result.id,
          title: result.title.trim().isEmpty ? 'Schedule' : result.title.trim(),
          description: result.description?.trim().isEmpty == true
              ? null
              : result.description?.trim(),
          startAtUtc: startUtc,
          endAtUtc: endUtc,
          isAllDay: result.isAllDay,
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
        schedule.endAt?.toLocal() ?? startLocal.add(const Duration(minutes: 30));
    final deltaMinutes = (dragDy / _hourHeight * 60).round();
    final snappedMinutes = (deltaMinutes / 15).round() * 15;
    var newEndLocal = currentEnd.add(Duration(minutes: snappedMinutes));
    final minEnd = startLocal.add(const Duration(minutes: 15));
    if (newEndLocal.isBefore(minEnd)) {
      newEndLocal = minEnd;
    }
    await ref.read(scheduleRepoProvider).upsertSchedule(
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
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius),
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        if (item.type == _AgendaItemType.schedule) {
          final schedule = item.schedule!;
          final title = schedule.title.trim().isEmpty
              ? 'Schedule'
              : schedule.title.trim();
          final start = schedule.startAt.toLocal();
          final end = schedule.endAt?.toLocal();
          final timeLabel = end == null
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
                          builder: (dialogContext) => AlertDialog(
                            shape: const RoundedRectangleBorder(borderRadius: AppRadii.dialogRadius),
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
                                  backgroundColor:
                                      Theme.of(dialogContext).colorScheme.error,
                                  foregroundColor: Theme.of(dialogContext)
                                      .colorScheme
                                      .onError,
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
                              const SnackBar(content: Text('Event deleted')),
                            );
                          }
                        }
                      },
                      icon: Icon(Icons.delete_outline, color: colors.error),
                      label:
                          Text('Delete', style: TextStyle(color: colors.error)),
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
                        schedule.noteId == null
                            ? 'Link note'
                            : 'Change link',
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
                    Text(
                      priorityLabel,
                      style: TextStyle(color: priorityColor),
                    ),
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
        final timeLabel =
            TimeOfDay.fromDateTime(noteReminder.fireAt).format(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                note.title.trim().isEmpty ? 'Note' : note.title.trim(),
                style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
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
                      builder: (_) => NotePreviewScreen(
                        noteId: note.id!,
                      ),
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
    await ref.read(scheduleRepoProvider).upsertSchedule(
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
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius),
      builder: (_) => const _NotePickerSheet(),
    );
  }
}

class _ScheduleDayView extends StatelessWidget {
  const _ScheduleDayView({
    super.key,
    required this.showEmptyStateAction,
    required this.schedules,
    required this.timelineItems,
    required this.selectedDay,
    required this.startHour,
    required this.endHour,
    required this.onDrop,
    required this.onItemTap,
    required this.onQuickAdd,
    required this.onResize,
  });

  final bool showEmptyStateAction;
  final List<Schedule> schedules;
  final List<_AgendaItem> timelineItems;
  final DateTime selectedDay;
  final int startHour;
  final int endHour;
  final void Function(Schedule, Offset) onDrop;
  final void Function(BuildContext, _AgendaItem) onItemTap;
  final void Function(DateTime startLocal) onQuickAdd;
  final void Function(Schedule schedule, double dragDy) onResize;

  static const double _hourHeight = _ScheduleTabState._hourHeight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final allDay = schedules.where((s) => s.isAllDay).toList();
    final totalHours = (endHour - startHour + 1).clamp(1, 24);

    if (allDay.isEmpty && timelineItems.isEmpty) {
      final textTheme = Theme.of(context).textTheme;

      Widget emptyContent = Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            32,
            24,
            32 + (56.0 + 32.0 + MediaQuery.paddingOf(context).bottom),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.18),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    Icons.event_available_outlined,
                    size: 40,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    'No events for this day',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Plan ahead by creating an event on your schedule.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                if (showEmptyStateAction) ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => onQuickAdd(DateTime(
                      selectedDay.year,
                      selectedDay.month,
                      selectedDay.day,
                      9,
                      0,
                    )),
                    icon: const Icon(Icons.add),
                    label: const Text('Create Event'),
                    style: FilledButton.styleFrom(
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

      return emptyContent;
    }

    final isToday = isSameDay(selectedDay, DateTime.now());
    final now = DateTime.now();
    final showNowLine = isToday && now.hour >= startHour && now.hour <= endHour;
    final nowTop = showNowLine
        ? (((now.hour - startHour) * 60.0 + now.minute) / 60.0) * _hourHeight
        : 0.0;

    return Column(
      children: [
        if (allDay.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('All Day', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 6),
                _AllDayRow(items: allDay),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              16 + (56.0 + 32.0 + MediaQuery.paddingOf(context).bottom),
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
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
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
                                color:
                                    colors.outlineVariant.withValues(alpha: 0.4),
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
                                      color: colors.outlineVariant
                                          .withValues(alpha: 0.3),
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
                                            color: colors.error
                                                .withValues(alpha: 0.85),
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
    return FilterChip(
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

  _AgendaItem copyWith({
    bool? hasConflict,
  }) {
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
  const _NoteReminder({
    required this.note,
    required this.fireAt,
  });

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
    final dayStart =
        DateTime(start.year, start.month, start.day, startHour);
    final duration =
        end.isAfter(start) ? end.difference(start) : const Duration(minutes: 30);
    final totalMinutes = duration.inMinutes;
    final minutesFromStart = max(0, start.difference(dayStart).inMinutes);
    final top = minutesFromStart / 60 * hourHeight;
    final height =
        max(_minBlockHeight, totalMinutes / 60 * hourHeight);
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
                  onVerticalDragUpdate: (details) =>
                      dragDy += details.delta.dy,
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
              childWhenDragging: Opacity(
                opacity: 0.2,
                child: block,
              ),
              child: GestureDetector(
                onTap: onTap,
                child: block,
              ),
            )
          : GestureDetector(
              onTap: onTap,
              child: block,
            ),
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
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
  const _AllDayRow({required this.items});

  final List<Schedule> items;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxChips =
            max(1, (constraints.maxWidth / 140).floor());
        final visibleCount = min(maxChips, items.length);
        final remaining = items.length - visibleCount;
        return Row(
          children: [
            for (int i = 0; i < visibleCount; i++) ...[
              _AllDayChip(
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
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTopRadius),
      builder: (_) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Text(
              'All day',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            for (final s in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(
                  s.title.trim().isEmpty ? 'Schedule' : s.title.trim(),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Chip(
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
  });

  final int? id;
  final String title;
  final String? description;
  final DateTime start;
  final Duration duration;
  final bool isAllDay;
  final String? location;
  final int? noteId;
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
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final s = widget.schedule;
    _titleCtrl = TextEditingController(text: s?.title ?? '');
    _locationCtrl = TextEditingController(text: s?.location ?? '');
    _descriptionCtrl = TextEditingController(text: s?.description ?? '');
    _start = s?.startAt.toLocal() ?? widget.initialStart;
    _allDay = s?.isAllDay ?? false;
    if (s?.endAt != null && s!.endAt!.isAfter(s.startAt)) {
      _durationMinutes = s.endAt!.difference(s.startAt).inMinutes;
    } else {
      _durationMinutes = 30;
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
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
    final picked = await showTimePicker(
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
    final title = _titleCtrl.text.trim().isEmpty ? 'Schedule' : _titleCtrl.text.trim();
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
        description: _descriptionCtrl.text.trim().isEmpty ? null : _descriptionCtrl.text.trim(),
        start: _start,
        duration: Duration(minutes: _durationMinutes),
        isAllDay: _allDay,
        location: _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
        noteId: widget.schedule?.noteId,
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
                        MaterialLocalizations.of(context).formatMediumDate(_start),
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
                Text(
                  'Duration',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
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
                      label: Text(isEditing ? 'Save changes' : 'Create event'),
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
                      return const Center(
                        child: Text('Unable to load notes.'),
                      );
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
