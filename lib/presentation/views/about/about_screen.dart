import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/constants/app_tokens.dart';
import 'privacy_security_screen.dart';

/// About NoteHaven overview page presenting brand identity, dynamic package
/// version, verified information sections, and third-party licenses.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _versionString = 'Loading...';
  String? _rawVersion;
  String? _buildNumber;

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
  }

  Future<void> _loadAppInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _rawVersion = info.version;
          _buildNumber = info.buildNumber;
          _versionString = 'Version ${info.version} (Build ${info.buildNumber})';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _versionString = 'Version unavailable';
        });
      }
    }
  }

  void _showAboutAppSheet(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.info_outline_rounded,
                  color: colors.primary,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'About NoteHaven',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'The Quiet Journal',
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'NoteHaven is designed as an intentional, distraction-free space for your reflections, ideas, and day-to-day commitments.',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _buildFeatureBullet(
              context,
              icon: Icons.edit_note_rounded,
              title: 'Offline-First Notes',
              description:
                  'Rich Markdown editing, tags, and file attachments stored securely on your device with instant responsiveness.',
            ),
            const SizedBox(height: 12),
            _buildFeatureBullet(
              context,
              icon: Icons.check_circle_outline_rounded,
              title: 'Integrated Task Lists',
              description:
                  'Actionable checklists, priority levels, subtasks, and progress indicators that keep your focus clear.',
            ),
            const SizedBox(height: 12),
            _buildFeatureBullet(
              context,
              icon: Icons.calendar_today_rounded,
              title: 'Unified Schedule',
              description:
                  'Calendar timeline bringing notes, task due dates, and reminders into a calm, coherent view.',
            ),
            const SizedBox(height: 12),
            _buildFeatureBullet(
              context,
              icon: Icons.shield_outlined,
              title: 'Private & Focused',
              description:
                  'Protected Private Notes vault with biometric and PIN access gates, and zero external tracking.',
            ),
          ],
        ),
      ),
    );
  }

  void _showWhatsNewSheet(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: colors.primary,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                "What's New in NoteHaven",
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Release v1.0.0',
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildReleaseItem(
              context,
              tag: 'DESIGN',
              title: 'The Quiet Journal Rebrand',
              description:
                  'A refreshed, nature-inspired pine teal aesthetic, refined typography, and soothing responsive layouts across phone, tablet, and desktop.',
            ),
            const SizedBox(height: 12),
            _buildReleaseItem(
              context,
              tag: 'PRIVACY',
              title: 'Private Notes Vault',
              description:
                  'Dedicated protected notes space secured with PIN or biometric authentication and automatic screen-switcher privacy.',
            ),
            const SizedBox(height: 12),
            _buildReleaseItem(
              context,
              tag: 'SCHEDULE',
              title: 'Comprehensive Calendar Views',
              description:
                  'Today view, 7-day multi-day strip, month agenda, and chronological schedule list with reliable notification synchronization.',
            ),
            const SizedBox(height: 12),
            _buildReleaseItem(
              context,
              tag: 'STORAGE',
              title: 'Unified Attachments Manager',
              description:
                  'Centralized file browser with list/grid toggle, format filtering, file size breakdowns, and protected private attachment boundaries.',
            ),
            const SizedBox(height: 12),
            _buildReleaseItem(
              context,
              tag: 'SECURITY',
              title: 'Encrypted Backups',
              description:
                  'Exportable .nblbackup archives protected with AES-256-GCM authenticated encryption and Argon2id key derivation.',
            ),
          ],
        ),
      ),
    );
  }

  void _showFeedbackSheet(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const supportEmail = 'support@notehaven.app';

    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                color: colors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Feedback & Support',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Have a question, suggestion, or encountered an issue? Send us an email and we will be happy to help.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: AppRadii.mdRadius,
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.mail_outline_rounded, color: colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SelectableText(
                      supportEmail,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy Email Address'),
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: supportEmail));
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      behavior: SnackBarBehavior.floating,
                      content: Text(
                        'Support email copied to clipboard ($supportEmail)',
                      ),
                    ),
                    snackBarAnimationStyle:
                        AppMotion.reducedMotionOverride(context),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureBullet(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
  }) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: colors.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReleaseItem(
    BuildContext context, {
    required String tag,
    required String title,
    required String description,
  }) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  tag,
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About NoteHaven'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final horizontalInset = width > 700 ? (width - 640) / 2 : 16.0;

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalInset,
                  12,
                  horizontalInset,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                sliver: SliverList.list(
                  children: [
                    // Brand Identity Section
                    const SizedBox(height: 8),
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: AppRadii.xlRadius,
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.25),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.draw_rounded,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        'NoteHaven',
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Center(
                      child: Text(
                        'THE QUIET JOURNAL',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Text(
                          'A simple, calm and private space to capture notes, plan tasks, and organize your day.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Version Chip
                    Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 360),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.08),
                          borderRadius: AppRadii.fullRadius,
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _versionString,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Information Sections Group
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: AppRadii.lgRadius,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        children: [
                          _ActionTile(
                            icon: Icons.info_outline_rounded,
                            title: 'About the app',
                            subtitle: 'Purpose, key features and app overview',
                            onTap: () => _showAboutAppSheet(context),
                          ),
                          _divider(colors),
                          _ActionTile(
                            icon: Icons.shield_outlined,
                            title: 'Privacy & Security',
                            subtitle:
                                'Local storage, app lock, backup encryption',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PrivacySecurityScreen(),
                              ),
                            ),
                          ),
                          _divider(colors),
                          _ActionTile(
                            icon: Icons.layers_outlined,
                            title: 'Open-source licenses',
                            subtitle:
                                'Third-party open-source libraries and notices',
                            onTap: () {
                              final appVer = _rawVersion != null
                                  ? '$_rawVersion+$_buildNumber'
                                  : null;
                              showLicensePage(
                                context: context,
                                applicationName: 'NoteHaven',
                                applicationVersion: appVer,
                                applicationIcon: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    borderRadius: AppRadii.mdRadius,
                                  ),
                                  child: const Icon(
                                    Icons.draw_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              );
                            },
                          ),
                          _divider(colors),
                          _ActionTile(
                            icon: Icons.auto_awesome_outlined,
                            title: "What's New",
                            subtitle: 'Latest changes and improvements',
                            onTap: () => _showWhatsNewSheet(context),
                          ),
                          _divider(colors),
                          _ActionTile(
                            icon: Icons.chat_bubble_outline_rounded,
                            title: 'Feedback & Support',
                            subtitle: 'Share feedback or get help',
                            onTap: () => _showFeedbackSheet(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _divider(ColorScheme colors) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      endIndent: 16,
      color: colors.outlineVariant.withValues(alpha: 0.3),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: AppRadii.lgRadius,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: colors.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}
