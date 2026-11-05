import 'dart:io';

import 'package:flutter/material.dart';
import 'package:animations/animations.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/services/note_share_archive.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:sticky_headers/sticky_headers.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/services/note_authorization.dart';
import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/di.dart';
import '../../view_models/home_vm.dart';
import '../../widgets/note_card.dart';
import '../attachments/attachments_screen.dart';
import '../note_editor/note_editor_screen.dart';
import '../note_preview/note_preview_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../tasks/task_editor_screen.dart';
import '../schedule/schedule_tab.dart';
import '../../view_models/tasks_vm.dart';
import '../../widgets/smooth_refresh_indicator.dart';
import '../home/locked_notes_page.dart';
import 'widgets/locked_vault.dart';
import '../about/about_screen.dart';
import '../settings/notification_center_screen.dart';

double _fabClearance(BuildContext context) {
  final bottomInset = MediaQuery.paddingOf(context).bottom;
  final textScale =
      (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.5);
  return (56.0 * textScale) + 32.0 + bottomInset;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.initialTabIndex = 1});

  final int initialTabIndex;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _destinations = [
    _NavDestination(
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      label: 'All',
      route: '/all',
    ),
    _NavDestination(
      icon: Icons.note_alt_outlined,
      selectedIcon: Icons.note_alt,
      label: 'Notes',
      route: '/notes',
    ),
    _NavDestination(
      icon: Icons.check_circle_outline,
      selectedIcon: Icons.task_alt,
      label: 'Tasks',
      route: '/tasks',
    ),
    _NavDestination(
      icon: Icons.calendar_today_outlined,
      selectedIcon: Icons.calendar_month,
      label: 'Schedule',
      route: '/schedule',
    ),
    _NavDestination(
      icon: Icons.lock_outline,
      selectedIcon: Icons.lock,
      label: 'Private notes',
      route: '/private',
    ),
    _NavDestination(
      icon: Icons.attach_file_outlined,
      selectedIcon: Icons.attach_file,
      label: 'File Manager',
      route: '/attachments',
    ),
    _NavDestination(
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
      label: 'Reminders',
      route: '/reminders',
    ),
    _NavDestination(
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      label: 'Settings',
      route: '/settings',
    ),
    _NavDestination(
      icon: Icons.info_outline,
      selectedIcon: Icons.info,
      label: 'About',
      route: '/about',
    ),
  ];

  final ValueNotifier<bool> _fabVisible = ValueNotifier<bool>(true);
  bool _creationOpen = false;
  bool _openingEditor = false;
  bool _openingTask = false;
  bool _openingSchedule = false;
  int _scheduleRevision = 0;
  late final VaultSession _vaultSession;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _vaultSession = VaultSession(ref.read(noteAuthorizationProvider));
    final safeIndex = widget.initialTabIndex.clamp(0, 3);
    _tabController =
        TabController(length: 4, vsync: this, initialIndex: safeIndex);
    _tabController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(homeVmProvider).init();
    });
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fabVisible.dispose();
    _vaultSession.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(homeVmProvider).loadNotes();
    }
    super.didChangeAppLifecycleState(state);
  }

  Future<void> _openEditor({int? id, String? heroTag}) async {
    if (_openingEditor) return;
    _openingEditor = true;
    try {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditorScreen(noteId: id, heroTag: heroTag),
      ),
    );
    if (changed == true && mounted) {
      await ref.read(homeVmProvider).loadNotes();
    }
    } finally { _openingEditor = false; }
  }

  Future<void> _openTaskEditor({Task? task}) async {
    if (_openingTask) return;
    _openingTask = true;
    try {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TaskEditorScreen(task: task)));
    if (mounted) {
      await ref.read(tasksVmProvider).load();
    }
    } finally { _openingTask = false; }
  }

  bool _isNavigating = false;

  void _handleNav(String route) {
    const tabs = ['/all', '/notes', '/tasks', '/schedule'];
    final index = tabs.indexOf(route);
    if (index >= 0) {
      if (_tabController.index != index) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _tabController.index = index;
        } else {
          _tabController.animateTo(index);
        }
      }
      return;
    }
    if (route == '/private') {
      _openPrivateNotes();
      return;
    }
    if (route == '/attachments') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AttachmentsScreen()),
      );
      return;
    }
    if (route == '/reminders') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationCenterScreen()),
      );
      return;
    }
    if (route == '/backup') {
      _openSettings();
      return;
    }
    if (route == '/settings') {
      _openSettings();
      return;
    }
    if (route == '/about') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AboutScreen()),
      );
      return;
    }
  }

  Future<void> _openSettings() async {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
      );
    } finally {
      if (mounted) {
        _isNavigating = false;
      }
    }
  }

  Future<void> _openPrivateNotes() async {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;
    try {
      if (!await _vaultSession.ensureUnlocked(
            context,
            ref.read(lockServiceProvider),
          ) ||
          !mounted) {
        return;
      }
      final vm = ref.read(homeVmProvider);
      final notes = <NoteEntity>[];
      for (final summary in vm.notes.where((note) => note.isLocked)) {
        final note = await ref
            .read(noteRepoProvider)
            .getNote(summary.id!, operation: NoteOperation.read);
        if (note != null) notes.add(note);
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LockedNotesPage(
            notes: notes,
            attachmentsFor: vm.attachmentsFor,
            vaultSession: _vaultSession,
          ),
        ),
      );
    } finally {
      if (mounted) {
        _isNavigating = false;
      }
    }
  }

  void _showSortSheet(HomeViewModel vm) {
    final colors = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Text(
                'Sort by',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ...SortOption.values.map(
                (o) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    vm.sortOption == o
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: vm.sortOption == o
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(_sortLabel(o)),
                  onTap: () {
                    vm.setSort(o);
                    Navigator.pop(context);
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(homeVmProvider);
    final colors = Theme.of(context).colorScheme;
    final greeting = _greeting();

    ref.listen(homeVmProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading notes: ${next.error}'),
            backgroundColor: colors.error,
          ),
        );
      }
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final notesPane = _NotesPane(
          vm: vm,
          viewMode: vm.viewMode,
          onRefresh: () => ref.read(homeVmProvider).loadNotes(),
          onOpenEditor: _openEditor,
          onScrollDirectionChanged: (isUp) => _fabVisible.value = isUp,
          onSearch: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SearchScreen()),
          ),
        );

        final tasksPane = _TasksPane(
          onOpenTaskEditor: _openTaskEditor,
          onOpenNote: _openEditor,
        );

        final allPane = _AllPane(
          notesVm: vm,
          greeting: greeting,
          onOpenNote: _openEditor,
          onOpenTaskEditor: _openTaskEditor,
          onShowTasks: () => _tabController.animateTo(2),
          onShowNotes: () => _tabController.animateTo(1),
          vaultSession: _vaultSession,
        );

        final tabbedContent = TabBarView(
          controller: _tabController,
          children: [
            allPane,
            notesPane,
            tasksPane,
            ScheduleTab(key: ValueKey(_scheduleRevision)),
          ],
        );

        final body = SafeArea(child: tabbedContent);

        final fab = _buildFab(colors);

        return Scaffold(
          backgroundColor: colors.surface,
          drawer: _AppDrawer(
            destinations: _destinations,
            selectedIndex: _tabController.index,
            onSelect: _handleNav,
          ),
          appBar: AppBar(
            centerTitle: false,
            leading: Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu),
                tooltip: 'Open navigation menu',
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            title: const Text(
              'NoteHaven',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              if (_tabController.index == 1) ...[
                AnimatedSwitcher(
                  duration: AppMotion.effective(context, AppMotion.fast),
                  transitionBuilder: (child, animation) {
                    return RotationTransition(
                      turns: Tween<double>(
                        begin: 0.0,
                        end: 1.0,
                      ).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child: IconButton(
                    key: ValueKey<ViewMode>(vm.viewMode),
                    icon: Icon(
                      vm.viewMode == ViewMode.grid
                          ? Icons.view_agenda_outlined
                          : Icons.grid_view,
                    ),
                    tooltip: vm.viewMode == ViewMode.grid
                        ? 'Switch to List view'
                        : 'Switch to Grid view',
                    onPressed: () async {
                      await ref.read(homeVmProvider).toggleViewMode();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.sort),
                  tooltip: 'Sort notes',
                  onPressed: () => _showSortSheet(vm),
                ),
              ],
              if (_tabController.index == 3)
                IconButton(
                  icon: const Icon(Icons.today_outlined),
                  tooltip: 'Today',
                  onPressed: () => setState(() => _scheduleRevision++),
                ),
            ],
            bottom: TabBar(
              controller: _tabController,
              isScrollable: constraints.maxWidth < 600 &&
                  MediaQuery.textScalerOf(context).scale(14) > 20,
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: Colors.transparent,
              overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
                if (states.contains(WidgetState.pressed)) {
                  return colors.primary.withValues(alpha: 0.12);
                }
                if (states.contains(WidgetState.focused)) {
                  return colors.primary.withValues(alpha: 0.16);
                }
                if (states.contains(WidgetState.hovered)) {
                  return colors.primary.withValues(alpha: 0.08);
                }
                return null;
              }),
              splashBorderRadius: BorderRadius.circular(20),
              tabs: const [
                Tab(text: 'All'),
                Tab(text: 'Notes'),
                Tab(text: 'Tasks'),
                Tab(text: 'Schedule'),
              ],
            ),
          ),
          floatingActionButton: ValueListenableBuilder<bool>(
            valueListenable: _fabVisible,
            builder: (context, visible, child) {
              final fabDuration = AppMotion.effective(context, AppMotion.fab);
              return AnimatedSlide(
                duration: fabDuration,
                offset: visible ? Offset.zero : const Offset(0, 0.4),
                curve: AppMotion.curveDefault,
                child: AnimatedOpacity(
                  duration: fabDuration,
                  opacity: visible ? 1 : 0,
                  child: child,
                ),
              );
            },
            child: fab,
          ),
          body: body,
        );
      },
    );
  }

  Future<void> _createSchedule() async {
    if (_openingSchedule) return;
    _openingSchedule = true;
    try {
    final now = DateTime.now();
    final result = await showModalBottomSheet<QuickAddResult>(
      context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true,
      builder: (_) => QuickAddScheduleSheet(initialStart: DateTime(now.year, now.month, now.day, now.hour)),
    );
    if (result == null || !mounted) return;
    final start = result.isAllDay ? DateTime.utc(result.start.year, result.start.month, result.start.day) : result.start.toUtc();
    await ref.read(scheduleRepoProvider).upsertSchedule(
      title: result.title.trim().isEmpty ? 'Schedule' : result.title.trim(),
      description: result.description, location: result.location,
      startAtUtc: start, endAtUtc: start.add(result.isAllDay ? const Duration(days: 1) : result.duration),
      isAllDay: result.isAllDay,
    );
    if (mounted) setState(() => _scheduleRevision++);
    } finally { _openingSchedule = false; }
  }

  Future<void> _showCreationOptions() async {
    if (_creationOpen) return;
    _creationOpen = true;
    FocusScope.of(context).unfocus();
    final colors = Theme.of(context).colorScheme;
    try {
      final choice = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTopRadius,
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'Create new',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
                leading: Icon(Icons.note_add_outlined, color: colors.primary),
                title: const Text('Text note', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Write a thought, memo, or rich note'),
                onTap: () => Navigator.pop(ctx, 'Text note'),
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
                leading: Icon(Icons.task_alt, color: colors.primary),
                title: const Text('Task', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Add a to-do with due date and priority'),
                onTap: () => Navigator.pop(ctx, 'Task'),
              ),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
                leading: Icon(Icons.event_outlined, color: colors.primary),
                title: const Text('Schedule event', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Block time on your daily schedule'),
                onTap: () => Navigator.pop(ctx, 'Schedule event'),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      if (choice == 'Text note') await _openEditor();
      if (choice == 'Task') await _openTaskEditor();
      if (choice == 'Schedule event') await _createSchedule();
    } finally {
      _creationOpen = false;
    }
  }

  Widget _buildFab(ColorScheme colors) {
    final tab = _tabController.index;
    final isCompact = MediaQuery.sizeOf(context).width < 420 &&
        MediaQuery.textScalerOf(context).scale(1) > 1.5;

    final primaryIcon = tab == 2
        ? Icons.task_alt
        : tab == 3
            ? Icons.event_outlined
            : Icons.note_add_outlined;

    final primaryLabel = tab == 2
        ? 'New task'
        : tab == 3
            ? 'New event'
            : 'New note';

    void onPrimaryTap() {
      if (tab == 2) {
        _openTaskEditor();
      } else if (tab == 3) {
        _createSchedule();
      } else {
        _openEditor();
      }
    }

    return Material(
      elevation: 3,
      shape: const StadiumBorder(),
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCompact)
              FloatingActionButton(
                heroTag: 'primary-create',
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                tooltip: primaryLabel,
                onPressed: onPrimaryTap,
                child: Icon(primaryIcon),
              )
            else
              FloatingActionButton.extended(
                heroTag: 'primary-create',
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                onPressed: onPrimaryTap,
                icon: Icon(primaryIcon),
                label: Text(
                  primaryLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: colors.onPrimaryContainer.withValues(alpha: 0.15),
            ),
            FloatingActionButton.small(
              heroTag: 'expand-create',
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              tooltip: 'More creation options',
              onPressed: _showCreationOptions,
              child: const Icon(Icons.expand_less),
            ),
          ],
        ),
      ),
    );
  }

  String _sortLabel(SortOption o) {
    switch (o) {
      case SortOption.updated:
        return 'Last updated';
      case SortOption.created:
        return 'Created date';
      case SortOption.title:
        return 'Title';
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return 'Good morning';
    } else if (hour >= 12 && hour < 17) {
      return 'Good afternoon';
    } else if (hour >= 17 && hour < 22) {
      return 'Good evening';
    } else {
      return 'Good night';
    }
  }
}

class _NotesPane extends ConsumerWidget {
  const _NotesPane({
    required this.vm,
    required this.viewMode,
    required this.onRefresh,
    required this.onOpenEditor,
    required this.onScrollDirectionChanged,
    required this.onSearch,
  });

  final HomeViewModel vm;
  final ViewMode viewMode;
  final Future<void> Function() onRefresh;
  final void Function({int? id, String? heroTag}) onOpenEditor;
  final void Function(bool isScrollingUp) onScrollDirectionChanged;
  final VoidCallback onSearch;

  String attachmentsDigest(
    List<NoteEntity> notes,
    List<AttachmentEntity> Function(int?) provider,
  ) {
    final buffer = StringBuffer();
    for (final n in notes) {
      buffer.write('${n.id}-${provider(n.id).length};');
    }
    return buffer.toString();
  }

  int _crossAxisCount(double width) {
    if (viewMode == ViewMode.list) return 1;
    if (width >= 1200) return 4;
    if (width >= 900) return 3;
    if (width >= 600) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    double? lastOffset;

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final count = _crossAxisCount(constraints.maxWidth / textScale.clamp(1, 2));
        final gutter = constraints.maxWidth >= 600 ? 24.0 : 16.0;
        final sections = [
          (title: 'Pinned', notes: vm.notes.where((note) => note.isPinned).toList()),
          (title: 'Recent notes', notes: vm.notes.where((note) => !note.isPinned).toList()),
        ];

        final contentKey = ValueKey(
          '${viewMode.name}-${vm.notes.length}-${vm.isLoading}-'
          '${attachmentsDigest(vm.notes, vm.attachmentsFor)}',
        );

        final scrollable = SmoothRefreshIndicator(
          edgeOffset: 8,
          onRefresh: onRefresh,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              final currentOffset = notification.metrics.pixels;
              if (lastOffset != null) {
                final delta = currentOffset - lastOffset!;
                if (delta.abs() > 6) {
                  onScrollDirectionChanged(delta < 0);
                }
              }
              lastOffset = currentOffset;
              return false;
            },
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 8),
                    child: TextButton(
                      onPressed: onSearch,
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
                        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                        ),
                        textStyle: Theme.of(context).textTheme.bodyLarge,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Row(children: [
                        Icon(Icons.search),
                        SizedBox(width: 12),
                        Expanded(child: Text('Search notes')),
                      ]),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
                if (vm.isLoading)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 24),
                    sliver: SliverMasonryGrid.count(
                      crossAxisCount: count,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      itemBuilder: (_, __) => MediaQuery.disableAnimationsOf(context)
                          ? const _NoteSkeleton()
                          : const _NoteSkeleton().animate(onPlay: (c) => c.repeat())
                              .shimmer(duration: 1200.ms),
                      childCount: 6,
                    ),
                  )
                else if (vm.notes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyState(
                      onAction: () => onOpenEditor(),
                    ),
                  )
                else ...[
                  for (final section in sections)
                    if (section.notes.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 12),
                          child: Semantics(
                            header: true,
                            child: Text(
                              section.title,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: section.title == 'Pinned'
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                      (viewMode == ViewMode.grid
                      ? _ContentListBuilder.masonry(
                          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
                          crossAxisCount: count,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          itemCount: section.notes.length,
                          itemBuilder: (context, i) =>
                              _buildNoteItem(context, section.notes[i], ref, isGrid: true),
                        )
                      : _ContentListBuilder.list(
                          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
                          itemCount: section.notes.length,
                          itemBuilder: (context, i) =>
                              _buildNoteItem(context, section.notes[i], ref, isGrid: false),
                        )),
                    ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: _fabClearance(context)),
                  ),
                ],
              ],
            ),
          ),
        );

        return AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero : const Duration(milliseconds: 180),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          // Outgoing feeds must not expose duplicate controls or route Heroes.
          layoutBuilder: (currentChild, previousChildren) =>
              AnimatedSwitcher.defaultLayoutBuilder(currentChild, [
                for (final child in previousChildren)
                  HeroMode(enabled: false, child: Offstage(child: child)),
              ]),
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0, 0.02),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(key: contentKey, child: scrollable),
        );
      },
    );
  }

  Widget _buildNoteItem(
    BuildContext context,
    NoteEntity note,
    WidgetRef ref, {
    required bool isGrid,
  }) {
    final heroTag = note.id == null ? null : 'note-${note.id}';
    final attachments = vm.attachmentsFor(note.id);
    final bgPath = _firstImagePath(attachments);

    Widget card = isGrid
        ? OpenContainer(
            transitionType: ContainerTransitionType.fadeThrough,
            closedElevation: 0,
            openElevation: 0,
            closedColor: Colors.transparent,
            openColor: Theme.of(context).canvasColor,
            closedShape: RoundedRectangleBorder(
              borderRadius: AppRadii.xlRadius,
            ),
            openBuilder: (_, __) => NotePreviewScreen(
              noteId: note.id!,
              heroTag: heroTag,
            ),
            closedBuilder: (context, open) => NoteCard(
              note: note,
              category: note.category,
              updatedAt: note.updatedAt,
              attachments: attachments,
              isList: false,
              heroTag: heroTag,
              backgroundImagePath: bgPath,
              onTap: () async {
                if (note.isLocked) {
                  final ok = await ref
                      .read(lockServiceProvider)
                      .authorizeNote(
                        context: context,
                        noteId: note.id!,
                      );
                  if (!ok) return;
                }
                open();
              },
              onLongPress: () => _showNoteMenu(context, note, heroTag, ref),
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OpenContainer(
              transitionType: ContainerTransitionType.fadeThrough,
              closedElevation: 0,
              openElevation: 0,
              closedColor: Colors.transparent,
              openColor: Theme.of(context).canvasColor,
              closedShape: RoundedRectangleBorder(
                borderRadius: AppRadii.lgRadius,
              ),
              openBuilder: (_, __) => NotePreviewScreen(
                noteId: note.id!,
                heroTag: heroTag,
              ),
              closedBuilder: (context, open) => NoteCard(
                note: note,
                category: note.category,
                updatedAt: note.updatedAt,
                attachments: attachments,
                isList: true,
                heroTag: heroTag,
                backgroundImagePath: bgPath,
                onTap: () async {
                  if (note.isLocked) {
                    final ok = await ref
                        .read(lockServiceProvider)
                        .authorizeNote(
                          context: context,
                          noteId: note.id!,
                        );
                    if (!ok) return;
                  }
                  open();
                },
                onLongPress: () => _showNoteMenu(context, note, heroTag, ref),
              ),
            ),
          );

    if (note.id != null) {
      card = Dismissible(
        key: ValueKey('note-${note.id}'),
        direction: DismissDirection.endToStart,
        background: _dismissBackground(context),
        confirmDismiss: (_) async {
          if (!await ref.read(lockServiceProvider).authorizeNote(context: context,
              noteId: note.id!, operation: NoteOperation.delete) || !context.mounted) {
            return false;
          }
          return _confirmDelete(context);
        },
        onDismissed: (_) =>
            _deleteNoteWithUndo(context, note, attachments, ref),
        child: card,
      );
    }

    return card;
  }

  String? _firstImagePath(List<AttachmentEntity> attachments) {
    for (final a in attachments) {
      final ext = a.extension.toLowerCase();
      if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext)) {
        return a.localPath;
      }
    }
    return null;
  }

  Widget _dismissBackground(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Icon(Icons.delete_forever, color: colors.onErrorContainer),
    );
  }

  Future<void> _togglePin(BuildContext context, NoteEntity note, WidgetRef ref) async {
    final repo = ref.read(noteRepoProvider);
    if (!await ref.read(lockServiceProvider).authorizeNote(context: context,
        noteId: note.id!, operation: NoteOperation.edit)) {
      return;
    }
    final current = await repo.getNote(note.id!, operation: NoteOperation.edit);
    if (current == null) return;
    await repo.upsert(current.copyWith(isPinned: !current.isPinned));
    await ref.read(homeVmProvider).loadNotes();
  }

  Future<void> _toggleLock(
    BuildContext context,
    NoteEntity note,
    WidgetRef ref,
  ) async {
    final ok = await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: note.id!, operation: NoteOperation.changeLock,
        );
    if (!ok) return;
    final repo = ref.read(noteRepoProvider);
    final current = await repo.getNote(note.id!, operation: NoteOperation.changeLock);
    if (current == null) return;
    await repo.upsert(current.copyWith(isLocked: !current.isLocked));
    await ref.read(homeVmProvider).loadNotes();
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete note?'),
            content: const Text('This will remove the note and attachments.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteNoteWithUndo(
    BuildContext context,
    NoteEntity note,
    List<AttachmentEntity> attachments,
    WidgetRef ref,
  ) async {
    if (note.id == null) return;
    final repo = ref.read(noteRepoProvider);
    if (!await ref.read(lockServiceProvider).authorizeNote(context: context,
        noteId: note.id!, operation: NoteOperation.delete)) {
      return;
    }
    await repo.deleteNote(note.id!);
    if (!context.mounted) return;
    await ref.read(homeVmProvider).loadNotes();
    if (!context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Note hidden; retained for recovery'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            if (!context.mounted) { return; }
            if (!await ref.read(lockServiceProvider).authorizeNote(
                context: context, noteId: note.id!, operation: NoteOperation.delete)) { return; }
            try {
              await repo.restoreDeletedNote(note.id!);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Unable to restore note. It remains retained.')));
              }
              return;
            }
            if (context.mounted) {
              await ref.read(homeVmProvider).loadNotes();
            }
          },
        ),
      ),
    );
  }

  Future<void> _shareNoteOptions(
    BuildContext context,
    NoteEntity note,
    WidgetRef ref,
  ) async {
    final repo = ref.read(noteRepoProvider);
    if (!await ref.read(lockServiceProvider).authorizeNote(context: context,
        noteId: note.id!, operation: NoteOperation.share)) {
      return;
    }
    note = (await repo.getNote(note.id!, operation: NoteOperation.share))!;
    final attachments = note.id != null
        ? await repo.listAttachments(note.id!)
        : <AttachmentEntity>[];
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('Share note as PDF (content only)'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _shareNoteAsPdf(note, attachments, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: const Text('Share note + attachments as ZIP'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await _shareNoteAsZip(note, attachments, ref);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Sharing failed. Check that all attachments are available.')));
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<File> _buildNotePdf(NoteEntity note, WidgetRef ref) async {
    note = (await ref.read(noteRepoProvider).getNote(note.id!, operation: NoteOperation.share))!;
    final pdf = pw.Document();
    final text = note.contentPlain.trim().isEmpty
        ? 'No content'
        : note.contentPlain.trim();
    final updatedLabel =
        '${note.updatedAt.year}-${note.updatedAt.month.toString().padLeft(2, '0')}-${note.updatedAt.day.toString().padLeft(2, '0')}';
    pdf.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              note.title.isEmpty ? 'Untitled note' : note.title,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text('Category: ${note.category}'),
            pw.Text('Updated: $updatedLabel'),
            pw.SizedBox(height: 16),
            pw.Text(text),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final nameSafe = (note.title.isEmpty ? 'note' : note.title).replaceAll(
      RegExp(r'[^a-zA-Z0-9-_ ]'),
      '_',
    );
    final file = File('${dir.path}/$nameSafe.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> _shareNoteAsPdf(
    NoteEntity note,
    List<AttachmentEntity> attachments,
    WidgetRef ref,
  ) async {
    final pdfFile = await _buildNotePdf(note, ref);
    if (!ref.context.mounted || !await ref.read(lockServiceProvider).authorizeNote(
        context: ref.context, noteId: note.id!, operation: NoteOperation.share)) {
      return;
    }
    // ignore: deprecated_member_use
    await Share.shareXFiles(
      [XFile(pdfFile.path, name: pdfFile.uri.pathSegments.last)],
      subject: note.title.isEmpty ? 'Shared note' : note.title,
      text: note.contentPlain,
    );
  }

  Future<void> _shareNoteAsZip(
    NoteEntity note,
    List<AttachmentEntity> attachments,
    WidgetRef ref,
  ) async {
    final pdfFile = await _buildNotePdf(note, ref);
    final dir = await getTemporaryDirectory();
    final nameSafe = (note.title.isEmpty ? 'note' : note.title).replaceAll(
      RegExp(r'[^a-zA-Z0-9-_ ]'),
      '_',
    );
    final zipPath =
        '${dir.path}/$nameSafe-${DateTime.now().millisecondsSinceEpoch}.zip';
    final zipFile = await NoteShareArchive.create(pdf: pdfFile,
      attachments: [for (final a in attachments) (path:a.localPath,name:a.name)],
      destination:File(zipPath));

    if (!ref.context.mounted || !await ref.read(lockServiceProvider).authorizeNote(
        context: ref.context, noteId: note.id!, operation: NoteOperation.share)) {
      await zipFile.delete();
      return;
    }
    // ignore: deprecated_member_use
    await Share.shareXFiles(
      [XFile(zipFile.path, name: '$nameSafe.zip')],
      subject: note.title.isEmpty ? 'Shared note' : note.title,
      text: 'Attachments included (${attachments.length}).',
    );
  }

  Future<void> _showNoteMenu(
    BuildContext context,
    NoteEntity note,
    String? heroTag,
    WidgetRef ref,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                ),
                title: Text(note.isPinned ? 'Unpin' : 'Pin'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _togglePin(context, note, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('Share / Print'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _shareNoteOptions(context, note, ref);
                },
              ),
              ListTile(
                leading: Icon(
                  note.isLocked ? Icons.lock_open : Icons.lock_outline,
                ),
                title: Text(note.isLocked ? 'Unlock' : 'Lock'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _toggleLock(context, note, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirmed = await _confirmDelete(context);
                  if (!context.mounted || !confirmed) return;
                  final repo = ref.read(noteRepoProvider);
                  if (!await ref.read(lockServiceProvider).authorizeNote(context: context,
                      noteId: note.id!, operation: NoteOperation.delete)) {
                    return;
                  }
                  final attachments = await repo.listAttachments(note.id!);
                  if (!context.mounted) return;
                  await _deleteNoteWithUndo(context, note, attachments, ref);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// Rest of the widget classes remain the same...


class _AllPane extends ConsumerStatefulWidget {
  const _AllPane({
    required this.notesVm,
    required this.greeting,
    required this.onOpenNote,
    required this.onOpenTaskEditor,
    required this.onShowTasks,
    required this.onShowNotes,
    required this.vaultSession,
  });

  final HomeViewModel notesVm;
  final String greeting;
  final void Function({int? id, String? heroTag}) onOpenNote;
  final Future<void> Function({Task? task}) onOpenTaskEditor;
  final VoidCallback onShowTasks;
  final VoidCallback onShowNotes;
  final VaultSession vaultSession;

  @override
  ConsumerState<_AllPane> createState() => _AllPaneState();
}

class _AllPaneState extends ConsumerState<_AllPane> {
  double _collapseProgress = 0;

  int _crossAxisCount(double width) {
    if (width >= 1200) return 4;
    if (width >= 900) return 3;
    if (width >= 620) return 2;
    return 1;
  }

  int _dueRank(DateTime? dueAt) {
    if (dueAt == null) return 4;
    final local = dueAt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(local.year, local.month, local.day);
    final diff = target.difference(today).inDays;
    if (diff < 0) return 0;
    if (diff == 0) return 1;
    if (diff == 1) return 2;
    return 3;
  }

  List<Task> _focusNowTasks(List<Task> tasks, FocusSort sort) {
    final now = DateTime.now();
    final soon = now.add(const Duration(days: 3));
    final filtered = tasks.where(
      (t) =>
          !t.isCompleted &&
          (t.priority == kPriorityHigh ||
              (t.dueAt != null && t.dueAt!.toLocal().isBefore(soon))),
    );

    final sorted = filtered.toList()
      ..sort((a, b) {
        switch (sort) {
          case FocusSort.priority:
            final dueCompare = _dueRank(a.dueAt).compareTo(_dueRank(b.dueAt));
            if (dueCompare != 0) return dueCompare;
            final priority = a.priority.compareTo(b.priority);
            if (priority != 0) return priority;
            return b.updatedAt.compareTo(a.updatedAt);
          case FocusSort.due:
            final dueCompare = _dueRank(a.dueAt).compareTo(_dueRank(b.dueAt));
            if (dueCompare != 0) return dueCompare;
            final aDue = a.dueAt?.toLocal();
            final bDue = b.dueAt?.toLocal();
            if (aDue != null && bDue != null) {
              return aDue.compareTo(bDue);
            }
            return a.priority.compareTo(b.priority);
          case FocusSort.updated:
            return b.updatedAt.compareTo(a.updatedAt);
        }
      });

    return sorted.take(6).toList();
  }

  int _attachmentTotal(HomeViewModel vm) {
    var total = 0;
    for (final n in vm.notes) {
      total += vm.attachmentsFor(n.id).length;
    }
    return total;
  }

  String? _firstImagePath(List<AttachmentEntity> attachments) {
    for (final a in attachments) {
      final ext = a.extension.toLowerCase();
      if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext)) {
        return a.localPath;
      }
    }
    return null;
  }

  DateTime _noteRecency(NoteEntity note) {
    return note.updatedAt.isAfter(note.createdAt)
        ? note.updatedAt
        : note.createdAt;
  }

  List<NoteEntity> _recentNotes(List<NoteEntity> notes) {
    final sorted = [...notes]
      ..sort((a, b) => _noteRecency(b).compareTo(_noteRecency(a)));
    return sorted.take(4).toList();
  }

  void _handleScroll(double offset) {
    final next = (offset / 120).clamp(0.0, 1.0);
    if ((next - _collapseProgress).abs() > 0.02) {
      setState(() => _collapseProgress = next);
    }
  }

  Future<void> _openVault(
    BuildContext context,
    List<NoteEntity> lockedNotes,
  ) async {
    if (lockedNotes.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No locked notes yet.')),
      );
      return;
    }
    final lockService = ref.read(lockServiceProvider);
    final ok = await widget.vaultSession.ensureUnlocked(
      context,
      lockService,
      reason: 'Authenticate to view private notes',
    );
    if (!ok || !mounted) return;
    final repo = ref.read(noteRepoProvider);
    final authorizedNotes = <NoteEntity>[];
    for (final summary in lockedNotes) {
      final note = await repo.getNote(summary.id!);
      if (note != null) authorizedNotes.add(note);
    }
    lockedNotes = authorizedNotes;
    await widget.notesVm.loadNotes();
    if (!context.mounted) return;
    await showLockedNotesSheet(
      context: context,
      vaultSession: widget.vaultSession,
      notes: lockedNotes,
      attachmentsFor: widget.notesVm.attachmentsFor,
      onOpenFullPage: () => _pushLockedPage(lockedNotes),
    );
  }

  Future<void> _openAttachments(BuildContext context) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AttachmentsScreen()));
  }

  void _pushLockedPage(List<NoteEntity> lockedNotes) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LockedNotesPage(
          notes: lockedNotes,
          attachmentsFor: widget.notesVm.attachmentsFor,
          vaultSession: widget.vaultSession,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tasksVm = ref.watch(tasksVmProvider);
    final notesVm = widget.notesVm;
    final viewMode = notesVm.viewMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridCount = _crossAxisCount(constraints.maxWidth);
        final allTasks = tasksVm.allTasks;
        final focusTasks = _focusNowTasks(allTasks, tasksVm.focusSort);
        final recentNotes = _recentNotes(notesVm.notes);
        final lockedNotes = notesVm.notes.where((n) => n.isLocked).toList();
        final attachmentsTotal = _attachmentTotal(notesVm);

        return SmoothRefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              ref.read(homeVmProvider).loadNotes(),
              ref.read(tasksVmProvider).load(),
            ]);
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollUpdateNotification) {
                _handleScroll(notification.metrics.pixels);
              }
              return false;
            },
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: _GreetingHeader(greeting: widget.greeting),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SearchScreen()),
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        backgroundColor: colors.surfaceContainerLow,
                        foregroundColor: colors.onSurfaceVariant,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: colors.outlineVariant.withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                        ),
                        textStyle: Theme.of(context).textTheme.bodyLarge,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.search),
                          SizedBox(width: 12),
                          Expanded(child: Text('Search notes and tasks')),
                        ],
                      ),
                    ),
                  ),
                ),
                // 3. RECENT NOTES SECTION (Notes-First Discovery)
                SliverToBoxAdapter(
                  child: _DashboardSectionHeader(
                    title: 'Recent notes',
                    subtitle: 'Latest captured thoughts',
                    action: TextButton(
                      onPressed: widget.onShowNotes,
                      child: const Text('View all'),
                    ),
                  ),
                ),
                if (notesVm.isLoading && recentNotes.isEmpty)
                  _ContentListBuilder.masonry(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    crossAxisCount: gridCount,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    itemCount: 6,
                    itemBuilder: (context, __) => MediaQuery.disableAnimationsOf(context)
                        ? const _NoteSkeleton()
                        : const _NoteSkeleton()
                            .animate(onPlay: (c) => c.repeat())
                            .shimmer(duration: 1200.ms),
                  )
                else if (recentNotes.isEmpty)
                  SliverToBoxAdapter(
                    child: _RecentNotesDashboardEmpty(
                      onAddNote: () => widget.onOpenNote(),
                    ),
                  )
                else
                  (viewMode == ViewMode.grid
                      ? _ContentListBuilder.masonry(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          crossAxisCount: gridCount,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          itemCount: recentNotes.length,
                          itemBuilder: (context, index) {
                            final note = recentNotes[index];
                            final attachments = notesVm.attachmentsFor(note.id);
                            final heroTag = note.id == null
                                ? null
                                : 'dash-note-${note.id}';
                            final bgPath = _firstImagePath(attachments);
                            return OpenContainer(
                              transitionType: ContainerTransitionType.fadeThrough,
                              closedElevation: 0,
                              openElevation: 0,
                              closedColor: Colors.transparent,
                              openColor: Theme.of(context).canvasColor,
                              closedShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              openBuilder: (_, __) => NotePreviewScreen(
                                noteId: note.id!,
                                heroTag: heroTag,
                              ),
                              closedBuilder: (context, open) => NoteCard(
                                note: note,
                                category: note.category,
                                updatedAt: note.updatedAt,
                                attachments: attachments,
                                heroTag: heroTag,
                                backgroundImagePath: bgPath,
                                onTap: () async {
                                  if (note.isLocked) {
                                    final ok = await ref
                                        .read(lockServiceProvider)
                                        .authorizeNote(
                                          context: context,
                                          noteId: note.id!,
                                        );
                                    if (!ok) return;
                                  }
                                  open();
                                },
                                onLongPress: () => widget.onOpenNote(
                                  id: note.id,
                                  heroTag: heroTag,
                                ),
                              ),
                            );
                          },
                        )
                      : _ContentListBuilder.list(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          itemCount: recentNotes.length,
                          itemBuilder: (context, index) {
                            final note = recentNotes[index];
                            final attachments = notesVm.attachmentsFor(note.id);
                            final heroTag = note.id == null
                                ? null
                                : 'dash-note-${note.id}';
                            final bgPath = _firstImagePath(attachments);
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              child: OpenContainer(
                                transitionType:
                                    ContainerTransitionType.fadeThrough,
                                closedElevation: 0,
                                openElevation: 0,
                                closedColor: Colors.transparent,
                                openColor: Theme.of(context).canvasColor,
                                closedShape: const RoundedRectangleBorder(
                                  borderRadius: AppRadii.lgRadius,
                                ),
                                openBuilder: (_, __) => NotePreviewScreen(
                                  noteId: note.id!,
                                  heroTag: heroTag,
                                ),
                                closedBuilder: (context, open) => NoteCard(
                                  note: note,
                                  category: note.category,
                                  updatedAt: note.updatedAt,
                                  attachments: attachments,
                                  heroTag: heroTag,
                                  backgroundImagePath: bgPath,
                                  isList: true,
                                  onTap: () async {
                                    if (note.isLocked) {
                                      final ok = await ref
                                          .read(lockServiceProvider)
                                          .authorizeNote(
                                            context: context,
                                            noteId: note.id!,
                                          );
                                      if (!ok) return;
                                    }
                                    open();
                                  },
                                  onLongPress: () => widget.onOpenNote(
                                    id: note.id,
                                    heroTag: heroTag,
                                  ),
                                ),
                              ),
                            );
                          },
                        )),
                // 4. FOCUS NOW SECTION (Actionable Tasks)
                SliverToBoxAdapter(
                  child: _DashboardSectionHeader(
                    title: 'Focus now',
                    subtitle: 'Priority and upcoming tasks',
                    action: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Mark all done',
                          iconSize: 20,
                          visualDensity: VisualDensity.compact,
                          onPressed: focusTasks.isEmpty
                              ? null
                              : () async {
                                  try {
                                    await ref
                                        .read(tasksVmProvider)
                                        .markTasksComplete(focusTasks);
                                  } catch (_) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(
                                      context,
                                    ).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not complete all focus tasks.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.done_all),
                        ),
                        PopupMenuButton<FocusSort>(
                          tooltip: 'Sort focus tasks',
                          iconSize: 20,
                          onSelected: ref.read(tasksVmProvider).setFocusSort,
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: FocusSort.priority,
                              child: Text('Priority first'),
                            ),
                            PopupMenuItem(
                              value: FocusSort.due,
                              child: Text('Due date'),
                            ),
                            PopupMenuItem(
                              value: FocusSort.updated,
                              child: Text('Recently updated'),
                            ),
                          ],
                          icon: const Icon(Icons.sort),
                        ),
                        TextButton(
                          onPressed: widget.onShowTasks,
                          child: const Text('Open tasks'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (tasksVm.isLoading)
                  const _FocusListSkeleton()
                else if (focusTasks.isEmpty)
                  SliverToBoxAdapter(
                    child: _FocusEmpty(
                      onAddTask: () => widget.onOpenTaskEditor(),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 230,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (context, index) {
                          final task = focusTasks[index];
                          return SizedBox(
                            width: 320,
                            child: _FocusCard(
                              task: task,
                              onOpen: () => widget.onOpenTaskEditor(task: task),
                              onToggle: () async {
                                HapticFeedback.lightImpact();
                                final ok = await ref
                                    .read(tasksVmProvider)
                                    .toggleCompleteSafe(task);
                                if (!ok && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not update task. Please try again.',
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          );
                        },
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemCount: focusTasks.length,
                      ),
                    ),
                  ),
                // 5. QUICK ACCESS SECTION (Consolidated Utilities)
                const SliverToBoxAdapter(
                  child: _DashboardSectionHeader(
                    title: 'Quick access',
                    subtitle: 'Files and private vault',
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final fileCard = _QuickAccessCard(
                          title: 'File Manager',
                          subtitle: attachmentsTotal == 1
                              ? '1 attached file'
                              : '$attachmentsTotal attached files',
                          icon: Icons.folder_open_outlined,
                          onTap: () => _openAttachments(context),
                        );
                        final vaultCard = AnimatedBuilder(
                          animation: widget.vaultSession,
                          builder: (context, _) => _QuickAccessCard(
                            title: 'Private Vault',
                            subtitle: lockedNotes.isEmpty
                                ? 'No locked notes'
                                : '${lockedNotes.length} locked ${lockedNotes.length == 1 ? 'note' : 'notes'}',
                            icon: lockedNotes.isEmpty
                                ? Icons.lock_outline_rounded
                                : (widget.vaultSession.unlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.lock_outline_rounded),
                            onTap: () => _openVault(context, lockedNotes),
                          ),
                        );

                        if (c.maxWidth >= 540) {
                          return Row(
                            children: [
                              Expanded(child: fileCard),
                              const SizedBox(width: 12),
                              Expanded(child: vaultCard),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            fileCard,
                            const SizedBox(height: 8),
                            vaultCard,
                          ],
                        );
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                    child: SizedBox(height: _fabClearance(context)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DashboardSectionHeader extends StatelessWidget {
  const _DashboardSectionHeader({
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class _RecentNotesDashboardEmpty extends StatelessWidget {
  const _RecentNotesDashboardEmpty({required this.onAddNote});

  final VoidCallback onAddNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: AppRadii.lgRadius,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_stories_outlined,
                size: 20,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No notes yet',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap "New note" to begin writing.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onAddNote,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Write'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  const _QuickAccessCard({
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
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgRadius,
        splashColor: colors.primary.withValues(alpha: 0.1),
        highlightColor: colors.primary.withValues(alpha: 0.05),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.onSurface.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _FocusCard extends StatelessWidget {
  const _FocusCard({
    required this.task,
    required this.onToggle,
    required this.onOpen,
  });

  final Task task;
  final Future<void> Function() onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final due = task.dueAt?.toLocal();
    final dueLabel = due == null ? 'No date' : _friendlyDate(context, due);
    final priorityColor = _priorityColor(task.priority, colors);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadii.lgRadius,
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.surfaceContainerHighest, colors.surface],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: colors.onSurface.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: priorityColor.withValues(alpha: 0.14),
                      borderRadius: AppRadii.mdRadius,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.flash_on, size: 14, color: priorityColor),
                        const SizedBox(width: 6),
                        Text(
                          'Priority',
                          style: theme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: priorityColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: task.isCompleted ? 'Mark active' : 'Mark done',
                    onPressed: () async => await onToggle(),
                    icon: Icon(
                      task.isCompleted
                          ? Icons.check_circle
                          : Icons.check_circle_outline,
                      color: task.isCompleted
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (task.description?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Text(
                  task.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    dueLabel,
                    style: theme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  priorityPill(task.priority, colors),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusEmpty extends StatelessWidget {
  const _FocusEmpty({required this.onAddTask});

  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: Container(
        constraints: const BoxConstraints(minHeight: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: AppRadii.lgRadius,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.bolt, color: colors.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No focus tasks',
                    style: theme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add a high-priority task.',
                    style: theme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FilledButton.icon(
                onPressed: onAddTask,
                icon: const Icon(Icons.add),
                label: const Text('New task'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusListSkeleton extends StatelessWidget {
  const _FocusListSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return _ContentListBuilder.list(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
      itemCount: 3,
      itemBuilder: (_, __) => Container(
        height: 82,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 12,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10,
                    width: 120,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 60,
              height: 24,
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: AppRadii.mdRadius,
              ),
            ),
          ],
        ),
      ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms),
    );
  }
}

class _TasksPane extends ConsumerStatefulWidget {
  const _TasksPane({required this.onOpenTaskEditor, required this.onOpenNote});

  final Future<void> Function({Task? task}) onOpenTaskEditor;
  final void Function({int? id, String? heroTag}) onOpenNote;

  @override
  ConsumerState<_TasksPane> createState() => _TasksPaneState();
}

class _TasksPaneState extends ConsumerState<_TasksPane> {
  final Set<int> _expandedTaskIds = {};

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(tasksVmProvider);
    final allTasks = vm.allTasks;
    final allCount = allTasks.length;
    final pendingCount = allTasks.where((t) => !t.isCompleted).length;
    final doneCount = allTasks.where((t) => t.isCompleted).length;
    final priorityCount =
        allTasks.where((t) => t.priority == kPriorityHigh).length;
    final visibleTasks = vm.tasks;
    final groups = _buildTaskGroups(visibleTasks);

    return SmoothRefreshIndicator(
      onRefresh: () => ref.read(tasksVmProvider).load(),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(
                'Tasks',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SearchScreen(),
                  ),
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainerLow,
                  foregroundColor:
                      Theme.of(context).colorScheme.onSurfaceVariant,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                  ),
                  textStyle: Theme.of(context).textTheme.bodyLarge,
                  alignment: Alignment.centerLeft,
                ),
                child: const Row(
                  children: [
                    Icon(Icons.search),
                    SizedBox(width: 12),
                    Expanded(child: Text('Search tasks')),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  _filterChip(
                    context,
                    'All',
                    allCount,
                    vm.filter == TaskFilter.all,
                    () => ref.read(tasksVmProvider).setFilter(TaskFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    context,
                    'Pending',
                    pendingCount,
                    vm.filter == TaskFilter.active,
                    () =>
                        ref.read(tasksVmProvider).setFilter(TaskFilter.active),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    context,
                    'Done',
                    doneCount,
                    vm.filter == TaskFilter.done,
                    () => ref.read(tasksVmProvider).setFilter(TaskFilter.done),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    context,
                    'Priority',
                    priorityCount,
                    vm.filter == TaskFilter.priority,
                    () => ref
                        .read(tasksVmProvider)
                        .setFilter(TaskFilter.priority),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: const SizedBox(height: 8)),
          if (vm.isLoading)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList.builder(
                itemCount: 6,
                itemBuilder: (_, __) => const _TaskSkeleton(),
              ),
            )
          else if (visibleTasks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: vm.allTasks.isEmpty
                  ? _EmptyTasks(
                      onAction: () => widget.onOpenTaskEditor(),
                    )
                  : _FilteredEmptyTasks(
                      filter: vm.filter,
                      search: vm.search,
                      onClear: () {
                        ref.read(tasksVmProvider).setFilter(TaskFilter.all);
                        ref.read(tasksVmProvider).setSearch('');
                      },
                    ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final group = groups[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: StickyHeader(
                        header: _TaskSectionHeader(
                          label: group.label,
                          color: group.color,
                          count: group.tasks.length,
                        ),
                        content: Column(
                          children: [
                            for (final task in group.tasks)
                              _TaskRow(
                                key: ValueKey('task-${task.id}'),
                                task: task,
                                subtasks: vm.subtasksFor(task.id),
                                isExpanded: _expandedTaskIds.contains(task.id),
                                onToggleExpanded: () =>
                                    _toggleExpanded(task.id),
                                onToggle: () async {
                                  HapticFeedback.lightImpact();
                                  final wasCompleted = task.isCompleted;
                                  await ref
                                      .read(tasksVmProvider)
                                      .toggleComplete(task);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(wasCompleted
                                          ? 'Task marked pending'
                                          : 'Task completed'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 3),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        onPressed: () {
                                          ref
                                              .read(tasksVmProvider)
                                              .toggleComplete(task);
                                        },
                                      ),
                                    ),
                                  );
                                },
                                onDelete: () async {
                                  final confirmed =
                                      await _confirmDelete(context);
                                  if (!confirmed) {
                                    return;
                                  }
                                  HapticFeedback.heavyImpact();
                                  await ref
                                      .read(tasksVmProvider)
                                      .delete(task);
                                },
                                onEdit: () =>
                                    widget.onOpenTaskEditor(task: task),
                                onOpenLinkedNote: task.noteId == null
                                    ? null
                                    : () => widget.onOpenNote(id: task.noteId),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: groups.length,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: _fabClearance(context)),
          ),
        ],
      ),
    );
  }

  void _toggleExpanded(int taskId) {
    setState(() {
      if (_expandedTaskIds.contains(taskId)) {
        _expandedTaskIds.remove(taskId);
      } else {
        _expandedTaskIds.add(taskId);
      }
    });
  }

  List<_TaskGroup> _buildTaskGroups(List<Task> tasks) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final overdue = <Task>[];
    final todayTasks = <Task>[];
    final upcoming = <Task>[];
    final completed = <Task>[];

    for (final task in tasks) {
      if (task.isCompleted) {
        completed.add(task);
        continue;
      }
      final due = task.dueAt?.toLocal();
      if (due == null) {
        upcoming.add(task);
        continue;
      }
      final dueDate = DateTime(due.year, due.month, due.day);
      if (dueDate.isBefore(today)) {
        overdue.add(task);
      } else if (dueDate == today) {
        todayTasks.add(task);
      } else {
        upcoming.add(task);
      }
    }

    final colors = Theme.of(context).colorScheme;
    final groups = [
      _TaskGroup(label: 'Overdue', color: colors.error, tasks: overdue),
      _TaskGroup(label: 'Today', color: colors.primary, tasks: todayTasks),
      _TaskGroup(label: 'Upcoming', color: colors.onSurfaceVariant, tasks: upcoming),
      if (completed.isNotEmpty)
        _TaskGroup(label: 'Completed', color: colors.outline, tasks: completed),
    ];
    return groups.where((g) => g.tasks.isNotEmpty).toList();
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: const RoundedRectangleBorder(borderRadius: AppRadii.dialogRadius),
            title: const Text('Delete task?'),
            content: const Text('This will remove the task permanently.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _filterChip(
    BuildContext context,
    String label,
    int count,
    bool selected,
    VoidCallback onTap,
  ) {
    return FilterChip(
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      label: Text('$label ($count)'),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _TaskSkeleton extends StatelessWidget {
  const _TaskSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppRadii.lgRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 60,
                height: 12,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 12,
            width: 140,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms);
  }
}

class _TaskGroup {
  const _TaskGroup({
    required this.label,
    required this.color,
    required this.tasks,
  });

  final String label;
  final Color color;
  final List<Task> tasks;
}

class _TaskSectionHeader extends StatelessWidget {
  const _TaskSectionHeader({
    required this.label,
    required this.color,
    this.count,
  });

  final String label;
  final Color color;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            count != null ? '$label ($count)' : label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _RoundCheckbox extends StatelessWidget {
  const _RoundCheckbox({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final borderColor = value ? colors.primary : colors.outline;
    final fillColor = value ? colors.primary : Colors.transparent;
    return InkWell(
      onTap: onChanged,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: fillColor,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 2),
        ),
        child: value
            ? Icon(Icons.check, size: 16, color: colors.onPrimary)
            : null,
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.subtasks,
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
    required this.onToggleExpanded,
    required this.isExpanded,
    this.onOpenLinkedNote,
  });

  final Task task;
  final List<TaskSubtask> subtasks;
  final Future<void> Function() onToggle;
  final Future<void> Function() onDelete;
  final VoidCallback onEdit;
  final VoidCallback onToggleExpanded;
  final bool isExpanded;
  final VoidCallback? onOpenLinkedNote;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final due = task.dueAt?.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue = due != null &&
        !task.isCompleted &&
        DateTime(due.year, due.month, due.day).isBefore(today);
    final dueLabel = task.dueAt == null
        ? null
        : _friendlyDate(context, task.dueAt!.toLocal());
    final extraSubtasks = subtasks.length > 2 ? subtasks.length - 2 : 0;
    final background = task.priority == kPriorityHigh && !task.isCompleted
        ? colors.error.withValues(alpha: 0.05)
        : colors.surfaceContainerLowest;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Slidable(
        key: key,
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
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.lgRadius,
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          child: InkWell(
            borderRadius: AppRadii.lgRadius,
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _RoundCheckbox(
                    value: task.isCompleted,
                    onChanged: () => onToggle(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: task.isCompleted
                                    ? colors.onSurface.withValues(alpha: 0.45)
                                    : colors.onSurface,
                                decoration: task.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (task.priority == kPriorityHigh)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.errorContainer,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'High',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.onErrorContainer,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                ),
                              ),
                            if (dueLabel != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.schedule,
                                    size: 13,
                                    color: isOverdue
                                        ? colors.error
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    dueLabel,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: isOverdue
                                              ? colors.error
                                              : colors.onSurfaceVariant,
                                          fontWeight: isOverdue
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                  ),
                                ],
                              ),
                            if (subtasks.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.checklist,
                                    size: 13,
                                    color: colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${subtasks.where((s) => s.isCompleted).length}/${subtasks.length}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            if (onOpenLinkedNote != null)
                              InkWell(
                                onTap: onOpenLinkedNote,
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2, vertical: 1),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.link,
                                          size: 14, color: colors.primary),
                                      const SizedBox(width: 2),
                                      Text(
                                        'Note',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: colors.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (isExpanded && task.description?.isNotEmpty == true) ...[
                          const SizedBox(height: 6),
                          Text(
                            task.description!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (isExpanded && subtasks.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          ...subtasks.take(2).map(
                                (s) => Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Row(
                                    children: [
                                      Icon(
                                        s.isCompleted
                                            ? Icons.check_circle
                                            : Icons.circle_outlined,
                                        size: 14,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          s.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          if (extraSubtasks > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              '+$extraSubtasks more',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  if (onOpenLinkedNote != null) ...[
                    const SizedBox(width: 8),
                    InkResponse(
                      onTap: onOpenLinkedNote,
                      radius: 16,
                      child: Icon(Icons.link,
                          size: 16, color: colors.primary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ).animate().fadeIn(duration: 250.ms),
      ),
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your quiet space for notes, tasks, and daily focus.',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

enum _ContentListType { list, masonry }

class _ContentListBuilder extends StatelessWidget {
  const _ContentListBuilder.list({
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
  }) : type = _ContentListType.list,
       crossAxisCount = null,
       mainAxisSpacing = 0,
       crossAxisSpacing = 0,
       staggerDelay = const Duration(milliseconds: 40);

  const _ContentListBuilder.masonry({
    required this.itemCount,
    required this.itemBuilder,
    required this.crossAxisCount,
    this.padding = EdgeInsets.zero,
    this.mainAxisSpacing = 12,
    this.crossAxisSpacing = 12,
  }) : type = _ContentListType.masonry,
       staggerDelay = const Duration(milliseconds: 40);

  final _ContentListType type;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final int? crossAxisCount;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final Duration staggerDelay;

  @override
  Widget build(BuildContext context) {
    Widget wrap(int index) => MediaQuery.disableAnimationsOf(context)
        ? itemBuilder(context, index) : _animated(itemBuilder(context, index), index);

    final sliver = switch (type) {
      _ContentListType.list => SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => wrap(index),
          childCount: itemCount,
        ),
      ),
      _ContentListType.masonry => SliverMasonryGrid.count(
        crossAxisCount: crossAxisCount ?? 2,
        mainAxisSpacing: mainAxisSpacing,
        crossAxisSpacing: crossAxisSpacing,
        childCount: itemCount,
        itemBuilder: (context, index) => wrap(index),
      ),
    };

    return SliverPadding(padding: padding, sliver: sliver);
  }

  Widget _animated(Widget child, int index) {
    final delayMs = staggerDelay.inMilliseconds * (index > 200 ? 200 : index);
    final delay = Duration(milliseconds: delayMs);
    return child
        .animate(delay: delay)
        .fadeIn(duration: 260.ms, curve: Curves.easeOut)
        .slideY(
          begin: 0.06,
          end: 0,
          duration: 260.ms,
          curve: Curves.easeOutCubic,
        );
  }
}

class _NoteSkeleton extends StatelessWidget {
  const _NoteSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final skeletonBarColor = colors.onSurface.withValues(alpha: 0.08);

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 16,
            width: 120,
            decoration: BoxDecoration(
              color: skeletonBarColor,
              borderRadius: AppRadii.mdRadius,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 14,
            width: 70,
            decoration: BoxDecoration(
              color: skeletonBarColor,
              borderRadius: AppRadii.mdRadius,
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            fit: FlexFit.loose,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: skeletonBarColor,
                  borderRadius: AppRadii.mdRadius,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onAction});

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Widget content = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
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
                  Icons.auto_stories_outlined,
                  size: 40,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  'Every thought starts somewhere.',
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
                'Capture an idea, write a thought, or save something worth remembering.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              if (onAction != null) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Create your first note'),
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

    if (reduceMotion) {
      return content;
    }

    return content
        .animate()
        .fadeIn(duration: 180.ms, curve: Curves.easeOut);
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({this.onAction});

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Widget content = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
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
                  Icons.task_alt_rounded,
                  size: 40,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  'No tasks yet',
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
                'Add a task to organize your day and track your priorities.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              if (onAction != null) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Create your first task'),
                  style: FilledButton.styleFrom(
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

    if (reduceMotion) {
      return content;
    }

    return content
        .animate()
        .fadeIn(duration: 180.ms, curve: Curves.easeOut);
  }
}

class _FilteredEmptyTasks extends StatelessWidget {
  const _FilteredEmptyTasks({
    required this.filter,
    required this.search,
    required this.onClear,
  });

  final TaskFilter filter;
  final String search;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    String title;
    String message;
    IconData icon;

    if (search.trim().isNotEmpty) {
      icon = Icons.search_off_rounded;
      title = 'No matching tasks';
      message = 'No tasks found for "$search". Try checking for typos or clear your search.';
    } else {
      switch (filter) {
        case TaskFilter.active:
          icon = Icons.task_alt_rounded;
          title = 'All caught up!';
          message = 'You have no pending tasks. Enjoy your day or create a new one.';
          break;
        case TaskFilter.done:
          icon = Icons.done_all_rounded;
          title = 'No completed tasks';
          message = 'Tasks you finish will be archived here for your records.';
          break;
        case TaskFilter.priority:
          icon = Icons.star_border_rounded;
          title = 'No priority tasks';
          message = 'Mark high-priority tasks to keep your top goals in focus.';
          break;
        case TaskFilter.all:
          icon = Icons.task_alt_rounded;
          title = 'No tasks found';
          message = 'No tasks match the current criteria.';
          break;
      }
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 32, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('View all tasks'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.destinations,
    required this.onSelect,
    required this.selectedIndex,
  });

  final List<_NavDestination> destinations;
  final void Function(String route) onSelect;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final workspaceDestinations = destinations.take(4).toList();
    final personalDestinations = destinations.skip(4).toList();

    return Drawer(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _DrawerBranding(),
            Divider(
              height: 1,
              thickness: 1,
              color: colors.outlineVariant.withValues(alpha: 0.35),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(
                      'Workspace',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  for (final d in workspaceDestinations)
                    _buildDrawerTile(
                      context,
                      d,
                      destinations.indexOf(d) == selectedIndex,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.outlineVariant.withValues(alpha: 0.3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Text(
                      'Personal & Preferences',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  for (final d in personalDestinations)
                    _buildDrawerTile(
                      context,
                      d,
                      destinations.indexOf(d) == selectedIndex,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerTile(
    BuildContext context,
    _NavDestination d,
    bool isSelected,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final iconData = isSelected ? (d.selectedIcon ?? d.icon) : d.icon;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Tooltip(
        message: d.label,
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.fullRadius,
            ),
            selected: isSelected,
            selectedTileColor: colors.primaryContainer.withValues(alpha: 0.35),
            selectedColor: colors.primary,
            textColor: colors.onSurfaceVariant,
            iconColor: colors.onSurfaceVariant,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            minVerticalPadding: 12,
            leading: Icon(
              iconData,
              color: isSelected ? colors.primary : colors.onSurfaceVariant,
              size: 24,
            ),
            title: Text(
              d.label,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? colors.onSurface : colors.onSurfaceVariant,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              onSelect(d.route);
            },
          ),
        ),
      ),
    );
  }
}

class _DrawerBranding extends StatelessWidget {
  const _DrawerBranding();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: AppRadii.mdRadius,
            ),
            child: Icon(
              Icons.draw_rounded,
              size: 24,
              color: colors.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'NoteHaven',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Offline personal sanctuary',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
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

class _NavDestination {
  const _NavDestination({
    required this.icon,
    this.selectedIcon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String route;
}

Widget priorityPill(int priority, ColorScheme colors) {
  final color = _priorityColor(priority, colors);
  final label = priority == kPriorityHigh
      ? 'High'
      : priority == kPriorityLow
      ? 'Low'
      : 'Med';
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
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
    final weekday = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ][target.weekday - 1];
    return '$weekday, $time';
  }
  return '${target.year}/${target.month}/${target.day}, $time';
}
