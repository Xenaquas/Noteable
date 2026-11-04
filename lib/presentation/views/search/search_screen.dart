import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../data/local/databases/app_drift_database.dart';
import '../../view_models/di.dart';
import '../../view_models/search_vm.dart';
import '../note_editor/note_editor_screen.dart';
import '../tasks/task_editor_screen.dart';

final searchVmProvider = ChangeNotifierProvider<SearchViewModel>((ref) {
  return SearchViewModel(
    ref.read(noteRepoProvider),
    ref.read(taskRepoProvider),
  );
});

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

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

    ref.listen<SearchViewModel>(searchVmProvider, (previous, next) {
      if (next.query.isEmpty && _controller.text.isNotEmpty) {
        _controller.clear();
      }
    });

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ref.read(searchVmProvider).clear();
        }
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
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search notes and tasks...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: AppRadii.fullRadius,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35),
                    width: 1.0,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadii.fullRadius,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35),
                    width: 1.0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadii.fullRadius,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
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
              onChanged: (text) => ref.read(searchVmProvider).onQueryChanged(text),
            ),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterChip(context, SearchFilter.all, 'All'),
                  _filterChip(context, SearchFilter.notes, 'Notes'),
                  _filterChip(context, SearchFilter.tasks, 'Tasks'),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: vm.loading
                    ? const _SearchSkeleton()
                    : vm.query.trim().isEmpty
                        ? const _SearchPrompt()
                        : vm.filtered.isEmpty
                            ? _EmptyState(
                                hasActiveFilter: vm.filter != SearchFilter.all,
                                onClearQuery: () {
                                  _controller.clear();
                                  ref.read(searchVmProvider).clear();
                                },
                                onClearFilter: () {
                                  ref.read(searchVmProvider).setFilter(SearchFilter.all);
                                },
                              )
                            : ListView.separated(
                                itemCount: vm.filtered.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final item = vm.filtered[i];
                                  return _SearchTile(item: item);
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(
    BuildContext context,
    SearchFilter value,
    String label,
  ) {
    final vm = ref.watch(searchVmProvider);
    return ChoiceChip(
      shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      label: Text(label),
      selected: vm.filter == value,
      onSelected: (_) => ref.read(searchVmProvider).setFilter(value),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    this.hasActiveFilter = false,
    this.onClearQuery,
    this.onClearFilter,
  });

  final bool hasActiveFilter;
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
                  'No matching notes found',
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
                    ? 'No items matched this query under the current filter. Try resetting your filter or using a broader term.'
                    : 'Try a different search term or check for typos.',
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
              'Search across your notes and tasks',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Find thoughts, checklists, and dates quickly.',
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
  const _SearchTile({required this.item});

  final SearchResultItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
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
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.lgRadius,
          ),
          leading: CircleAvatar(
            backgroundColor: colors.primary.withValues(alpha: 0.12),
            child: Icon(
              item.type == SearchResultType.note ? Icons.note_alt : Icons.task_alt,
              color: colors.primary,
            ),
          ),
          title: Text(_title),
          subtitle: _subtitle(context),
          trailing: item.type == SearchResultType.note
              ? Chip(
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
                  label: Text(item.note!.category),
                  visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                )
              : _priorityChip(item.task!, colors),
          onTap: () async {
            if (item.type == SearchResultType.note) {
              if (item.note!.isLocked) {
                final ok = await ref.read(lockServiceProvider).authorizeNote(
                  context: context,
                  noteId: item.note!.id!,
                );
                if (!ok) return;
              }
              if (!context.mounted) return;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NoteEditorScreen(noteId: item.note!.id),
                ),
              );
            } else {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TaskEditorScreen(task: item.task!),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  String get _title {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) return 'Locked Note';
      final title = item.note!.title;
      return title.isEmpty ? 'Untitled' : title;
    }
    return item.task!.title;
  }

  Widget? _subtitle(BuildContext context) {
    if (item.type == SearchResultType.note) {
      if (item.note!.isLocked) {
        return Text(
          'Tap to authenticate and view note',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        );
      }
      final text = item.note!.contentPlain.trim();
      if (text.isEmpty) return const Text('Start writing...');
      final snippet = text.length > 120 ? '${text.substring(0, 120)}...' : text;
      return Text(
        snippet,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      );
    }

    final t = item.task!;
    final due = t.dueAt?.toLocal();
    final desc = t.description?.trim() ?? '';
    final parts = <String>[];
    if (desc.isNotEmpty) parts.add(desc);
    if (due != null) parts.add(_friendlyDate(context, due));
    if (parts.isEmpty) return null;
    return Text(
      parts.join(' · '),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _priorityChip(Task task, ColorScheme colors) {
    final label = switch (task.priority) {
      kPriorityHigh => 'High',
      kPriorityLow => 'Low',
      _ => 'Med',
    };
    final color = _priorityColor(task.priority, colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: AppRadii.smRadius,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

Color _priorityColor(int priority, ColorScheme colors) {
  switch (priority) {
    case kPriorityHigh:
      return colors.error;
    case kPriorityLow:
      return colors.primary;
    default:
      return colors.tertiary;
  }
}

String _friendlyDate(BuildContext context, DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diff = target.difference(today).inDays;
  final time = TimeOfDay.fromDateTime(date).format(context);
  if (diff == 0) return 'Today, $time';
  if (diff == 1) return 'Tomorrow, $time';
  if (diff == -1) return 'Yesterday, $time';
  if (diff.abs() <= 7) {
    final weekday = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        [target.weekday - 1];
    return '$weekday, $time';
  }
  return '${target.year}/${target.month}/${target.day}, $time';
}
