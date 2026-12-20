import 'package:flutter/material.dart';

/// The four primary, tab-level destinations of NoteHaven.
///
/// The enum order is the canonical navigation order for every shell surface:
/// bottom navigation, drawer and tests.
enum AppTab { home, notes, tasks, schedule }

extension AppTabPresentation on AppTab {
  /// Short, user-facing label. "Home" is the approved name for the All
  /// dashboard; the legacy `/all` route is still accepted for compatibility.
  String get label => switch (this) {
    AppTab.home => 'Home',
    AppTab.notes => 'Notes',
    AppTab.tasks => 'Tasks',
    AppTab.schedule => 'Schedule',
  };

  /// Stable, platform-safe route fragment used by the shared shell.
  String get route => switch (this) {
    AppTab.home => '/home',
    AppTab.notes => '/notes',
    AppTab.tasks => '/tasks',
    AppTab.schedule => '/schedule',
  };

  IconData get icon => switch (this) {
    AppTab.home => Icons.home_outlined,
    AppTab.notes => Icons.note_alt_outlined,
    AppTab.tasks => Icons.check_circle_outline,
    AppTab.schedule => Icons.calendar_today_outlined,
  };

  IconData get selectedIcon => switch (this) {
    AppTab.home => Icons.home_rounded,
    AppTab.notes => Icons.note_alt,
    AppTab.tasks => Icons.task_alt,
    AppTab.schedule => Icons.calendar_month,
  };

  /// Descriptive tooltip for the icon-only bottom navigation affordance.
  String get tooltip => switch (this) {
    AppTab.home => 'Home dashboard',
    AppTab.notes => 'Notes library',
    AppTab.tasks => 'Tasks',
    AppTab.schedule => 'Schedule',
  };
}

/// Resolves any supported route string to its primary tab.
///
/// `/all` is kept as an alias so older links and drawer state stay valid.
AppTab? appTabForRoute(String route) {
  switch (route) {
    case '/home':
    case '/all':
      return AppTab.home;
    case '/notes':
      return AppTab.notes;
    case '/tasks':
      return AppTab.tasks;
    case '/schedule':
      return AppTab.schedule;
    default:
      return null;
  }
}

/// A single utility route exposed by the drawer and the contextual More menu.
@immutable
class AppUtilityDestination {
  const AppUtilityDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

/// Existing, verified NoteHaven capabilities. These are navigation
/// destinations, never placeholder menu items.
const List<AppUtilityDestination> kAppUtilityDestinations = [
  AppUtilityDestination(
    label: 'Private notes',
    icon: Icons.lock_outline,
    selectedIcon: Icons.lock,
    route: '/private',
  ),
  AppUtilityDestination(
    label: 'File Manager',
    icon: Icons.attach_file_outlined,
    selectedIcon: Icons.attach_file,
    route: '/attachments',
  ),
  AppUtilityDestination(
    label: 'Reminders',
    icon: Icons.notifications_outlined,
    selectedIcon: Icons.notifications,
    route: '/reminders',
  ),
  AppUtilityDestination(
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    route: '/settings',
  ),
  AppUtilityDestination(
    label: 'About',
    icon: Icons.info_outline,
    selectedIcon: Icons.info,
    route: '/about',
  ),
];

/// Layout constraints used by the shared shell.
///
/// These are width constraints, never hardware checks, so split-screen,
/// foldables, resized desktop windows and browsers all resolve correctly.
abstract final class ShellBreakpoints {
  /// Maximum reading canvas for dashboard/list surfaces on wide windows.
  static const double contentMaxWidth = 1120;

  /// Maximum width for the unified search surface.
  static const double searchMaxWidth = 840;
}
