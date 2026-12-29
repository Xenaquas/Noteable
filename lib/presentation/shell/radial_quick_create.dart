import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_tokens.dart';

/// A single morphing Squircle Speed-Dial floating action button.
///
/// Follows NoteHaven's M3 Quiet Journal geometry:
/// - A 56dp squircle anchor (`borderRadius: 16`) at the bottom-trailing
///   content edge, floating above the full-width bottom navigation.
/// - '+' (`Icons.add_rounded`) smoothly morphs/rotates to '×'
///   (`Icons.close_rounded`) when expanded.
/// - Reveals three labeled vertical speed-dial actions:
///   New Note, New Task, New Schedule.
/// - Respects [MediaQuery.disableAnimationsOf] and guards rapid taps.
class RadialQuickCreate extends StatefulWidget {
  const RadialQuickCreate({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.onCreateNote,
    required this.onCreateTask,
    required this.onCreateEvent,
    this.primaryLabel = 'New note',
    this.primaryIcon = Icons.edit_outlined,
    this.onPrimary,
    this.directPrimaryOnTap = false,
  });

  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final Future<void> Function() onCreateNote;
  final Future<void> Function() onCreateTask;
  final Future<void> Function() onCreateEvent;
  final String primaryLabel;
  final IconData primaryIcon;
  final Future<void> Function()? onPrimary;

  /// When true, a single tap triggers [onPrimary] directly (used on Notes,
  /// Tasks, and Schedule), while long-press opens the 3-action menu.
  final bool directPrimaryOnTap;

  @override
  State<RadialQuickCreate> createState() => _RadialQuickCreateState();
}

class _RadialQuickCreateState extends State<RadialQuickCreate>
    with SingleTickerProviderStateMixin {
  static const _expandDuration = Duration(milliseconds: 200);
  static const _collapseDuration = Duration(milliseconds: 160);
  static final _squircleShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );

  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;
  late final Animation<double> _rotationAnimation;

  bool _rendered = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _expandDuration,
      reverseDuration: _collapseDuration,
      value: widget.expanded ? 1.0 : 0.0,
    )..addStatusListener(_handleAnimationStatus);

    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.curveDefault,
      reverseCurve: Curves.easeInCubic,
    );

    _rotationAnimation = Tween<double>(begin: 0.0, end: 0.25).animate(
      CurvedAnimation(
        parent: _controller,
        curve: AppMotion.curveDefault,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _rendered = widget.expanded;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..duration = Duration.zero
        ..reverseDuration = Duration.zero
        ..value = widget.expanded ? 1.0 : 0.0;
    } else {
      _controller
        ..duration = _expandDuration
        ..reverseDuration = _collapseDuration;
    }
  }

  @override
  void didUpdateWidget(RadialQuickCreate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (widget.expanded) {
      setState(() => _rendered = true);
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        mounted &&
        _rendered &&
        !widget.expanded) {
      setState(() => _rendered = false);
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_busy) return;
    HapticFeedback.selectionClick();
    widget.onExpandedChanged(!widget.expanded);
  }

  void _handlePrimaryTap() {
    if (_busy) return;
    if (widget.directPrimaryOnTap &&
        !widget.expanded &&
        widget.onPrimary != null) {
      unawaited(_activate(widget.onPrimary!));
      return;
    }
    _toggleMenu();
  }

  Future<void> _activate(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    HapticFeedback.lightImpact();
    widget.onExpandedChanged(false);
    try {
      final pendingAction = action();
      _busy = false;
      await pendingAction;
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final maxActionWidth = (media.size.width - 32).clamp(160.0, 260.0);

    // Three speed-dial items stacked vertically above the 56dp squircle FAB.
    const itemHeight = 48.0;
    const itemSpacing = 10.0;
    const stackBottomOffset = 56.0 + 12.0;
    const expandedHeight = stackBottomOffset + (itemHeight * 3) + (itemSpacing * 2);

    return SizedBox(
      key: const ValueKey('quick-create-control'),
      width: widget.expanded || _rendered ? maxActionWidth : 56.0,
      height: widget.expanded || _rendered ? expandedHeight : 56.0,
      child: AnimatedBuilder(
        animation: _expandAnimation,
        builder: (context, _) {
          final progress = _expandAnimation.value;

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomRight,
            children: [
              if (_rendered)
                Positioned(
                  right: 0,
                  bottom: stackBottomOffset,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxActionWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _buildSpeedDialItem(
                          context: context,
                          id: 'schedule',
                          label: 'New Schedule',
                          semanticsLabel: 'Create event',
                          tooltip: 'Create event',
                          icon: Icons.event_outlined,
                          progress: progress,
                          staggerIndex: 2,
                          onTap: () => unawaited(_activate(widget.onCreateEvent)),
                        ),
                        const SizedBox(height: itemSpacing),
                        _buildSpeedDialItem(
                          context: context,
                          id: 'task',
                          label: 'New Task',
                          semanticsLabel: 'Create task',
                          tooltip: 'Create task',
                          icon: Icons.check_box_outlined,
                          progress: progress,
                          staggerIndex: 1,
                          onTap: () => unawaited(_activate(widget.onCreateTask)),
                        ),
                        const SizedBox(height: itemSpacing),
                        _buildSpeedDialItem(
                          context: context,
                          id: 'note',
                          label: 'New Note',
                          semanticsLabel: 'Create note',
                          tooltip: 'Create note',
                          icon: Icons.edit_outlined,
                          progress: progress,
                          staggerIndex: 0,
                          onTap: () => unawaited(_activate(widget.onCreateNote)),
                        ),
                      ],
                    ),
                  ),
                ),

              // Primary 56dp squircle anchor button (radius 16)
              Positioned(
                right: 0,
                bottom: 0,
                width: 56,
                height: 56,
                child: Semantics(
                  container: true,
                  button: true,
                  expanded: widget.expanded,
                  label: widget.expanded
                      ? 'Close create menu'
                      : widget.primaryLabel,
                  onTap: _handlePrimaryTap,
                  onLongPress: _toggleMenu,
                  excludeSemantics: true,
                  child: Tooltip(
                    message: widget.expanded
                        ? 'Close create menu'
                        : widget.directPrimaryOnTap
                            ? widget.primaryLabel
                            : 'Quick create',
                    child: Material(
                      key: const ValueKey('quick-create-menu-toggle'),
                      color: colors.primary,
                      shape: _squircleShape,
                      elevation: 4,
                      shadowColor: colors.shadow.withValues(alpha: 0.28),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('quick-create-fab'),
                        onTap: _handlePrimaryTap,
                        onLongPress: _toggleMenu,
                        customBorder: _squircleShape,
                        child: Center(
                          child: RotationTransition(
                            turns: widget.directPrimaryOnTap && !widget.expanded
                                ? const AlwaysStoppedAnimation(0.0)
                                : _rotationAnimation,
                            child: AnimatedSwitcher(
                              duration: reducedMotion
                                  ? Duration.zero
                                  : AppMotion.fast,
                              child: Icon(
                                widget.expanded
                                    ? Icons.close_rounded
                                    : widget.directPrimaryOnTap
                                        ? widget.primaryIcon
                                        : Icons.add_rounded,
                                key: ValueKey(
                                  '${widget.expanded}-${widget.directPrimaryOnTap}-${widget.primaryIcon.codePoint}',
                                ),
                                size: 26,
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSpeedDialItem({
    required BuildContext context,
    required String id,
    required String label,
    required String semanticsLabel,
    required String tooltip,
    required IconData icon,
    required double progress,
    required int staggerIndex,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final start = staggerIndex * 0.12;
    final localProgress = ((progress - start) / (1.0 - start)).clamp(0.0, 1.0);
    final slideY = (1.0 - localProgress) * 12.0;

    return IgnorePointer(
      ignoring: !widget.expanded || _busy,
      child: Opacity(
        opacity: localProgress,
        child: Transform.translate(
          offset: Offset(0, slideY),
          child: Semantics(
            container: true,
            button: true,
            label: semanticsLabel,
            onTap: onTap,
            excludeSemantics: true,
            child: Tooltip(
              message: tooltip,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Material(
                      color: colors.surfaceContainerHigh,
                      elevation: 2,
                      shadowColor: colors.shadow.withValues(alpha: 0.14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: InkWell(
                        onTap: onTap,
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 40),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    key: ValueKey('quick-create-$id'),
                    color: colors.primaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 3,
                    shadowColor: colors.shadow.withValues(alpha: 0.18),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Icon(
                            icon,
                            color: colors.onPrimaryContainer,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
