import 'package:flutter/material.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../view_models/home_vm.dart';

/// Notes Library header: calm title, one support line and an independent
/// list/grid control. There is deliberately no search field here; search is a
/// single shared app-bar destination.
class NotesLibraryHeader extends StatelessWidget {
  const NotesLibraryHeader({
    super.key,
    required this.viewMode,
    required this.onViewModeChanged,
  });

  final ViewMode viewMode;
  final ValueChanged<ViewMode> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18.5;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 360 || largeText;

        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Notes',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Your notes, captured and organized.',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        );

        final toggle = NotesViewModeToggle(
          viewMode: viewMode,
          onChanged: onViewModeChanged,
        );

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              titleBlock,
              const SizedBox(height: AppSpacing.md),
              toggle,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleBlock),
            const SizedBox(width: AppSpacing.md),
            toggle,
          ],
        );
      },
    );
  }
}

/// Two real, persisted layouts. The control is intentionally separate from
/// search and from the shared overflow menu.
class NotesViewModeToggle extends StatelessWidget {
  const NotesViewModeToggle({
    super.key,
    required this.viewMode,
    required this.onChanged,
  });

  final ViewMode viewMode;
  final ValueChanged<ViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: 'Notes layout',
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ModeButton(
              mode: ViewMode.grid,
              selected: viewMode == ViewMode.grid,
              icon: Icons.grid_view_rounded,
              label: 'Grid view',
              onTap: () => onChanged(ViewMode.grid),
            ),
            _ModeButton(
              mode: ViewMode.list,
              selected: viewMode == ViewMode.list,
              icon: Icons.view_agenda_outlined,
              label: 'List view',
              onTap: () => onChanged(ViewMode.list),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.mode,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final ViewMode mode;
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.fast;

    return Semantics(
      key: ValueKey('notes-view-${mode.name}-semantics'),
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            key: ValueKey('notes-view-${mode.name}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: duration,
              curve: AppMotion.curveDefault,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: selected ? colors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum NotesSectionKind { pinned, recent }

class NotesSectionHeader extends StatelessWidget {
  const NotesSectionHeader({
    super.key,
    required this.title,
    required this.kind,
    required this.count,
  });

  final String title;
  final NotesSectionKind kind;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isPinned = kind == NotesSectionKind.pinned;
    final color = isPinned ? colors.primary : colors.onSurfaceVariant;

    return Semantics(
      header: true,
      label: '$title, $count ${count == 1 ? 'note' : 'notes'}',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            isPinned ? Icons.push_pin_rounded : Icons.access_time_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 7),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: isPinned ? colors.primary : colors.onSurface,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class NotesLoadError extends StatelessWidget {
  const NotesLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: colors.error.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.error.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.error_outline, size: 20, color: colors.error),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Notes could not be loaded',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(minimumSize: const Size(48, 40)),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
