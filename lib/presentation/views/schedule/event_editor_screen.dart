import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/di.dart';
import '../../widgets/motion_aware_pickers.dart';

/// Reminder offset options for scheduled events.
class EventReminderOption {
  const EventReminderOption({required this.label, required this.offset});

  final String label;
  final Duration? offset;
}

const List<EventReminderOption> kReminderOptions = [
  EventReminderOption(label: 'None', offset: null),
  EventReminderOption(label: 'At time of event', offset: Duration.zero),
  EventReminderOption(label: '5 minutes before', offset: Duration(minutes: 5)),
  EventReminderOption(label: '10 minutes before', offset: Duration(minutes: 10)),
  EventReminderOption(label: '15 minutes before', offset: Duration(minutes: 15)),
  EventReminderOption(label: '30 minutes before', offset: Duration(minutes: 30)),
  EventReminderOption(label: '1 hour before', offset: Duration(hours: 1)),
  EventReminderOption(label: '2 hours before', offset: Duration(hours: 2)),
  EventReminderOption(label: '1 day before', offset: Duration(days: 1)),
];

/// Category presets matching NoteHaven't botanical palette.
const List<({String name, Color color, IconData icon})> kEventCategories = [
  (name: 'Meeting', color: Color(0xFF276B60), icon: Icons.groups_outlined),
  (name: 'Work', color: Color(0xFF3B6978), icon: Icons.work_outline),
  (name: 'Personal', color: Color(0xFF8D6E63), icon: Icons.person_outline),
  (name: 'Focus', color: Color(0xFF5B7065), icon: Icons.spa_outlined),
  (name: 'Health', color: Color(0xFF7E8B75), icon: Icons.favorite_outline),
];

/// A fully functional, responsive Event Editor for creating, editing, rescheduling,
/// and deleting events in NoteHaven with durable reminder synchronization.
class EventEditorScreen extends ConsumerStatefulWidget {
  const EventEditorScreen({
    super.key,
    this.schedule,
    this.initialStart,
  });

  final Schedule? schedule;
  final DateTime? initialStart;

  /// Adaptive helper to show the editor as a dialog on wide screens or a full-page route on compact devices.
  static Future<bool?> show(
    BuildContext context, {
    Schedule? schedule,
    DateTime? initialStart,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 720) {
      return showDialog<bool>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: EventEditorScreen(
                schedule: schedule,
                initialStart: initialStart,
              ),
            ),
          ),
        ),
      );
    }

    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EventEditorScreen(
          schedule: schedule,
          initialStart: initialStart,
        ),
      ),
    );
  }

  @override
  ConsumerState<EventEditorScreen> createState() => _EventEditorScreenState();
}

class _EventEditorScreenState extends ConsumerState<EventEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _locationCtrl;

  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;
  late bool _isAllDay;
  Duration? _reminderOffset;
  int? _selectedNoteId;
  NoteEntity? _linkedNote;

  bool _isSaving = false;
  bool _isDeleting = false;
  String? _errorMessage;
  bool _hasInitialState = false;
  bool _wasDirty = false;
  late final DateTime _initialStartDate;
  late final TimeOfDay _initialStartTime;
  late final DateTime _initialEndDate;
  late final TimeOfDay _initialEndTime;
  late final bool _initialIsAllDay;
  late final Duration? _initialReminderOffset;

  @override
  void initState() {
    super.initState();
    final s = widget.schedule;
    _titleCtrl = TextEditingController(text: s?.title ?? '');
    _descCtrl = TextEditingController(text: s?.description ?? '');
    _locationCtrl = TextEditingController(text: s?.location ?? '');

    final now = DateTime.now();
    final baseStart = widget.initialStart ?? now;

    if (s != null) {
      final startLocal = s.isAllDay ? s.startAt.toUtc() : s.startAt.toLocal();
      final endLocal = s.endAt != null
          ? (s.isAllDay ? s.endAt!.toUtc() : s.endAt!.toLocal())
          : startLocal.add(const Duration(hours: 1));

      _startDate = DateTime(startLocal.year, startLocal.month, startLocal.day);
      _startTime = TimeOfDay(hour: startLocal.hour, minute: startLocal.minute);
      _endDate = DateTime(endLocal.year, endLocal.month, endLocal.day);
      _endTime = TimeOfDay(hour: endLocal.hour, minute: endLocal.minute);
      _isAllDay = s.isAllDay;
      _selectedNoteId = s.noteId;

      if (s.reminderAt != null) {
        final diff = s.startAt.difference(s.reminderAt!);
        final mins = diff.inMinutes;
        _reminderOffset = kReminderOptions
            .firstWhere(
              (o) => o.offset?.inMinutes == mins,
              orElse: () => EventReminderOption(
                label: '$mins mins before',
                offset: Duration(minutes: max(0, mins)),
              ),
            )
            .offset;
      } else {
        _reminderOffset = null;
      }
    } else {
      _startDate = DateTime(baseStart.year, baseStart.month, baseStart.day);
      _startTime = TimeOfDay(hour: baseStart.hour, minute: 0);
      final defaultEnd = baseStart.add(const Duration(hours: 1));
      _endDate = DateTime(defaultEnd.year, defaultEnd.month, defaultEnd.day);
      _endTime = TimeOfDay(hour: defaultEnd.hour, minute: 0);
      _isAllDay = false;
      _reminderOffset = const Duration(minutes: 15); // Default 15m before
    }

    _loadLinkedNote();
    _initialStartDate = _startDate;
    _initialStartTime = _startTime;
    _initialEndDate = _endDate;
    _initialEndTime = _endTime;
    _initialIsAllDay = _isAllDay;
    _initialReminderOffset = _reminderOffset;
    _titleCtrl.addListener(_onFormChanged);
    _descCtrl.addListener(_onFormChanged);
    _locationCtrl.addListener(_onFormChanged);
    _hasInitialState = true;
  }

  void _onFormChanged() {
    final dirty = _hasChanges;
    if (dirty != _wasDirty && mounted) {
      setState(() => _wasDirty = dirty);
    }
  }

  Future<void> _loadLinkedNote() async {
    final id = _selectedNoteId;
    if (id == null) return;
    try {
      final note = await ref.read(noteRepoProvider).getNoteSummary(id);
      if (mounted) setState(() => _linkedNote = note);
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleCtrl.removeListener(_onFormChanged);
    _descCtrl.removeListener(_onFormChanged);
    _locationCtrl.removeListener(_onFormChanged);
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  bool get _hasChanges {
    if (!_hasInitialState) return false;
    final s = widget.schedule;
    final dateOrTimeChanged =
        !_startDate.isAtSameMomentAs(_initialStartDate) ||
        _startTime != _initialStartTime ||
        !_endDate.isAtSameMomentAs(_initialEndDate) ||
        _endTime != _initialEndTime ||
        _isAllDay != _initialIsAllDay ||
        _reminderOffset != _initialReminderOffset;
    if (s == null) {
      return _titleCtrl.text.trim().isNotEmpty ||
          _descCtrl.text.trim().isNotEmpty ||
          _locationCtrl.text.trim().isNotEmpty ||
          _selectedNoteId != null ||
          dateOrTimeChanged;
    }
    return _titleCtrl.text.trim() != s.title ||
        _descCtrl.text.trim() != (s.description ?? '') ||
        _locationCtrl.text.trim() != (s.location ?? '') ||
        _selectedNoteId != s.noteId ||
        dateOrTimeChanged;
  }

  Future<bool> _confirmDiscard() async {
    if (!_hasChanges) return true;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved changes'),
        content: const Text(
          'You have unsaved edits in this event. Do you want to save or discard them?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('keep'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop('discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (action == 'save') {
      await _save();
      return false;
    }
    return action == 'discard';
  }

  Future<void> _pickStartDate() async {
    final picked = await showMotionAwareDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      final durationDays = _endDate.difference(_startDate).inDays;
      _startDate = DateTime(picked.year, picked.month, picked.day);
      if (_endDate.isBefore(_startDate)) {
        _endDate = _startDate.add(Duration(days: max(0, durationDays)));
      }
    });
  }

  Future<void> _pickStartTime() async {
    final picked = await showMotionAwareTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked == null) return;
    setState(() {
      _startTime = picked;
      if (_startDate.isAtSameMomentAs(_endDate)) {
        final startMins = _startTime.hour * 60 + _startTime.minute;
        final endMins = _endTime.hour * 60 + _endTime.minute;
        if (endMins <= startMins) {
          final newEndMins = (startMins + 60) % (24 * 60);
          _endTime = TimeOfDay(hour: newEndMins ~/ 60, minute: newEndMins % 60);
        }
      }
    });
  }

  Future<void> _pickEndDate() async {
    final picked = await showMotionAwareDatePicker(
      context: context,
      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _endDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickEndTime() async {
    final picked = await showMotionAwareTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked == null) return;
    setState(() {
      _endTime = picked;
    });
  }

  Future<void> _pickLinkedNote() async {
    final repo = ref.read(noteRepoProvider);
    final notes = await repo.listNotes();
    if (!mounted) return;

    final selected = await showModalBottomSheet<NoteEntity?>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Link to Note',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (notes.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No notes available to link.')),
              )
            else
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: notes.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return ListTile(
                        leading: const Icon(Icons.link_off),
                        title: const Text('None (unlink note)'),
                        onTap: () => Navigator.of(ctx).pop(null),
                      );
                    }
                    final note = notes[index - 1];
                    final isCurrent = note.id == _selectedNoteId;
                    return ListTile(
                      leading: Icon(
                        note.isLocked ? Icons.lock_outline : Icons.description_outlined,
                        color: isCurrent ? Theme.of(context).colorScheme.primary : null,
                      ),
                      title: Text(
                        note.isLocked ? 'Locked note' : (note.title.isEmpty ? 'Untitled note' : note.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: isCurrent ? const Icon(Icons.check, color: Colors.teal) : null,
                      onTap: () => Navigator.of(ctx).pop(note),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    setState(() {
      _selectedNoteId = selected?.id;
      _linkedNote = selected;
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final title = _titleCtrl.text.trim();
      final desc = _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim();
      final location = _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim();

      final DateTime startUtc;
      final DateTime endUtc;

      if (_isAllDay) {
        startUtc = DateTime.utc(_startDate.year, _startDate.month, _startDate.day);
        final endCalendarDay = DateTime.utc(_endDate.year, _endDate.month, _endDate.day);
        endUtc = endCalendarDay.isAfter(startUtc)
            ? DateTime.utc(endCalendarDay.year, endCalendarDay.month, endCalendarDay.day + 1)
            : DateTime.utc(startUtc.year, startUtc.month, startUtc.day + 1);
      } else {
        final startLocal = DateTime(
          _startDate.year,
          _startDate.month,
          _startDate.day,
          _startTime.hour,
          _startTime.minute,
        );
        var endLocal = DateTime(
          _endDate.year,
          _endDate.month,
          _endDate.day,
          _endTime.hour,
          _endTime.minute,
        );
        if (endLocal.isBefore(startLocal)) {
          endLocal = startLocal.add(const Duration(minutes: 30));
        }
        startUtc = startLocal.toUtc();
        endUtc = endLocal.toUtc();
      }

      DateTime? reminderAtUtc;
      if (_reminderOffset != null) {
        reminderAtUtc = startUtc.subtract(_reminderOffset!);
      }

      final repo = ref.read(scheduleRepoProvider);
      await repo.upsertSchedule(
        id: widget.schedule?.id,
        title: title,
        description: desc,
        location: location,
        startAtUtc: startUtc,
        endAtUtc: endUtc,
        isAllDay: _isAllDay,
        reminderAtUtc: reminderAtUtc,
        noteId: _selectedNoteId,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = 'Failed to save event: $e';
        });
      }
    }
  }

  Future<void> _delete() async {
    final s = widget.schedule;
    if (s == null || _isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text('Are you sure you want to delete "${s.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref.read(scheduleRepoProvider).deleteSchedule(s.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDeleting = false;
          _errorMessage = 'Failed to delete event: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEditing = widget.schedule != null;

    final formattedStartDate = DateFormat('EEE, MMM d, yyyy').format(_startDate);
    final formattedEndDate = DateFormat('EEE, MMM d, yyyy').format(_endDate);
    final formattedStartTime = _startTime.format(context);
    final formattedEndTime = _endTime.format(context);

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscard();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? 'Edit Event' : 'New Event'),
          actions: [
            if (isEditing)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete event',
                onPressed: _isSaving || _isDeleting ? null : _delete,
              ),
            TextButton(
              onPressed: _isSaving || _isDeleting ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'Save',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
            ),
          ],
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                ],

                // Title
                TextFormField(
                  controller: _titleCtrl,
                  autofocus: !isEditing,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Project sync meeting',
                    filled: true,
                    fillColor: colors.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter an event title';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // All-day switch tile
                SwitchListTile.adaptive(
                  value: _isAllDay,
                  onChanged: (val) => setState(() => _isAllDay = val),
                  title: const Text('All-day event'),
                  subtitle: Text(
                    _isAllDay ? 'Event spans the entire calendar day' : 'Specific start and end times',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
                const Divider(height: 24),

                // Start Date & Time
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: _pickStartDate,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Starts',
                            prefixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            filled: true,
                            fillColor: colors.surfaceContainerLowest,
                          ),
                          child: Text(formattedStartDate, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                    if (!_isAllDay) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: _pickStartTime,
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Time',
                              prefixIcon: const Icon(Icons.access_time, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: colors.surfaceContainerLowest,
                            ),
                            child: Text(formattedStartTime, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),

                // End Date & Time
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: _pickEndDate,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Ends',
                            prefixIcon: const Icon(Icons.event_available_outlined, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            filled: true,
                            fillColor: colors.surfaceContainerLowest,
                          ),
                          child: Text(formattedEndDate, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                    if (!_isAllDay) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: _pickEndTime,
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Time',
                              prefixIcon: const Icon(Icons.access_time_filled_outlined, size: 20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: colors.surfaceContainerLowest,
                            ),
                            child: Text(formattedEndTime, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Reminder selector
                DropdownButtonFormField<Duration?>(
                  initialValue: _reminderOffset,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Reminder',
                    prefixIcon: const Icon(Icons.notifications_outlined, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: colors.surfaceContainerLowest,
                  ),
                  items: kReminderOptions.map((opt) {
                    return DropdownMenuItem<Duration?>(
                      value: opt.offset,
                      child: Text(opt.label),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => _reminderOffset = val),
                ),
                const SizedBox(height: 16),

                // Location
                TextFormField(
                  controller: _locationCtrl,
                  decoration: InputDecoration(
                    labelText: 'Location',
                    hintText: 'e.g. Conference Room B or Online',
                    prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                    filled: true,
                    fillColor: colors.surfaceContainerLowest,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),

                // Description
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    hintText: 'Add details, agenda, or notes',
                    alignLabelWithHint: true,
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(bottom: 40),
                      child: Icon(Icons.notes_outlined, size: 20),
                    ),
                    filled: true,
                    fillColor: colors.surfaceContainerLowest,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),

                // Linked Note
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.4)),
                  ),
                  tileColor: colors.surfaceContainerLowest,
                  leading: Icon(
                    _linkedNote?.isLocked == true ? Icons.lock_outline : Icons.link,
                    color: colors.primary,
                  ),
                  title: Text(
                    _linkedNote != null
                        ? (_linkedNote!.isLocked ? 'Locked note linked' : _linkedNote!.title)
                        : 'Link to a note',
                  ),
                  subtitle: Text(
                    _linkedNote != null ? 'Tap to change or remove link' : 'Attach context from your notebook',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickLinkedNote,
                ),
                const SizedBox(height: 24),

                // Save button
                FilledButton.icon(
                  onPressed: _isSaving || _isDeleting ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check),
                  label: Text(isEditing ? 'Save Changes' : 'Create Event'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
