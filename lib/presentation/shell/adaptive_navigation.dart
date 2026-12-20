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
          child: SizedBox(
            height: 64,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'Primary navigation',
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
    final colors = Theme.of(context).colorScheme;
    final duration = reducedMotion ? Duration.zero : AppMotion.fast;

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
          radius: 40,
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.curveDefault,
                  width: 46,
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
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.curveDefault,
                  width: selected ? 6 : 0,
                  height: 3,
                  decoration: BoxDecoration(
                    color: selected ? colors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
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
