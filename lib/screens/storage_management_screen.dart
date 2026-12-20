import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'manage_music_screen.dart';
import 'backup_restore_screen.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  State<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  late Future<Map<String, dynamic>> _overviewFuture;
  bool _isClearingHistory = false;

  @override
  void initState() {
    super.initState();
    _overviewFuture = DatabaseHelper.instance.getStorageOverview();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _overviewFuture = DatabaseHelper.instance.getStorageOverview();
    });
  }

  int _value(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : null,
      ),
    );
  }

  Future<void> _openManageMusic() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ManageMusicScreen()),
    );
    _refresh();
  }

  Future<void> _openBackupRestore() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
    );
    _refresh();
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear listening history?'),
        content: const Text(
          'This removes listening-history records for the current profile. '
          'Music files, playlists, liked songs, lyrics and other profiles will not be deleted. '
          'Your Music Insights and Wrapped statistics for this profile will be reset.',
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
            child: const Text('Clear history'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isClearingHistory = true);
    try {
      final deleted = await DatabaseHelper.instance
          .clearListeningHistoryForActiveProfile();
      if (!mounted) return;
      _refresh();
      _showMessage('$deleted listening-history records removed.');
    } catch (error) {
      _showMessage('Could not clear listening history: $error', error: true);
    } finally {
      if (mounted) setState(() => _isClearingHistory = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Storage & Data',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh storage information',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _overviewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 42),
                    const SizedBox(height: 12),
                    Text('Could not load storage information: ${snapshot.error}'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data ?? <String, dynamic>{};
          final audioBytes = _value(data, 'audio_bytes');
          final artworkBytes = _value(data, 'artwork_bytes');
          final totalBytes = _value(data, 'total_media_bytes');
          final importedTracks = _value(data, 'imported_tracks');
          final missingFiles = _value(data, 'missing_files');

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _sectionHeader('IMPORTED MEDIA', accent),
              const SizedBox(height: 12),
              _surfaceCard(
                context,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.storage_rounded, color: accent, size: 22),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Media files used by this profile',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            _formatBytes(totalBytes),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _storageRow(
                        context,
                        'Audio files',
                        _formatBytes(audioBytes),
                        Icons.music_note_rounded,
                      ),
                      const SizedBox(height: 12),
                      _storageRow(
                        context,
                        'Artwork images',
                        _formatBytes(artworkBytes),
                        Icons.image_outlined,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'This is the size of unique app-managed imported media files referenced by songs visible to the active profile. Built-in audio assets and database files are not included.',
                        style: TextStyle(color: muted, fontSize: 12, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _sectionHeader('YOUR LIBRARY DATA', accent),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 660 ? 3 : 2;
                  final gap = 12.0;
                  final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                  final metrics = <(String, int, IconData)>[
                    ('Imported tracks', importedTracks, Icons.library_music_rounded),
                    ('Personal tracks', _value(data, 'personal_tracks'), Icons.person_outline_rounded),
                    ('Shared tracks', _value(data, 'shared_tracks'), Icons.people_outline_rounded),
                    ('Playlists', _value(data, 'playlists_count'), Icons.queue_music_rounded),
                    ('Liked songs', _value(data, 'liked_songs_count'), Icons.favorite_rounded),
                    ('History records', _value(data, 'listening_history_count'), Icons.history_rounded),
                  ];
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: metrics
                        .map(
                          (item) => SizedBox(
                            width: width,
                            child: _metricCard(
                              context,
                              label: item.$1,
                              value: item.$2,
                              icon: item.$3,
                              accent: accent,
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              if (missingFiles > 0) ...[
                const SizedBox(height: 14),
                _surfaceCard(
                  context,
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                    title: Text('$missingFiles media file(s) could not be found'),
                    subtitle: const Text(
                      'Some imported songs may point to files that are no longer available.',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              _sectionHeader('DATA ACTIONS', accent),
              const SizedBox(height: 12),
              _surfaceCard(
                context,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.backup_rounded, color: accent),
                      title: const Text(
                        'Backup & Restore',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Back up or restore profiles, playlists and imported music',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _openBackupRestore,
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    ),
                    ListTile(
                      leading: Icon(Icons.library_music_rounded, color: accent),
                      title: const Text(
                        'Manage imported music',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text('Edit song details, artwork or remove imported tracks'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _openManageMusic,
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),
                      title: const Text(
                        'Clear listening history',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Remove history for this profile only; other library data is kept',
                      ),
                      trailing: _isClearingHistory
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: _isClearingHistory ? null : _clearHistory,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Clearing history resets this profile’s Music Insights, Listening Trends and Wrapped history. It does not delete audio files, playlists, favourites, lyrics or data belonging to other profiles.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.45),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String title, Color accent) => Text(
        title,
        style: TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      );

  Widget _surfaceCard(BuildContext context, {required Widget child}) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
        child: child,
      );

  Widget _storageRow(
    BuildContext context,
    String title,
    String value,
    IconData icon,
  ) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62);
    return Row(
      children: [
        Icon(icon, size: 18, color: muted),
        const SizedBox(width: 10),
        Expanded(child: Text(title)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _metricCard(
    BuildContext context, {
    required String label,
    required int value,
    required IconData icon,
    required Color accent,
  }) => _surfaceCard(
        context,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$value',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
