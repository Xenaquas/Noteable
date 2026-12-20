part of 'task_editor_screen.dart';

class _SubtaskDraft {
  final int? id;
  final String title;
  final bool completed;
  final Object key;
  _SubtaskDraft({
    this.id,
    required this.title,
    this.completed = false,
    Object? key,
  }) : key = key ?? Object();
  _SubtaskDraft copyWith({String? title, bool? completed}) => _SubtaskDraft(
    id: id,
    key: key,
    title: title ?? this.title,
    completed: completed ?? this.completed,
  );
}
