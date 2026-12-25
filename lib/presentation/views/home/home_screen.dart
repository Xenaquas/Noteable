import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:animations/animations.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/services/note_share_archive.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/services/note_authorization.dart';
import '../../../data/local/databases/app_drift_database.dart';
import '../../../domain/entities/attachment_entity.dart';
import '../../../domain/entities/note_entity.dart';
import '../../shell/adaptive_navigation.dart';
import '../../shell/app_destinations.dart';
import '../../shell/radial_quick_create.dart';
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
import 'widgets/home_dashboard.dart';
import 'widgets/locked_vault.dart';
import 'widgets/notes_library_components.dart';
import 'widgets/tasks_workspace_components.dart';
import '../about/about_screen.dart';
import '../settings/notification_center_screen.dart';

double _fabClearance(BuildContext context) {
  return math.max(
    104.0,
    AppShellInsets.floatingActionContentClearance(context) + 20.0,
  );
}

enum _MoreAction {
  sortNotes,
  goToToday,
  privateNotes,
  fileManager,
  reminders,
  settings,
  about,
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.initialTabIndex = 1});

  final int initialTabIndex;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _openingEditor = false;
  bool _openingTask = false;
  bool _openingSchedule = false;
  bool _quickCreateOpen = false;
  bool _drawerOpen = false;
  final FocusNode _menuFocus = FocusNode(debugLabel: 'navigation menu');
  int _scheduleRevision = 0;
  DateTime? _scheduleInitialDay;
  late final VaultSession _vaultSession;

  late int _selectedIndex;
  late Set<int> _visitedTabs;

  @override
  void initState() {
    super.initState();
    _vaultSession = VaultSession(ref.read(noteAuthorizationProvider));
    _selectedIndex = widget.initialTabIndex.clamp(0, AppTab.values.length - 1);
    _visitedTabs = {_selectedIndex};
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(homeVmProvider).init();
    });
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _menuFocus.dispose();
    _vaultSession.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(homeVmProvider).loadNotes();
      ref.read(tasksVmProvider).loadSafely();
      ref.invalidate(homeTodaySchedulesProvider);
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
    } finally {
      _openingEditor = false;
    }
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
    } finally {
      _openingTask = false;
    }
  }

  bool _isNavigating = false;

  void _selectTab(int index) {
    final safeIndex = index.clamp(0, AppTab.values.length - 1);
    if (_selectedIndex == safeIndex && !_quickCreateOpen) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedIndex = safeIndex;
      _visitedTabs.add(safeIndex);
      _quickCreateOpen = false;
    });
  }

  void _handleNav(String route) {
    final tab = appTabForRoute(route);
    if (tab != null) {
      _selectTab(tab.index);
      return;
    }
    if (route == '/private') {
      _openPrivateNotes();
      return;
    }
    if (route == '/attachments') {
      _openUtility(const AttachmentsScreen());
      return;
    }
    if (route == '/reminders') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationCenterScreen()),
      );
      return;
    }
    if (route == '/backup') {
      _openSettings(showBackup: true);
      return;
    }
    if (route == '/settings') {
      _openSettings();
      return;
    }
    if (route == '/about') {
      _openUtility(const AboutScreen());
      return;
    }
  }

  void _setQuickCreateOpen(bool open) {
    if (_quickCreateOpen == open) return;
    setState(() {
      _quickCreateOpen = open;
    });
  }

  void _handleEscape() {
    if (_drawerOpen || (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }
    if (_quickCreateOpen) {
      _setQuickCreateOpen(false);
      return;
    }
    if (_selectedIndex != AppTab.home.index) {
      _selectTab(AppTab.home.index);
    }
  }

  Future<void> _openSearch() async {
    _setQuickCreateOpen(false);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          onOpenSchedule: (schedule) {
            if (!mounted) return;
            Navigator.of(context).pop();
            setState(() {
              _selectedIndex = AppTab.schedule.index;
              _visitedTabs.add(AppTab.schedule.index);
              _scheduleInitialDay = schedule.startAt.toLocal();
              _scheduleRevision++;
              _quickCreateOpen = false;
            });
          },
        ),
      ),
    );
  }

  Future<void> _openNotePreview(NoteEntity note) async {
    final id = note.id;
    if (id == null) return;
    if (note.isLocked) {
      final authorized = await ref
          .read(lockServiceProvider)
          .authorizeNote(context: context, noteId: id);
      if (!authorized || !mounted) return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => NotePreviewScreen(noteId: id)));
  }

  Future<void> _handleMoreAction(_MoreAction action) async {
    _setQuickCreateOpen(false);
    switch (action) {
      case _MoreAction.sortNotes:
        _showSortSheet(ref.read(homeVmProvider));
        break;
      case _MoreAction.goToToday:
        setState(() {
          _scheduleInitialDay = null;
          _scheduleRevision++;
        });
        break;
      case _MoreAction.privateNotes:
        await _openPrivateNotes();
        break;
      case _MoreAction.fileManager:
        _handleNav('/attachments');
        break;
      case _MoreAction.reminders:
        _handleNav('/reminders');
        break;
      case _MoreAction.settings:
        _handleNav('/settings');
        break;
      case _MoreAction.about:
        _handleNav('/about');
        break;
    }
  }

  Future<void> _openUtility(Widget screen) async {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;
    try {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => screen));
    } finally {
      _isNavigating = false;
    }
  }

  Future<void> _openSettings({bool showBackup = false}) async {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SettingsScreen(showBackup: showBackup),
        ),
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
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LockedNotesPage(
            notes: vm.notes.where((note) => note.isLocked).toList(),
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
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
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

    ref.listen(homeVmProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading notes: ${next.error}'),
            backgroundColor: colors.error,
            behavior: SnackBarBehavior.floating,
            margin: AppShellInsets.floatingActionSnackBarMargin(context),
          ),
          snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
        );
      }
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18.5;
        final availableContentWidth = width;
        final constrainedContentWidth =
            availableContentWidth > ShellBreakpoints.contentMaxWidth
            ? ShellBreakpoints.contentMaxWidth
            : availableContentWidth;
        final fabTrailingInset =
            ((availableContentWidth - constrainedContentWidth) / 2) +
            AppSpacing.lg;

        final content = _constrainContent(_buildTabContent(vm));
        final mainBody = SafeArea(top: false, bottom: false, child: content);

        return PopScope(
          canPop:
              _selectedIndex == AppTab.home.index &&
              !_quickCreateOpen &&
              !_drawerOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            final scaffold = _scaffoldKey.currentState;
            if (_drawerOpen || (scaffold?.isDrawerOpen ?? false)) {
              scaffold?.closeDrawer();
              return;
            }
            if (_quickCreateOpen) {
              _setQuickCreateOpen(false);
              return;
            }
            if (_selectedIndex != AppTab.home.index) {
              _selectTab(AppTab.home.index);
            }
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
              const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                  _openSearch,
              const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                  _openSearch,
            },
            child: Focus(
              autofocus: true,
              child: Scaffold(
                key: _scaffoldKey,
                onDrawerChanged: (open) {
                  if (_drawerOpen != open) {
                    setState(() => _drawerOpen = open);
                    if (!open) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted &&
                            (ModalRoute.of(context)?.isCurrent ?? false)) {
                          _menuFocus.requestFocus();
                        }
                      });
                    }
                  }
                },
                backgroundColor: colors.surface,
                drawer: _AppDrawer(
                  selectedTab: AppTab.values[_selectedIndex],
                  onSelect: _handleNav,
                ),
                appBar: _buildFloatingSearchPillBar(
                  context,
                  vm,
                  width,
                  largeText,
                ),
                bottomNavigationBar: NoteHavenBottomNavigation(
                  selectedTab: AppTab.values[_selectedIndex],
                  onSelected: (tab) => _selectTab(tab.index),
                ),
                body: Stack(
                  children: [
                    Positioned.fill(
                      key: const ValueKey('shell-content'),
                      child: mainBody,
                    ),
                    if (_quickCreateOpen)
                      Positioned.fill(
                        key: const ValueKey('quick-create-scrim'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _setQuickCreateOpen(false),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    Positioned(
                      key: const ValueKey('quick-create-anchor'),
                      right: fabTrailingInset,
                      bottom: AppSpacing.lg,
                      child: RadialQuickCreate(
                        expanded: _quickCreateOpen,
                        onExpandedChanged: _setQuickCreateOpen,
                        primaryLabel: _primaryCreateLabel,
                        primaryIcon: _primaryCreateIcon,
                        onPrimary: _primaryCreateAction,
                        onCreateNote: () => _openEditor(),
                        onCreateTask: () => _openTaskEditor(),
                        onCreateEvent: _createSchedule,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabContent(HomeViewModel vm) {
    final pages = <Widget>[
      _AllPane(
        onOpenNote: _openNotePreview,
        onOpenTaskEditor: _openTaskEditor,
        onShowTasks: () => _selectTab(AppTab.tasks.index),
        onShowNotes: () => _selectTab(AppTab.notes.index),
        onShowSchedule: () => _selectTab(AppTab.schedule.index),
        onCreateNote: _openEditor,
        onCreateTask: _openTaskEditor,
        onCreateEvent: _createSchedule,
        vaultSession: _vaultSession,
      ),
      _NotesPane(
        vm: vm,
        viewMode: vm.viewMode,
        onRefresh: () => ref.read(homeVmProvider).loadNotes(),
        onOpenEditor: _openEditor,
        onScrollDirectionChanged: (_) {},
      ),
      _TasksPane(
        onOpenTaskEditor: _openTaskEditor,
        onOpenNote: _openEditor,
        onSearch: _openSearch,
      ),
      ScheduleTab(
        key: ValueKey('shell-schedule-$_scheduleRevision'),
        initialDay: _scheduleInitialDay,
        showLocalCreationActions: false,
        bottomContentInset: AppShellInsets.floatingActionContentClearance(
          context,
        ),
      ),
    ];

    return IndexedStack(
      index: _selectedIndex,
      children: [
        for (var i = 0; i < pages.length; i++)
          _visitedTabs.contains(i)
              ? KeyedSubtree(key: ValueKey('shell-page-$i'), child: pages[i])
              : const SizedBox.shrink(),
      ],
    );
  }

  Widget _constrainContent(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > ShellBreakpoints.contentMaxWidth
            ? ShellBreakpoints.contentMaxWidth
            : constraints.maxWidth;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: child,
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildFloatingSearchPillBar(
    BuildContext context,
    HomeViewModel vm,
    double width,
    bool largeText,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final horizontalPadding = width >= 720 ? 24.0 : 12.0;
    final isCompactWidth = width < 360;
    final showSearchIcon = width >= 340;
    final showViewToggle = _selectedIndex == AppTab.notes.index;
    const pillHeight = 52.0;
    const barHeight = pillHeight + 16.0;

    return PreferredSize(
      preferredSize: const Size.fromHeight(barHeight),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _quickCreateOpen
            ? (_) => _setQuickCreateOpen(false)
            : null,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              8,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ShellBreakpoints.searchMaxWidth,
                ),
                child: Material(
                  key: const ValueKey('floating-search-pill'),
                  color: colors.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                  elevation: 1,
                  shadowColor: colors.shadow.withValues(alpha: 0.14),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    height: pillHeight,
                    child: Row(
                      children: [
                        IconButton(
                          focusNode: _menuFocus,
                          icon: const Icon(Icons.menu),
                          tooltip: 'Open navigation menu',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            _setQuickCreateOpen(false);
                            _scaffoldKey.currentState?.openDrawer();
                          },
                        ),
                        Expanded(
                          child: Semantics(
                            button: true,
                            label: 'Search notes, tasks and schedule',
                            onTap: _openSearch,
                            excludeSemantics: true,
                            child: Tooltip(
                              message: 'Search notes, tasks and schedule',
                              child: InkWell(
                                key: const ValueKey('search-pill-trigger'),
                                onTap: _openSearch,
                                borderRadius: AppRadii.fullRadius,
                                child: SizedBox(
                                  height: 48,
                                  child: Row(
                                    children: [
                                      if (showSearchIcon) ...[
                                        Icon(
                                          Icons.search_rounded,
                                          size: 20,
                                          color: colors.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Expanded(
                                        child: Text(
                                          isCompactWidth || largeText
                                              ? 'Search'
                                              : 'Search NoteHaven',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyLarge?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (showViewToggle)
                          IconButton(
                            key: const ValueKey('search-pill-view-toggle'),
                            icon: Icon(
                              vm.viewMode == ViewMode.grid
                                  ? Icons.view_agenda_outlined
                                  : Icons.grid_view_rounded,
                            ),
                            tooltip: vm.viewMode == ViewMode.grid
                                ? 'Switch to list view'
                                : 'Switch to grid view',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              _setQuickCreateOpen(false);
                              vm.setViewMode(
                                vm.viewMode == ViewMode.grid
                                    ? ViewMode.list
                                    : ViewMode.grid,
                              );
                            },
                          ),
                        ListenableBuilder(
                          listenable: _vaultSession,
                          builder: (context, _) {
                            final unlocked = _vaultSession.unlocked;
                            return IconButton(
                              key: const ValueKey('search-pill-vault-status'),
                              icon: Icon(
                                unlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.lock_outline_rounded,
                                color: unlocked
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                              tooltip: unlocked
                                  ? 'Vault unlocked'
                                  : 'Private vault',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _setQuickCreateOpen(false);
                                _openPrivateNotes();
                              },
                            );
                          },
                        ),
                        PopupMenuButton<_MoreAction>(
                          key: const ValueKey('search-pill-more'),
                          icon: const Icon(Icons.more_vert),
                          tooltip: 'More options',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onOpened: () => _setQuickCreateOpen(false),
                          onSelected: _handleMoreAction,
                          itemBuilder: (context) => _moreMenuItems(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<PopupMenuEntry<_MoreAction>> _moreMenuItems(BuildContext context) {
    final items = <PopupMenuEntry<_MoreAction>>[];

    if (_selectedIndex == AppTab.notes.index) {
      items.add(
        PopupMenuItem(
          value: _MoreAction.sortNotes,
          child: _menuRow(Icons.sort, 'Sort notes'),
        ),
      );
      items.add(const PopupMenuDivider());
    }

    if (_selectedIndex == AppTab.schedule.index) {
      items.add(
        PopupMenuItem(
          value: _MoreAction.goToToday,
          child: _menuRow(Icons.today_outlined, 'Go to today'),
        ),
      );
      items.add(const PopupMenuDivider());
    }

    for (final destination in kAppUtilityDestinations) {
      items.add(
        PopupMenuItem(
          value: _moreActionForRoute(destination.route),
          child: _menuRow(destination.icon, destination.label),
        ),
      );
    }
    return items;
  }

  Widget _menuRow(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  _MoreAction _moreActionForRoute(String route) {
    return switch (route) {
      '/private' => _MoreAction.privateNotes,
      '/attachments' => _MoreAction.fileManager,
      '/reminders' => _MoreAction.reminders,
      '/settings' => _MoreAction.settings,
      '/about' => _MoreAction.about,
      _ => _MoreAction.about,
    };
  }

  Future<void> _createSchedule() async {
    if (_openingSchedule) return;
    _openingSchedule = true;
    try {
      final now = DateTime.now();
      final result = await showModalBottomSheet<QuickAddResult>(
        context: context,
        sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => QuickAddScheduleSheet(
          initialStart: DateTime(now.year, now.month, now.day, now.hour),
        ),
      );
      if (result == null || !mounted) return;
      final start = result.isAllDay
          ? DateTime.utc(
              result.start.year,
              result.start.month,
              result.start.day,
            )
          : result.start.toUtc();
      await ref
          .read(scheduleRepoProvider)
          .upsertSchedule(
            title: result.title.trim().isEmpty
                ? 'Schedule'
                : result.title.trim(),
            description: result.description,
            location: result.location,
            startAtUtc: start,
            endAtUtc: result.endUtcFor(null),
            isAllDay: result.isAllDay,
            reminderAtUtc: result.reminderOffset != null
                ? start.subtract(result.reminderOffset!)
                : null,
            noteId: result.noteId,
          );
      ref.invalidate(homeTodaySchedulesProvider);
      if (mounted) setState(() => _scheduleRevision++);
    } finally {
      _openingSchedule = false;
    }
  }

  String get _primaryCreateLabel => switch (AppTab.values[_selectedIndex]) {
    AppTab.home || AppTab.notes => 'New note',
    AppTab.tasks => 'New task',
    AppTab.schedule => 'New event',
  };

  IconData get _primaryCreateIcon => switch (AppTab.values[_selectedIndex]) {
    AppTab.home || AppTab.notes => Icons.edit_outlined,
    AppTab.tasks => Icons.add_task,
    AppTab.schedule => Icons.event_outlined,
  };

  Future<void> Function() get _primaryCreateAction =>
      switch (AppTab.values[_selectedIndex]) {
        AppTab.home || AppTab.notes => () => _openEditor(),
        AppTab.tasks => () => _openTaskEditor(),
        AppTab.schedule => _createSchedule,
      };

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
}

class _NotesPane extends ConsumerWidget {
  const _NotesPane({
    required this.vm,
    required this.viewMode,
    required this.onRefresh,
    required this.onOpenEditor,
    required this.onScrollDirectionChanged,
  });

  final HomeViewModel vm;
  final ViewMode viewMode;
  final Future<void> Function() onRefresh;
  final void Function({int? id, String? heroTag}) onOpenEditor;
  final void Function(bool isScrollingUp) onScrollDirectionChanged;

  int _gridColumns(BuildContext context, double width) {
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      2.0,
    );
    final columns = ((width / textScale) / 330).round();
    return columns.clamp(1, 6);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    double? lastOffset;
    final actionContext = context;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = constraints.maxWidth >= 600 ? 24.0 : 16.0;
        final listGutter = constraints.maxWidth > 820
            ? (constraints.maxWidth - 820) / 2
            : gutter;
        final contentGutter = viewMode == ViewMode.list ? listGutter : gutter;
        final columns = viewMode == ViewMode.grid
            ? _gridColumns(context, constraints.maxWidth)
            : 1;
        final sections = [
          (
            title: 'Pinned',
            kind: NotesSectionKind.pinned,
            notes: vm.notes.where((note) => note.isPinned).toList(),
          ),
          (
            title: 'Recent',
            kind: NotesSectionKind.recent,
            notes: vm.notes.where((note) => !note.isPinned).toList(),
          ),
        ];

        final header = NotesLibraryHeader(
          viewMode: viewMode,
          onViewModeChanged: (mode) =>
              ref.read(homeVmProvider).setViewMode(mode),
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
                    padding: EdgeInsets.fromLTRB(
                      contentGutter,
                      10,
                      contentGutter,
                      12,
                    ),
                    child: header,
                  ),
                ),
                if (vm.isLoading)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      contentGutter,
                      4,
                      contentGutter,
                      24,
                    ),
                    sliver: SliverMasonryGrid.count(
                      crossAxisCount: columns,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      itemBuilder: (_, __) =>
                          MediaQuery.disableAnimationsOf(context)
                          ? const _NoteSkeleton()
                          : const _NoteSkeleton()
                                .animate(onPlay: (c) => c.repeat())
                                .shimmer(duration: 1200.ms),
                      childCount: columns < 2 ? 4 : columns * 2,
                    ),
                  )
                else if (vm.error != null && vm.notes.isEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      contentGutter,
                      4,
                      contentGutter,
                      24,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: NotesLoadError(
                        message: 'Your notes are still on this device.',
                        onRetry: onRefresh,
                      ),
                    ),
                  )
                else if (vm.notes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: const _EmptyState(),
                  )
                else ...[
                  for (final section in sections)
                    if (section.notes.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            contentGutter,
                            10,
                            contentGutter,
                            10,
                          ),
                          child: NotesSectionHeader(
                            title: section.title,
                            kind: section.kind,
                            count: section.notes.length,
                          ),
                        ),
                      ),
                      (viewMode == ViewMode.grid
                          ? _ContentListBuilder.masonry(
                              padding: EdgeInsets.fromLTRB(
                                contentGutter,
                                0,
                                contentGutter,
                                16,
                              ),
                              crossAxisCount: columns,
                              mainAxisSpacing: 16,
                              crossAxisSpacing: 16,
                              itemCount: section.notes.length,
                              itemBuilder: (context, i) => _buildNoteItem(
                                actionContext,
                                section.notes[i],
                                ref,
                                isGrid: true,
                              ),
                            )
                          : _ContentListBuilder.list(
                              padding: EdgeInsets.fromLTRB(
                                contentGutter,
                                0,
                                contentGutter,
                                16,
                              ),
                              itemCount: section.notes.length,
                              itemBuilder: (context, i) => _buildNoteItem(
                                actionContext,
                                section.notes[i],
                                ref,
                                isGrid: false,
                              ),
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

        return scrollable;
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
            transitionDuration: AppMotion.effective(context, AppMotion.medium),
            closedElevation: 0,
            openElevation: 0,
            closedColor: Colors.transparent,
            openColor: Theme.of(context).canvasColor,
            closedShape: RoundedRectangleBorder(
              borderRadius: AppRadii.xlRadius,
            ),
            openBuilder: (_, __) =>
                NotePreviewScreen(noteId: note.id!, heroTag: heroTag),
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
                      .authorizeNote(context: context, noteId: note.id!);
                  if (!ok) return;
                }
                open();
              },
              onLongPress: () => _showNoteMenu(context, note, heroTag, ref),
              onMore: () => _showNoteMenu(context, note, heroTag, ref),
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OpenContainer(
              transitionType: ContainerTransitionType.fadeThrough,
              transitionDuration: AppMotion.effective(
                context,
                AppMotion.medium,
              ),
              closedElevation: 0,
              openElevation: 0,
              closedColor: Colors.transparent,
              openColor: Theme.of(context).canvasColor,
              closedShape: RoundedRectangleBorder(
                borderRadius: AppRadii.lgRadius,
              ),
              openBuilder: (_, __) =>
                  NotePreviewScreen(noteId: note.id!, heroTag: heroTag),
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
                        .authorizeNote(context: context, noteId: note.id!);
                    if (!ok) return;
                  }
                  open();
                },
                onLongPress: () => _showNoteMenu(context, note, heroTag, ref),
                onMore: () => _showNoteMenu(context, note, heroTag, ref),
              ),
            ),
          );

    if (note.id != null) {
      card = Dismissible(
        key: ValueKey('note-${note.id}'),
        direction: DismissDirection.endToStart,
        background: _dismissBackground(context),
        confirmDismiss: (_) async {
          if (!await ref
                  .read(lockServiceProvider)
                  .authorizeNote(
                    context: context,
                    noteId: note.id!,
                    operation: NoteOperation.delete,
                  ) ||
              !context.mounted) {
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
        borderRadius: AppRadii.lgRadius,
      ),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Icon(Icons.delete_forever, color: colors.onErrorContainer),
    );
  }

  Future<void> _togglePin(
    BuildContext context,
    NoteEntity note,
    WidgetRef ref,
  ) async {
    final repo = ref.read(noteRepoProvider);
    if (!await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: note.id!,
          operation: NoteOperation.edit,
        )) {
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
          noteId: note.id!,
          operation: NoteOperation.changeLock,
        );
    if (!ok) return;
    final repo = ref.read(noteRepoProvider);
    final current = await repo.getNote(
      note.id!,
      operation: NoteOperation.changeLock,
    );
    if (current == null) return;
    await repo.upsert(current.copyWith(isLocked: !current.isLocked));
    await ref.read(homeVmProvider).loadNotes();
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          animationStyle: AppMotion.reducedMotionOverride(context),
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
    final messenger = ScaffoldMessenger.of(context);
    final snackBarAnimationStyle = AppMotion.reducedMotionOverride(context);
    if (!await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: note.id!,
          operation: NoteOperation.delete,
        )) {
      return;
    }
    await repo.deleteNote(note.id!);
    await ref.read(homeVmProvider).loadNotes();
    if (!messenger.mounted) return;

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Note hidden; retained for recovery'),
        behavior: SnackBarBehavior.floating,
        margin: AppShellInsets.floatingActionSnackBarMargin(messenger.context),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            if (!messenger.mounted) return;
            if (!await ref
                .read(lockServiceProvider)
                .authorizeNote(
                  context: messenger.context,
                  noteId: note.id!,
                  operation: NoteOperation.delete,
                )) {
              return;
            }
            try {
              await repo.restoreDeletedNote(note.id!);
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Unable to restore note. It remains retained.',
                    ),
                    behavior: SnackBarBehavior.floating,
                    margin: AppShellInsets.floatingActionSnackBarMargin(
                      messenger.context,
                    ),
                  ),
                  snackBarAnimationStyle: AppMotion.reducedMotionOverride(
                    messenger.context,
                  ),
                );
              }
              return;
            }
            if (messenger.mounted) {
              await ref.read(homeVmProvider).loadNotes();
            }
          },
        ),
      ),
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }

  Future<void> _shareNoteOptions(
    BuildContext context,
    NoteEntity note,
    WidgetRef ref,
  ) async {
    final repo = ref.read(noteRepoProvider);
    if (!await ref
        .read(lockServiceProvider)
        .authorizeNote(
          context: context,
          noteId: note.id!,
          operation: NoteOperation.share,
        )) {
      return;
    }
    note = (await repo.getNote(note.id!, operation: NoteOperation.share))!;
    final attachments = note.id != null
        ? await repo.listAttachments(note.id!)
        : <AttachmentEntity>[];
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Sharing failed. Check that all attachments are available.',
                          ),
                          behavior: SnackBarBehavior.floating,
                          margin: AppShellInsets.floatingActionSnackBarMargin(
                            context,
                          ),
                        ),
                        snackBarAnimationStyle: AppMotion.reducedMotionOverride(
                          context,
                        ),
                      );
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
    note = (await ref
        .read(noteRepoProvider)
        .getNote(note.id!, operation: NoteOperation.share))!;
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
    if (!ref.context.mounted ||
        !await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: ref.context,
              noteId: note.id!,
              operation: NoteOperation.share,
            )) {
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
    final zipFile = await NoteShareArchive.create(
      pdf: pdfFile,
      attachments: [
        for (final a in attachments) (path: a.localPath, name: a.name),
      ],
      destination: File(zipPath),
    );

    if (!ref.context.mounted ||
        !await ref
            .read(lockServiceProvider)
            .authorizeNote(
              context: ref.context,
              noteId: note.id!,
              operation: NoteOperation.share,
            )) {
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
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit note'),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (note.isLocked) {
                    final ok = await ref
                        .read(lockServiceProvider)
                        .authorizeNote(
                          context: context,
                          noteId: note.id!,
                          operation: NoteOperation.edit,
                        );
                    if (!ok || !context.mounted) return;
                  }
                  onOpenEditor(id: note.id, heroTag: heroTag);
                },
              ),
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
                  if (!await ref
                      .read(lockServiceProvider)
                      .authorizeNote(
                        context: context,
                        noteId: note.id!,
                        operation: NoteOperation.delete,
                      )) {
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
    required this.onOpenNote,
    required this.onOpenTaskEditor,
    required this.onShowTasks,
    required this.onShowNotes,
    required this.onShowSchedule,
    required this.onCreateNote,
    required this.onCreateTask,
    required this.onCreateEvent,
    required this.vaultSession,
  });

  final ValueChanged<NoteEntity> onOpenNote;
  final Future<void> Function({Task? task}) onOpenTaskEditor;
  final VoidCallback onShowTasks;
  final VoidCallback onShowNotes;
  final VoidCallback onShowSchedule;
  final VoidCallback onCreateNote;
  final Future<void> Function({Task? task}) onCreateTask;
  final VoidCallback onCreateEvent;
  final VaultSession vaultSession;

  @override
  ConsumerState<_AllPane> createState() => _AllPaneState();
}

class _AllPaneState extends ConsumerState<_AllPane> {
  Future<void> _openVault() async {
    final ok = await widget.vaultSession.ensureUnlocked(
      context,
      ref.read(lockServiceProvider),
      reason: 'Authenticate to view private notes',
    );
    if (!ok || !mounted) return;
    final notesVm = ref.read(homeVmProvider);
    await notesVm.loadNotes();
    if (!mounted) return;
    final lockedNotes = notesVm.notes.where((note) => note.isLocked).toList();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LockedNotesPage(
          notes: lockedNotes,
          attachmentsFor: notesVm.attachmentsFor,
          vaultSession: widget.vaultSession,
        ),
      ),
    );
  }

  void _openAttachments() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AttachmentsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return HomeDashboard(
      onOpenNote: widget.onOpenNote,
      onOpenTaskEditor: widget.onOpenTaskEditor,
      onShowNotes: widget.onShowNotes,
      onShowTasks: widget.onShowTasks,
      onShowSchedule: widget.onShowSchedule,
      onCreateNote: widget.onCreateNote,
      onCreateTask: () => widget.onCreateTask(),
      onCreateEvent: widget.onCreateEvent,
      onOpenAttachments: _openAttachments,
      onOpenVault: _openVault,
      onRefresh: () async {
        ref.invalidate(homeTodaySchedulesProvider);
        await Future.wait([
          ref.read(homeVmProvider).loadNotes(),
          ref.read(tasksVmProvider).load(),
        ]);
      },
    );
  }
}

class _TasksPane extends ConsumerStatefulWidget {
  const _TasksPane({
    required this.onOpenTaskEditor,
    required this.onOpenNote,
    required this.onSearch,
  });

  final Future<void> Function({Task? task}) onOpenTaskEditor;
  final void Function({int? id, String? heroTag}) onOpenNote;
  final VoidCallback onSearch;

  @override
  ConsumerState<_TasksPane> createState() => _TasksPaneState();
}

class _TasksPaneState extends ConsumerState<_TasksPane> {
  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(tasksVmProvider);
    final allTasks = vm.allTasks;
    final visibleTasks = vm.tasks;
    final pendingTasks = visibleTasks.where((t) => !t.isCompleted).toList();
    final completedTasks = visibleTasks.where((t) => t.isCompleted).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = constraints.maxWidth > 820
            ? (constraints.maxWidth - 820) / 2
            : 16.0;

        return SmoothRefreshIndicator(
          onRefresh: () => ref.read(tasksVmProvider).load(),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 8),
                sliver: SliverToBoxAdapter(
                  child: TasksWorkspaceHeader(totalCount: allTasks.length),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 12),
                sliver: SliverToBoxAdapter(
                  child: TaskFilterBar(
                    activeFilter: vm.filter,
                    onFilterSelected: (filter) =>
                        ref.read(tasksVmProvider).setFilter(filter),
                  ),
                ),
              ),
              if (vm.isLoading)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 16),
                  sliver: SliverList.builder(
                    itemCount: 6,
                    itemBuilder: (_, __) => const _TaskSkeleton(),
                  ),
                )
              else if (visibleTasks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: allTasks.isEmpty
                      ? TasksEmptyState(
                          onAddTask: () => widget.onOpenTaskEditor(),
                        )
                      : TasksFilteredEmptyState(
                          filter: vm.filter,
                          onClearFilter: () => ref
                              .read(tasksVmProvider)
                              .setFilter(TaskFilter.all),
                        ),
                )
              else ...[
                if (pendingTasks.isNotEmpty) ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 4),
                    sliver: SliverToBoxAdapter(
                      child: TaskSectionHeader(
                        title: 'Pending',
                        count: pendingTasks.length,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final task = pendingTasks[index];
                        return TaskCardItem(
                          key: ValueKey('task-${task.id}'),
                          task: task,
                          subtasks: vm.subtasksFor(task.id),
                          onToggle: () => _handleToggle(task),
                          onTap: () => widget.onOpenTaskEditor(task: task),
                          onEdit: () => widget.onOpenTaskEditor(task: task),
                          onDelete: () => _handleDelete(task),
                          onOpenLinkedNote: task.noteId == null
                              ? null
                              : () => widget.onOpenNote(id: task.noteId),
                        );
                      }, childCount: pendingTasks.length),
                    ),
                  ),
                ],
                if (completedTasks.isNotEmpty) ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 4),
                    sliver: SliverToBoxAdapter(
                      child: TaskSectionHeader(
                        title: 'Completed',
                        count: completedTasks.length,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final task = completedTasks[index];
                        return TaskCardItem(
                          key: ValueKey('task-${task.id}'),
                          task: task,
                          subtasks: vm.subtasksFor(task.id),
                          onToggle: () => _handleToggle(task),
                          onTap: () => widget.onOpenTaskEditor(task: task),
                          onEdit: () => widget.onOpenTaskEditor(task: task),
                          onDelete: () => _handleDelete(task),
                          onOpenLinkedNote: task.noteId == null
                              ? null
                              : () => widget.onOpenNote(id: task.noteId),
                        );
                      }, childCount: completedTasks.length),
                    ),
                  ),
                ],
              ],
              SliverToBoxAdapter(
                child: SizedBox(height: _fabClearance(context)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleToggle(Task task) async {
    HapticFeedback.lightImpact();
    final wasCompleted = task.isCompleted;
    await ref.read(tasksVmProvider).toggleComplete(task);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(wasCompleted ? 'Task marked pending' : 'Task completed'),
        behavior: SnackBarBehavior.floating,
        margin: AppShellInsets.floatingActionSnackBarMargin(context),
        duration: const Duration(seconds: 3),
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

  Future<void> _handleDelete(Task task) async {
    final confirmed = await _confirmDelete(context);
    if (!confirmed) return;
    HapticFeedback.heavyImpact();
    await ref.read(tasksVmProvider).delete(task);
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          animationStyle: AppMotion.reducedMotionOverride(context),
          builder: (ctx) => AlertDialog(
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.dialogRadius,
            ),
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
}

class _TaskSkeleton extends StatelessWidget {
  const _TaskSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final skeleton = Container(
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
    );
    if (MediaQuery.disableAnimationsOf(context)) return skeleton;
    return skeleton
        .animate(onPlay: (controller) => controller.repeat())
        .shimmer(duration: 1200.ms);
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
       crossAxisSpacing = 0;

  const _ContentListBuilder.masonry({
    required this.itemCount,
    required this.itemBuilder,
    required this.crossAxisCount,
    this.padding = EdgeInsets.zero,
    this.mainAxisSpacing = 12,
    this.crossAxisSpacing = 12,
  }) : type = _ContentListType.masonry;

  final _ContentListType type;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final int? crossAxisCount;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  @override
  Widget build(BuildContext context) {
    Widget wrap(int index) => itemBuilder(context, index);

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
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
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
            ],
          ),
        ),
      ),
    );

    return content;
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({required this.selectedTab, required this.onSelect});

  final AppTab selectedTab;
  final void Function(String route) onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );

    return Drawer(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            const _DrawerBranding(),
            heading('WORKSPACE'),
            for (final tab in AppTab.values)
              _buildDrawerTile(
                context,
                icon: tab.icon,
                selectedIcon: tab.icon,
                label: tab.label,
                route: tab.route,
                isSelected: tab == selectedTab,
              ),
            heading('LIBRARY & PRIVACY'),
            _buildDrawerTile(
              context,
              icon: Icons.lock_outline,
              selectedIcon: Icons.lock_outline,
              label: 'Private Notes',
              route: '/private',
              isSelected: false,
            ),
            _buildDrawerTile(
              context,
              icon: Icons.folder_outlined,
              selectedIcon: Icons.folder_outlined,
              label: 'File Manager',
              route: '/attachments',
              isSelected: false,
            ),
            _buildDrawerTile(
              context,
              icon: Icons.backup_outlined,
              selectedIcon: Icons.backup_outlined,
              label: 'Backup & Recovery',
              route: '/backup',
              isSelected: false,
            ),
            heading('PREFERENCES'),
            _buildDrawerTile(
              context,
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings_outlined,
              label: 'Settings',
              route: '/settings',
              isSelected: false,
            ),
            _buildDrawerTile(
              context,
              icon: Icons.info_outline,
              selectedIcon: Icons.info_outline,
              label: 'About NoteHaven',
              route: '/about',
              isSelected: false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerTile(
    BuildContext context, {
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    required String route,
    required bool isSelected,
  }) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final iconData = isSelected ? selectedIcon : icon;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          Tooltip(
            message: label,
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.fullRadius,
                ),
                selected: isSelected,
                selectedTileColor: colors.primaryContainer.withValues(
                  alpha: 0.35,
                ),
                selectedColor: colors.primary,
                textColor: colors.onSurfaceVariant,
                iconColor: colors.onSurfaceVariant,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 0,
                ),
                minVerticalPadding: 12,
                leading: Icon(
                  iconData,
                  color: isSelected ? colors.primary : colors.onSurfaceVariant,
                  size: 24,
                ),
                title: Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onSelect(route);
                },
              ),
            ),
          ),
          if (isSelected)
            PositionedDirectional(
              start: 0,
              child: IgnorePointer(
                child: Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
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
                  'A quiet place for your thoughts.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    letterSpacing: 0.4,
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
