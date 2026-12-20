import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import '../services/backup_restore_service.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _busy = false;
  String? _status;
  bool _lastActionFailed = false;

  void _setStatus(String message, {bool failed = false}) {
    if (!mounted) return;
    setState(() {
      _status = message;
      _lastActionFailed = failed;
    });
  }

  Future<void> _createBackup() async {
    final destination = await BackupRestoreService.instance.chooseBackupDestination();
    if (destination == null || !mounted) return;
    setState(() => _busy = true);
    _setStatus('Preparing database and copying music files…');
    try {
      final savedPath = await BackupRestoreService.instance.createBackup(destination);
      _setStatus('Backup completed successfully.');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Backup completed'),
          content: SelectableText(
            'Your Zing Music backup was saved here:\n\n$savedPath\n\n'
            'Keep the entire backup folder together. It contains profile security data, so store it somewhere private.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      _setStatus('Backup failed: $error', failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final selected = await BackupRestoreService.instance.chooseBackupFolder();
    if (selected == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final manifest = await BackupRestoreService.instance.inspectBackup(selected);
      if (!mounted) return;
      final created = manifest['createdAtUtc']?.toString() ?? 'Unknown date';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Replace current app data?'),
          content: Text(
            'This backup was created: $created\n\n'
            'Restoring replaces the current database, profiles, preferences, playlists, favourites, lyrics, imported music, artwork and profile photos. '
            'Make a fresh backup first if you need to keep your current data.\n\n'
            'Stop playback before continuing. The app should be restarted after restore.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Restore and replace'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      await context.read<MusicController>().stop();
      _setStatus('Restoring database and media files…');
      await BackupRestoreService.instance.restoreBackup(selected);
      _setStatus('Restore completed. Restart Zing Music to reload restored settings.');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restore completed'),
          content: const Text(
            'Your backup has been restored. Close Zing Music completely and open it again so the restored profile, theme and preferences are loaded.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Understood'),
            ),
          ],
        ),
      );
    } catch (error) {
      _setStatus('Restore failed: $error', failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;
    final muted = scheme.onSurface.withValues(alpha: 0.68);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Restore', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.cloud_upload_rounded, color: accent, size: 34),
                const SizedBox(height: 12),
                const Text('Protect your Zing Music library',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(
                  'Back up your database and app-managed files into one folder. You can copy that entire folder to an external drive or another computer, then restore it later.',
                  style: TextStyle(color: muted, height: 1.45),
                ),
                const SizedBox(height: 16),
                _includedRow(Icons.storage_rounded, 'Profiles, PIN settings and preferences'),
                _includedRow(Icons.library_music_rounded, 'Imported audio and artwork'),
                _includedRow(Icons.queue_music_rounded, 'Playlists, favourites and lyrics'),
                _includedRow(Icons.history_rounded, 'Listening history and Music Insights data'),
                _includedRow(Icons.account_circle_outlined, 'Profile photos and playlist covers'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _actionCard(
            icon: Icons.backup_rounded,
            title: 'Create backup',
            subtitle: 'Choose a destination folder. Zing Music creates a timestamped backup folder inside it.',
            buttonLabel: 'Choose backup location',
            onPressed: _busy ? null : _createBackup,
            accent: accent,
          ),
          const SizedBox(height: 12),
          _actionCard(
            icon: Icons.settings_backup_restore_rounded,
            title: 'Restore backup',
            subtitle: 'Select an existing ZingMusic_Backup folder. Current app data will be replaced.',
            buttonLabel: 'Select backup folder',
            onPressed: _busy ? null : _restoreBackup,
            accent: accent,
            destructive: true,
          ),
          if (_busy) ...[
            const SizedBox(height: 20),
            const LinearProgressIndicator(),
          ],
          if (_status != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _lastActionFailed
                    ? Colors.redAccent.withValues(alpha: 0.10)
                    : accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _status!,
                style: TextStyle(
                  color: _lastActionFailed ? Colors.redAccent : scheme.onSurface,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Important: backups contain personal library information and profile security hashes. Keep the backup folder private. Restore replaces the current app data; it is not a merge operation.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _includedRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 17),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback? onPressed,
    required Color accent,
    bool destructive = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final actionColor = destructive ? Colors.redAccent : accent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: actionColor, size: 25),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.68), height: 1.4)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(destructive ? Icons.restore_rounded : Icons.folder_open_rounded),
              label: Text(buttonLabel),
              style: FilledButton.styleFrom(
                backgroundColor: actionColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
