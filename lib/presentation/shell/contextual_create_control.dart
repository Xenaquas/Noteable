import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One shared creation control: the labeled primary action runs directly and
/// the adjacent menu segment reveals the other supported creation workflows.
///
/// The expanded menu is positioned above the control. Its rows have visible
/// labels, touch targets, tooltips and explicit semantics actions.
class ContextualCreateControl extends StatefulWidget {
  const ContextualCreateControl({
    super.key,
    required this.expanded,
    required this.onExpandedChanged,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.onCreateNote,
    required this.onCreateTask,
    required this.onCreateEvent,
  });

  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final String primaryLabel;
  final IconData primaryIcon;
  final Future<void> Function() onPrimary;
  final Future<void> Function() onCreateNote;
  final Future<void> Function() onCreateTask;
  final Future<void> Function() onCreateEvent;

  @override
  State<ContextualCreateControl> createState() =>
      _ContextualCreateControlState();
}

class _ContextualCreateControlState extends State<ContextualCreateControl>
    with SingleTickerProviderStateMixin {
  static const _expandDuration = Duration(milliseconds: 180);
  static const _collapseDuration = Duration(milliseconds: 140);

  late final AnimationController _controller;
  bool _rendered = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _expandDuration,
      reverseDuration: _collapseDuration,
      value: widget.expanded ? 1 : 0,
    )..addStatusListener(_handleAnimationStatus);
    _rendered = widget.expanded;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..duration = Duration.zero
        ..reverseDuration = Duration.zero
        ..value = widget.expanded ? 1 : 0;
    } else {
      _controller
        ..duration = _expandDuration
        ..reverseDuration = _collapseDuration;
    }
  }

  @override
  void didUpdateWidget(ContextualCreateControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (widget.expanded) {
      _rendered = true;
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

  void _toggleMenu() {
    if (_busy) return;
    HapticFeedback.selectionClick();
    widget.onExpandedChanged(!widget.expanded);
  }

  Future<void> _activate(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    HapticFeedback.lightImpact();
    widget.onExpandedChanged(false);
    try {
      final pendingAction = action();
      // Existing editor/schedule handlers synchronously guard duplicate route
      // dispatch. Release this short tap guard once that handler has started so
      // returning from a route never leaves the shared control inert while a
      // repository refresh is still finishing.
      _busy = false;
      await pendingAction;
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    final maxWidth = (media.size.width - 32).clamp(160.0, 280.0);
    final labelPainter = TextPainter(
      text: TextSpan(text: widget.primaryLabel, style: textTheme.labelLarge),
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    final controlWidth = (labelPainter.width + 112).clamp(160.0, maxWidth);
    const menuHeight = 3 * 52.0 + 2;
    const expandedHeight = 56.0 + 8 + menuHeight;

    return SizedBox(
      key: const ValueKey('quick-create-control'),
      width: controlWidth,
      height: widget.expanded || _rendered ? expandedHeight : 56,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final progress = _controller.value;
          return Stack(
            alignment: Alignment.bottomRight,
            children: [
              if (_rendered)
                Positioned(
                  right: 0,
                  bottom: 64,
                  width: controlWidth,
                  child: IgnorePointer(
                    ignoring: !widget.expanded || _busy,
                    child: Opacity(
                      opacity: progress,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - progress)),
                        child: _buildMenu(context, colors, textTheme),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                width: controlWidth,
                height: 56,
                child: Material(
                  color: colors.primary,
                  elevation: 3,
                  shadowColor: colors.shadow.withValues(alpha: 0.2),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          container: true,
                          button: true,
                          label: widget.primaryLabel,
                          onTap: () => unawaited(_activate(widget.onPrimary)),
                          excludeSemantics: true,
                          child: Tooltip(
                            message: widget.primaryLabel,
                            child: InkWell(
                              key: const ValueKey('quick-create-fab'),
                              onTap: () {
                                unawaited(_activate(widget.onPrimary));
                              },
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 16,
                                  end: 10,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      widget.primaryIcon,
                                      size: 21,
                                      color: colors.onPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        widget.primaryLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelLarge?.copyWith(
                                          color: colors.onPrimary,
                                          fontWeight: FontWeight.w600,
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
                      Container(
                        width: 1,
                        height: 24,
                        color: colors.onPrimary.withValues(alpha: 0.32),
                      ),
                      Semantics(
                        container: true,
                        button: true,
                        expanded: widget.expanded,
                        label: widget.expanded
                            ? 'Close create menu'
                            : 'Quick create',
                        onTap: _toggleMenu,
                        excludeSemantics: true,
                        child: Tooltip(
                          message: widget.expanded
                              ? 'Close create menu'
                              : 'Quick create',
                          child: InkWell(
                            key: const ValueKey('quick-create-menu-toggle'),
                            onTap: _toggleMenu,
                            child: SizedBox(
                              width: 48,
                              height: 56,
                              child: Icon(
                                widget.expanded
                                    ? Icons.expand_more_rounded
                                    : Icons.expand_less_rounded,
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMenu(
    BuildContext context,
    ColorScheme colors,
    TextTheme textTheme,
  ) {
    final actions =
        <
          ({
            String id,
            String label,
            IconData icon,
            Future<void> Function() run,
          })
        >[
          (
            id: 'note',
            label: 'Create note',
            icon: Icons.edit_outlined,
            run: widget.onCreateNote,
          ),
          (
            id: 'task',
            label: 'Create task',
            icon: Icons.check_circle_outline,
            run: widget.onCreateTask,
          ),
          (
            id: 'schedule',
            label: 'Create event',
            icon: Icons.event_outlined,
            run: widget.onCreateEvent,
          ),
        ];

    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 5,
      shadowColor: colors.shadow.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: colors.outlineVariant),
            SizedBox(
              height: 52,
              child: Semantics(
                container: true,
                button: true,
                label: actions[i].label,
                onTap: () => unawaited(_activate(actions[i].run)),
                excludeSemantics: true,
                child: Tooltip(
                  message: actions[i].label,
                  child: InkWell(
                    key: ValueKey('quick-create-${actions[i].id}'),
                    onTap: () => unawaited(_activate(actions[i].run)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          Icon(
                            actions[i].icon,
                            color: colors.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              actions[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelLarge?.copyWith(
                                color: colors.onSurface,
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
          ],
        ],
      ),
    );
  }
}
