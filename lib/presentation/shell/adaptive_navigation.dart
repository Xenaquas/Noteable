import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import 'app_destinations.dart';

/// Full-width bottom navigation across all supported window widths.
///
/// All four destinations share the usable width equally. There is deliberately
/// no reserved trailing slot for a FAB; the quick-create control floats above
/// the bar inside the content area instead.
class NoteHavenBottomNavigation extends StatelessWidget {
  const NoteHavenBottomNavigation({
    super.key,
    required this.selectedTab,
    required this.onSelected,
  });

  final AppTab selectedTab;
  final ValueChanged<AppTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Material(
      key: const ValueKey('shell-bottom-navigation'),
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.55),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.wideContentMaxWidth,
                minHeight: 72,
              ),
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Primary navigation',
                child: Row(
                  children: [
                    for (final tab in AppTab.values)
                      Expanded(
                        child: _BottomDestination(
                          tab: tab,
                          selected: tab == selectedTab,
                          reducedMotion: reducedMotion,
                          onTap: () => onSelected(tab),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomDestination extends StatelessWidget {
  const _BottomDestination({
    required this.tab,
    required this.selected,
    required this.reducedMotion,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final bool reducedMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final duration = reducedMotion ? Duration.zero : AppMotion.fast;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      color: selected ? colors.onSurface : colors.onSurfaceVariant,
      letterSpacing: 0.1,
    );

    return Semantics(
      key: ValueKey('shell-nav-${tab.index}'),
      button: true,
      selected: selected,
      label: '${tab.label} tab',
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: tab.tooltip,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          radius: 44,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.curveDefault,
                    width: 56,
                    height: 30,
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.primaryContainer
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      selected ? tab.selectedIcon : tab.icon,
                      size: 22,
                      color: selected
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tab.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: labelStyle,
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
