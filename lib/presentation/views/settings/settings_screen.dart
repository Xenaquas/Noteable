import 'package:file_picker/file_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../core/services/workspace_restore.dart';
import '../../view_models/tasks_vm.dart';
import '../../../core/services/encrypted_backup_destination.dart';
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../view_models/di.dart';

import '../../../core/services/backup_service.dart';
import '../../../domain/entities/note_entity.dart';
import '../../view_models/app_settings_vm.dart';
import 'notification_center_screen.dart';
import '../about/about_screen.dart';
import '../about/privacy_security_screen.dart';
import '../../widgets/quiet_journal_illustration.dart';
import '../../../core/constants/app_tokens.dart';

const _supportedLocales = [
  Locale('en'),
  Locale('es'),
  Locale('fr'),
  Locale('de'),
  Locale('zh'),
  Locale('hi'),
];

const Map<String, String> _localeLabels = {
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'zh': 'Chinese',
  'hi': 'Hindi',
};

const _accentChoices = <String, Color>{
  'Pine teal': Color(0xFF276863),
  'Blue': Color(0xFF405F91),
  'Plum': Color(0xFF76547E),
  'Terracotta': Color(0xFF99513A),
};

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.showBackup = false});

  final bool showBackup;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _versionString = 'Unavailable';
  bool _backupBusy = false;
  final _settingsScroll = ScrollController();
  final _backupSection = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
    if (widget.showBackup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final sectionContext = _backupSection.currentContext;
        if (mounted && sectionContext != null) {
          Scrollable.ensureVisible(sectionContext, duration: Duration.zero);
        }
      });
    }
  }

  @override
  void dispose() {
    _settingsScroll.dispose();
    super.dispose();
  }

  Future<void> _loadAppInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _versionString = '${info.version}+${info.buildNumber}';
        });
      }
    } catch (_) {
      // The package version is unavailable on this platform.
    }
  }

  void _showNotificationChannelsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notification channels',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Critical alarms'),
                subtitle: const Text('Sound + vibration'),
                trailing: const Icon(Icons.info_outline),
                onTap: () => _showNotificationSettingsHint(
                  context,
                  title: 'Critical alarms',
                  body:
                      'Open system Settings → Apps → NoteHaven → Notifications to customize critical alarms.',
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_none_outlined),
                title: const Text('Standard reminders'),
                subtitle: const Text('Silent alerts'),
                trailing: const Icon(Icons.info_outline),
                onTap: () => _showNotificationSettingsHint(
                  context,
                  title: 'Standard reminders',
                  body:
                      'Open system Settings → Apps → NoteHaven → Notifications to customize standard reminders.',
                ),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => _showNotificationSettingsHint(
                  context,
                  title: 'Notification settings',
                  body:
                      'Open system Settings → Apps → NoteHaven → Notifications.',
                ),
                icon: const Icon(Icons.settings_outlined),
                label: const Text('How to open settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationSettingsHint(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showDialog<void>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.dialogRadius,
        ),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final vm = ref.read(appSettingsProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final horizontalInset = width > 832 ? (width - 800) / 2 : 16.0;
    final headline = Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings', style: headline),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: CustomScrollView(
        controller: _settingsScroll,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalInset,
              12,
              horizontalInset,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionHeader(label: 'Appearance'),
                  _GroupCard(
                    children: [
                      _ActionTile(
                        icon: settings.themeMode == ThemeMode.dark
                            ? Icons.dark_mode_outlined
                            : settings.themeMode == ThemeMode.light
                            ? Icons.light_mode_outlined
                            : Icons.brightness_auto_outlined,
                        title: 'Theme',
                        subtitle: _themeSubtitle(settings.themeMode),
                        trailing: Text(
                          _themeLabel(settings.themeMode),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                        onTap: () => _showThemeSheet(context, vm, settings),
                      ),
                      _ActionTile(
                        icon: Icons.palette_outlined,
                        title: 'Accent color',
                        subtitle:
                            'A saved accent takes precedence over system colors',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color:
                                    settings.highlightColor ??
                                    Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant
                                      .withValues(alpha: 0.6),
                                  width: 0.8,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                _accentLabel(settings.highlightColor),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _showAccentDialog(context, vm, settings),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(label: 'Writing & Readability'),
                  _GroupCard(
                    children: [
                      _ActionTile(
                        icon: Icons.text_fields,
                        title: 'Font Size',
                        subtitle: 'Editor and reading text scale',
                        trailing: Text(
                          '${(settings.fontSizeScale * 100).round()}%',
                        ),
                        onTap: () => _showFontSizeSheet(context, vm, settings),
                      ),
                      _ActionTile(
                        icon: Icons.font_download_outlined,
                        title: 'Font Family',
                        subtitle: 'Editor and interface typeface',
                        trailing: Text(settings.fontFamily),
                        onTap: () =>
                            _showFontFamilySheet(context, vm, settings),
                      ),
                      _SwitchTile(
                        icon: Icons.lightbulb_outline,
                        title: 'Keep Screen On',
                        subtitle:
                            'Keeps the display awake while NoteHaven is open',
                        value: settings.keepScreenOn,
                        onChanged: (v) => vm.setKeepScreenOn(v),
                      ),
                      _ActionTile(
                        icon: Icons.language,
                        title: 'Language',
                        subtitle: 'Application interface language',
                        trailing: Text(
                          _localeLabels[settings.locale.languageCode] ??
                              'System',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        onTap: () => _showLanguageSheet(context, vm, settings),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(label: 'Privacy & Security'),
                  _GroupCard(
                    children: [
                      _SwitchTile(
                        icon: Icons.lock_outline,
                        title: 'App Lock (PIN / device)',
                        subtitle:
                            'Protect private notes and vault with biometric or PIN',
                        value: settings.isBiometricEnabled,
                        onChanged: (enabled) async {
                          final capture = ref.read(captureProtectionProvider);
                          await capture.acquireScope('pin_auth');
                          try {
                            if (!context.mounted) return;
                            final lock = ref.read(lockServiceProvider);
                            final ok = enabled
                                ? await lock.configureAppProtection(context)
                                : await lock.authenticate(
                                    context: context,
                                    reason: 'Disable app lock',
                                  );
                            if (ok) await vm.setBiometricEnabled(enabled);
                          } finally {
                            capture.releaseScope('pin_auth');
                          }
                        },
                      ),
                      _ActionTile(
                        icon: Icons.timer_outlined,
                        title: 'Auto-lock Timer',
                        subtitle: settings.isBiometricEnabled
                            ? 'Locks after the selected time; background locks immediately'
                            : 'Requires App Lock to be enabled',
                        trailing: Text(
                          settings.isBiometricEnabled
                              ? (settings.autoLockMinutes == 0
                                    ? 'Off'
                                    : '${settings.autoLockMinutes} min')
                              : 'Disabled',
                          style: TextStyle(
                            color: settings.isBiometricEnabled
                                ? null
                                : Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        onTap: settings.isBiometricEnabled
                            ? () => _showAutoLockSheet(context, vm, settings)
                            : () => _showSnack(
                                'Enable App Lock to activate the auto-lock timer.',
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(label: 'Reminders & Notifications'),
                  _GroupCard(
                    children: [
                      _ActionTile(
                        icon: Icons.notifications_outlined,
                        title: 'Notification Center',
                        subtitle: 'Reminders, alerts, and badges',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const NotificationCenterScreen(),
                          ),
                        ),
                      ),
                      _ActionTile(
                        icon: Icons.notifications_active_outlined,
                        title: 'Notification Channels',
                        subtitle: 'Critical alarms and silent reminders',
                        onTap: () => _showNotificationChannelsSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SectionHeader(key: _backupSection, label: 'Backup & Data'),
                  _GroupCard(
                    children: [
                      _ActionTile(
                        icon: Icons.file_upload_outlined,
                        title: 'Encrypted Workspace Backup',
                        subtitle: 'Notes, media, tasks, schedules and settings',
                        onTap: _backupBusy ? null : () => _handleExportAll(),
                      ),
                      _ActionTile(
                        icon: Icons.note_alt_outlined,
                        title: 'Export Single Note',
                        subtitle: 'Export individual note archive',
                        onTap: _backupBusy
                            ? null
                            : () => _handleExportSingleNote(),
                      ),
                      _ActionTile(
                        icon: Icons.file_download_outlined,
                        title: 'Restore from File',
                        subtitle: 'Restore workspace or single note snapshot',
                        onTap: _backupBusy ? null : () => _handleRestore(),
                      ),
                      const _ActionTile(
                        icon: Icons.shield_outlined,
                        title: 'Local Storage',
                        subtitle:
                            'Workspace data is stored on this device. Exported backups are protected by your backup passphrase.',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(label: 'About'),
                  _GroupCard(
                    children: [
                      _ActionTile(
                        icon: Icons.info_outline,
                        title: 'App Version',
                        trailing: Text(_versionString),
                      ),
                      _ActionTile(
                        icon: Icons.favorite_outline,
                        title: 'NoteHaven',
                        subtitle: 'Offline-first quiet journal, notes & tasks',
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AboutScreen(),
                          ),
                        ),
                      ),
                      _ActionTile(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy',
                        subtitle:
                            'App Lock controls access; it does not encrypt data stored on this device.',
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PrivacySecurityScreen(),
                          ),
                        ),
                      ),
                      _ActionTile(
                        icon: Icons.article_outlined,
                        title: 'Licenses',
                        onTap: () => showLicensePage(context: context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  String _accentLabel(Color? color) {
    if (color == null) return 'System or brand';
    for (final choice in _accentChoices.entries) {
      if (choice.value.toARGB32() == color.toARGB32()) return choice.key;
    }
    return 'Custom';
  }

  Future<void> _showAccentDialog(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final selected = await showDialog<String>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Accent color'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'default'),
            child: Text(
              settings.highlightColor == null
                  ? 'System or brand (selected)'
                  : 'System or brand',
            ),
          ),
          for (final choice in _accentChoices.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, choice.key),
              child: Text(
                _accentLabel(settings.highlightColor) == choice.key
                    ? '${choice.key} (selected)'
                    : choice.key,
              ),
            ),
        ],
      ),
    );
    if (selected == null) return;
    if (selected == 'default') {
      await vm.clearHighlightColor();
    } else {
      await vm.setHighlightColor(_accentChoices[selected]!);
    }
  }

  String _themeSubtitle(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Follows device appearance and brightness';
      case ThemeMode.light:
        return 'Clean, crisp light surfaces';
      case ThemeMode.dark:
        return 'Calm, low-glare dark surfaces';
    }
  }

  Locale _resolveLocale(Locale locale) {
    return _supportedLocales.firstWhere(
      (l) => l.languageCode == locale.languageCode,
      orElse: () => const Locale('en'),
    );
  }

  Future<void> _handleExportAll() => _exportEncrypted();

  Future<void> _handleRestore() async {
    if (_backupBusy) {
      return;
    }
    if (!ref.read(workspaceRestoreReleaseEnabledProvider)) {
      _showSnack(
        'Workspace restore is disabled until Android recovery verification passes.',
      );
      return;
    }
    setState(() => _backupBusy = true);
    final capture = ref.read(captureProtectionProvider);
    try {
      final selected = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['nblbackup', 'zip'],
      );
      if (selected == null || selected.files.isEmpty) {
        _showSnack('Restore canceled.');
        return;
      }
      await capture.acquireScope('sensitive_recovery');
      final path = selected.files.single.path;
      if (path == null) {
        _showSnack('This provider did not supply a readable backup file.');
        return;
      }
      if (!mounted) {
        return;
      }
      final lock = ref.read(lockServiceProvider);
      if (ref.read(noteAuthorizationProvider).blocked &&
          !await lock.configureAppProtection(context)) {
        _showSnack('Restore canceled.');
        return;
      }
      if (!mounted) {
        return;
      }
      final file = File(path);
      final input = await file.open();
      final List<int> prefix;
      try {
        prefix = await input.read(2);
      } finally {
        await input.close();
      }
      String? password;
      if (prefix.length != 2 || prefix[0] != 0x50 || prefix[1] != 0x4b) {
        if (!mounted) {
          return;
        }
        password = await _backupPassphrase(confirm: false);
        if (password == null) {
          _showSnack('Restore canceled.');
          return;
        }
      }
      final service = ref.read(workspaceRestoreProvider);
      final inspection = await service.inspect(file, passphrase: password);
      if (!mounted) {
        return;
      }
      if (inspection.requiresProtection &&
          !await lock.authorizeRestore(context)) {
        _showSnack('Restore canceled. Private records were not activated.');
        return;
      }
      if (!mounted) {
        return;
      }
      final mode = await showDialog<RestoreMode>(
        context: context,
        animationStyle: AppMotion.reducedMotionOverride(context),
        builder: (ctx) => AlertDialog(
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.dialogRadius,
          ),
          title: const Text('Choose restore mode'),
          content: Text(
            '${inspection.legacy
                ? 'Legacy notes-only archive. Media, productivity records and settings are absent.'
                : inspection.scope == 'note'
                ? 'Single note and its media only.'
                : 'Complete encrypted workspace snapshot.'}\n\nClean restore requires an empty workspace. Merge adds copies and retains existing display settings. Existing records are never overwritten.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, RestoreMode.clean),
              child: const Text('Clean workspace'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, RestoreMode.merge),
              child: const Text('Merge'),
            ),
          ],
        ),
      );
      if (mode == null || !mounted) {
        _showSnack('Restore canceled.');
        return;
      }
      final result = await _backupProgress(
        (token, progress) => service.restore(
          file,
          passphrase: password,
          mode: mode,
          cancellation: token,
          onProgress: progress,
        ),
      );
      if (!mounted) {
        return;
      }
      if (result.status == RestoreStatus.completed) {
        ref.invalidate(appSettingsProvider);
        await ref.read(tasksVmProvider).load();
      }
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        animationStyle: AppMotion.reducedMotionOverride(context),
        builder: (ctx) => AlertDialog(
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.dialogRadius,
          ),
          title: Text(switch (result.status) {
            RestoreStatus.completed => 'Restore verified',
            RestoreStatus.canceled => 'Restore canceled',
            RestoreStatus.failed => 'Restore failed',
            RestoreStatus.recoveryRequired => 'Recovery required',
          }),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Imported: ${result.importedTotal} · Updated: ${result.updated.values.fold<int>(0, (a, b) => a + b)} · Skipped: ${result.skipped.values.fold<int>(0, (a, b) => a + b)} · Failed: ${result.failed.values.fold<int>(0, (a, b) => a + b)}',
                ),
                Text(
                  'Media: ${result.mediaCount} files, ${result.mediaBytes} bytes',
                ),
                if (result.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(result.error!),
                  ),
                for (final warning in result.warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(warning),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on FormatException catch (error) {
      _showSnack(error.message);
    } catch (_) {
      _showSnack(
        'Restore could not complete. No successful import was confirmed.',
      );
    } finally {
      capture.releaseScope('sensitive_recovery');
      if (mounted) {
        setState(() => _backupBusy = false);
      }
    }
  }

  Future<void> _handleExportSingleNote() async {
    if (_backupBusy) {
      return;
    }
    final notes = (await ref.read(noteRepoProvider).listNotes())
        .where((note) => !note.isLocked)
        .toList();
    if (!mounted) {
      return;
    }
    if (notes.isEmpty) {
      _showSnack('No public notes to export.');
      return;
    }
    final note = await _pickNote(notes);
    if (note != null && mounted) {
      await _exportEncrypted(noteId: note.id);
    }
  }

  Future<void> _exportEncrypted({int? noteId}) async {
    if (_backupBusy) {
      return;
    }
    setState(() => _backupBusy = true);
    BackupArtifact? artifact;
    var retainArtifact = false;
    try {
      final lock = ref.read(lockServiceProvider);
      if (noteId == null && !await lock.authorizeBackup(context)) {
        _showSnack('Backup canceled.');
        return;
      }
      if (!mounted) {
        return;
      }
      final password = await _backupPassphrase(confirm: true);
      if (password == null || !mounted) {
        if (mounted) {
          _showSnack('Backup canceled.');
        }
        return;
      }
      final created = await _backupProgress(
        (token, progress) => ref
            .read(backupServiceProvider)
            .createWorkspaceBackup(
              passphrase: password,
              noteId: noteId,
              cancellation: token,
              onProgress: progress,
            ),
      );
      artifact = created;
      if (!mounted) {
        return;
      }
      retainArtifact = true;
      final destination = await EncryptedBackupDestination.save(created.file);
      retainArtifact = false;
      if (mounted) {
        final totalRecords = created.counts.values.fold<int>(0, (a, b) => a + b);
        if (destination == null) {
          _showSnack('Backup save canceled.');
        } else {
          await showDialog<void>(
            context: context,
            animationStyle: AppMotion.reducedMotionOverride(context),
            builder: (ctx) => AlertDialog(
              icon: const QuietJournalIllustration(
                asset: QuietJournalAsset.backupSuccess,
                size: 108,
              ),
              title: const Text('Backup saved', textAlign: TextAlign.center),
              content: Text(
                'Encrypted backup saved ($totalRecords records).',
                textAlign: TextAlign.center,
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        }
      }
    } on BackupCanceled {
      if (mounted) {
        _showSnack('Backup canceled.');
      }
    } on FormatException catch (error) {
      if (mounted) {
        _showSnack(error.message);
      }
    } catch (_) {
      if (mounted) {
        _showSnack(
          retainArtifact
              ? 'Destination not verified. The encrypted backup is retained in app storage.'
              : 'Backup failed. No complete backup was confirmed.',
        );
      }
    } finally {
      if (artifact != null && !retainArtifact) {
        try {
          if (await artifact.file.exists()) {
            await artifact.file.delete();
          }
        } on FileSystemException {
          debugPrint('Encrypted export cleanup deferred.');
        }
      }
      if (mounted) {
        setState(() => _backupBusy = false);
      }
    }
  }

  Future<String?> _backupPassphrase({required bool confirm}) async {
    final password = TextEditingController();
    final confirmation = TextEditingController();
    final form = GlobalKey<FormState>();
    final authorization = ref.read(noteAuthorizationProvider);
    final generation = authorization.generation;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<String>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.dialogRadius,
        ),
        scrollable: true,
        title: Text(confirm ? 'Create backup passphrase' : 'Unlock backup'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Use a separate passphrase of at least 12 characters. Keep it safe: it cannot be recovered with your app PIN.',
              ),
              TextFormField(
                controller: password,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Backup passphrase',
                ),
                validator: (value) => value == null || value.runes.length < 12
                    ? 'Use at least 12 characters'
                    : null,
              ),
              if (confirm)
                TextFormField(
                  controller: confirmation,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Confirm passphrase',
                  ),
                  validator: (value) => value != password.text
                      ? 'Passphrases do not match'
                      : null,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, password.text);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    void revoked() {
      if (generation != authorization.generation && route.isActive) {
        navigator.removeRoute(route);
      }
    }

    authorization.addListener(revoked);
    try {
      return await navigator.push(route);
    } finally {
      authorization.removeListener(revoked);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        password.dispose();
        confirmation.dispose();
      });
    }
  }

  Future<T> _backupProgress<T>(
    Future<T> Function(BackupCancellation, void Function(String)) operation,
  ) async {
    final token = BackupCancellation();
    final status = ValueNotifier<String>('Preparing');
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      animationStyle: AppMotion.reducedMotionOverride(context),
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.dialogRadius,
          ),
          title: const Text('Workspace backup'),
          content: ValueListenableBuilder<String>(
            valueListenable: status,
            builder: (_, value, child) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LinearProgressIndicator(),
                const SizedBox(height: 16),
                Text(value),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                token.cancel();
                status.value = 'Canceling safely';
              },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    unawaited(navigator.push(route));
    try {
      return await operation(
        token,
        (value) => status.value = switch (value) {
          'before validation' => 'Checking backup',
          'before staging' || 'during media staging' => 'Preparing media',
          'after validation' => 'Preparing import',
          'during note writes' || 'between databases' => 'Restoring records',
          'before media publication' => 'Restoring media',
          'before verification' => 'Verifying restored data',
          'after completion journal commit' ||
          'before completion-journal cleanup' => 'Finishing',
          _ => value,
        },
      );
    } finally {
      if (route.isActive) {
        navigator.removeRoute(route);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => status.dispose());
    }
  }

  Future<NoteEntity?> _pickNote(List<NoteEntity> notes) async {
    return showModalBottomSheet<NoteEntity>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (_) {
        final height = notes.length > 6
            ? 360.0
            : (notes.length * 64 + 120).toDouble();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Select a note',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: SizedBox(
                    height: height.clamp(220.0, 420.0).toDouble(),
                    child: ListView.separated(
                      itemCount: notes.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final note = notes[i];
                        final title = note.title.isEmpty
                            ? 'Untitled note'
                            : note.title;
                        return ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(note.category),
                          trailing: Text(
                            DateFormat('MMM d').format(note.updatedAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onTap: () => Navigator.pop(context, note),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showLanguageSheet(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final selected = await showModalBottomSheet<Locale>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => _RadioSheet<Locale>(
        title: 'Language',
        options: _supportedLocales,
        selected: _resolveLocale(settings.locale),
        labelBuilder: (loc) =>
            _localeLabels[loc.languageCode] ?? loc.languageCode,
      ),
    );
    if (selected != null) vm.setLocale(selected);
  }

  Future<void> _showThemeSheet(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => _ThemeModeSheet(
        currentMode: settings.themeMode,
        useDynamicColor: settings.useDynamicColor,
        onDynamicColorChanged: vm.setUseDynamicColor,
        onModeSelected: (mode) {
          Navigator.pop(ctx, mode);
        },
      ),
    );
    if (selected != null) await vm.setThemeMode(selected);
  }

  Future<void> _showFontFamilySheet(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final families = AppTypography.supportedFamilies;
    final selected = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => _RadioSheet<String>(
        title: 'Font Family',
        options: families,
        selected: AppTypography.resolveFontFamily(settings.fontFamily),
        labelBuilder: AppTypography.displayLabelFor,
      ),
    );
    if (selected != null) vm.setFontFamily(selected);
  }

  Future<void> _showFontSizeSheet(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final double? picked = await showModalBottomSheet<double>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) {
        double temp = settings.fontSizeScale;
        return StatefulBuilder(
          builder: (context, setState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                left: 20,
                right: 20,
                top: 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Font Size',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, temp),
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Preview',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'NoteHaven',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 18 * temp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Slider(
                    value: temp,
                    min: 0.8,
                    max: 1.4,
                    divisions: 6,
                    label: '${(temp * 100).round()}%',
                    onChanged: (v) => setState(() => temp = v),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
    if (picked != null) vm.setFontSizeScale(picked);
  }

  Future<void> _showAutoLockSheet(
    BuildContext context,
    AppSettingsViewModel vm,
    AppSettingsState settings,
  ) async {
    final options = [0, 1, 3, 5, 10];
    final selected = await showModalBottomSheet<int>(
      context: context,
      sheetAnimationStyle: AppMotion.reducedMotionOverride(context),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTopRadius,
      ),
      builder: (ctx) => _RadioSheet<int>(
        title: 'Auto-lock Timer',
        options: options,
        selected: settings.autoLockMinutes,
        labelBuilder: (m) => m == 0 ? 'Off' : '$m min',
      ),
    );
    if (selected != null) vm.setAutoLockMinutes(selected);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
      snackBarAnimationStyle: AppMotion.reducedMotionOverride(context),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          letterSpacing: 1.1,
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
          width: 1.0,
        ),
      ),
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              Divider(
                height: 1,
                thickness: 0.6,
                indent: 64,
                endIndent: 16,
                color: colors.outlineVariant.withValues(alpha: 0.3),
              ),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: DefaultTextStyle(
                  style:
                      Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ) ??
                      const TextStyle(),
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  child: trailing!,
                ),
              ),
            ],
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Semantics(
              label: title,
              toggled: value,
              child: Switch.adaptive(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeModeSheet extends StatefulWidget {
  const _ThemeModeSheet({
    required this.currentMode,
    required this.useDynamicColor,
    required this.onDynamicColorChanged,
    required this.onModeSelected,
  });

  final ThemeMode currentMode;
  final bool useDynamicColor;
  final ValueChanged<bool> onDynamicColorChanged;
  final ValueChanged<ThemeMode> onModeSelected;

  @override
  State<_ThemeModeSheet> createState() => _ThemeModeSheetState();
}

class _ThemeModeSheetState extends State<_ThemeModeSheet> {
  late bool _useDynamicColor = widget.useDynamicColor;

  void _setDynamicColor(bool enabled) {
    setState(() => _useDynamicColor = enabled);
    widget.onDynamicColorChanged(enabled);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final options = [
      (
        mode: ThemeMode.system,
        title: 'System default',
        subtitle: 'Matches device appearance and system brightness',
        icon: Icons.brightness_auto_outlined,
        activeIcon: Icons.brightness_auto,
      ),
      (
        mode: ThemeMode.light,
        title: 'Light',
        subtitle: 'Clean, bright surfaces for daytime writing',
        icon: Icons.light_mode_outlined,
        activeIcon: Icons.light_mode,
      ),
      (
        mode: ThemeMode.dark,
        title: 'Dark',
        subtitle: 'Calm, low-glare dark surfaces for focus and night',
        icon: Icons.dark_mode_outlined,
        activeIcon: Icons.dark_mode,
      ),
    ];

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                Text(
                  'Appearance',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose how NoteHaven renders across all screens',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use Material You colors'),
                  subtitle: Text(
                    _useDynamicColor
                        ? 'Match Android wallpaper colors when available'
                        : 'Use your saved accent or NoteHaven Quiet Journal',
                  ),
                  value: _useDynamicColor,
                  onChanged: _setDynamicColor,
                ),
                for (final opt in options) ...[
                  _buildOptionTile(
                    context,
                    opt,
                    opt.mode == widget.currentMode,
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Saved accent first, then Material You when enabled, then Quiet Journal Warm Linen fallback.',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile(
    BuildContext context,
    ({
      ThemeMode mode,
      String title,
      String subtitle,
      IconData icon,
      IconData activeIcon,
    })
    opt,
    bool isSelected,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      selected: isSelected,
      button: true,
      label: '${opt.title}: ${opt.subtitle}',
      child: Material(
        color: isSelected
            ? colors.primaryContainer.withValues(alpha: 0.35)
            : colors.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => widget.onModeSelected(opt.mode),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: isSelected
                      ? colors.primary
                      : colors.surfaceContainerHighest,
                  foregroundColor: isSelected
                      ? colors.onPrimary
                      : colors.onSurfaceVariant,
                  child: Icon(isSelected ? opt.activeIcon : opt.icon, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opt.title,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected
                              ? colors.onSurface
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        opt.subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: isSelected ? colors.primary : colors.outlineVariant,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioSheet<T> extends StatelessWidget {
  const _RadioSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    this.subtitleBuilder,
  });

  final String title;
  final List<T> options;
  final T selected;
  final String Function(T) labelBuilder;
  final String Function(T)? subtitleBuilder;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.7;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxHeight,
              maxWidth: constraints.maxWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, selected),
                        child: const Text('Confirm'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<T>(
                    groupValue: selected,
                    onChanged: (v) => Navigator.pop(context, v),
                    child: Column(
                      children: options
                          .map(
                            (o) => RadioListTile<T>(
                              value: o,
                              title: Text(labelBuilder(o)),
                              subtitle: subtitleBuilder != null
                                  ? Text(subtitleBuilder!(o))
                                  : null,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class BlockPicker extends StatelessWidget {
  const BlockPicker({
    super.key,
    required this.pickerColor,
    required this.onColorChanged,
  });

  final Color pickerColor;
  final ValueChanged<Color> onColorChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _swatches
          .map(
            (c) => GestureDetector(
              onTap: () => onColorChanged(c),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c.toARGB32() == pickerColor.toARGB32()
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade400,
                    width: c.toARGB32() == pickerColor.toARGB32() ? 2 : 1,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

const _swatches = [
  Color(0xFFFFFFFF),
  Color(0xFFF5F5F5),
  Color(0xFFE8ECEF),
  Color(0xFFDCE5F5),
  Color(0xFFC8E6C9),
  Color(0xFFFFECB3),
  Color(0xFFFFCDD2),
  Color(0xFF000000),
  Color(0xFF1F2933),
  Color(0xFF374151),
  Color(0xFF4B5563),
  Color(0xFF6B7280),
];
