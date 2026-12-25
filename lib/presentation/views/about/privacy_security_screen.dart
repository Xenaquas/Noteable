import 'package:flutter/material.dart';

import '../../../core/constants/app_tokens.dart';

/// Dedicated read-only page detailing NoteHaven's privacy, data ownership,
/// and security boundaries according to the approved design specification.
class PrivacySecurityScreen extends StatelessWidget {
  const PrivacySecurityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy & Security'),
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
                  16,
                  horizontalInset,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                sliver: SliverList.list(
                  children: [
                    // Hero Shield / Lock graphic
                    Center(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.shield_outlined,
                          size: 44,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        'Your data, your control.',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Text(
                          'NoteHaven is built as a quiet, offline-first sanctuary. We believe your thoughts, reflections, and tasks belong solely to you.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Card 1: Local Data Storage
                    _PrivacyCard(
                      icon: Icons.storage_rounded,
                      title: 'Local Data Storage',
                      headline:
                          'All notes, tasks, and attachments are stored locally on your device.',
                      details:
                          'NoteHaven does not require an account, has no analytics or tracking telemetry, and never connects to remote cloud databases. All notes, task lists, calendar events, and attached media reside strictly in on-device storage (SQLite database and isolated app storage).',
                    ),
                    const SizedBox(height: 14),

                    // Card 2: App Lock
                    _PrivacyCard(
                      icon: Icons.lock_outline_rounded,
                      title: 'App Lock',
                      headline:
                          'Restricts access to the app using a PIN or biometric authentication.',
                      details:
                          'When App Lock is enabled, NoteHaven requires your biometric credential (fingerprint or face unlock) or custom PIN before granting access to your notes, schedule, or Private Notes vault. Background previews and screenshots in the Android task switcher are automatically obscured when locked.',
                    ),
                    const SizedBox(height: 14),

                    // Card 3: Encrypted Backups
                    _PrivacyCard(
                      icon: Icons.verified_user_outlined,
                      title: 'Encrypted Backups',
                      headline:
                          'Backups exported from the app are encrypted (AES-GCM + Argon2id).',
                      details:
                          'Exported workspace archive files (.nblbackup) are cryptographically sealed with authenticated AES-256-GCM encryption. Keys are derived from your separate backup passphrase using memory-hard Argon2id key derivation, preventing unauthorized offline extraction.',
                    ),
                    const SizedBox(height: 14),

                    // Card 4: Honest Architectural Boundary Callout
                    Container(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.25),
                        borderRadius: AppRadii.lgRadius,
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: colors.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Note',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'The app lock protects access to your data. On-device data is stored locally and is not separately encrypted.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.onSurface,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'App Lock provides application-level authentication. Live on-device SQLite databases and media files rely on Android Linux user-ID sandbox isolation. For complete device defense, use device-level lock screens with hardware encryption, and safeguard exported backup files with a strong passphrase.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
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
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({
    required this.icon,
    required this.title,
    required this.headline,
    required this.details,
  });

  final IconData icon;
  final String title;
  final String headline;
  final String details;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            headline,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            details,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
