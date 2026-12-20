import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';

/// Manage imported music stored in Zing Music's application-owned storage.
/// Built-in songs are intentionally not editable or deletable from this page.
class ManageMusicScreen extends StatefulWidget {
  const ManageMusicScreen({super.key});

  @override
  State<ManageMusicScreen> createState() => _ManageMusicScreenState();
}

class _ManageMusicScreenState extends State<ManageMusicScreen> {
  late Future<List<Map<String, dynamic>>> _tracksFuture;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tracksFuture = DatabaseHelper.instance.getImportedTracks();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _tracksFuture = DatabaseHelper.instance.getImportedTracks();
    });
  }

  String _durationLabel(dynamic value) {
    final milliseconds = value is int ? value : int.tryParse('$value') ?? 0;
    final duration = Duration(milliseconds: milliseconds);
    return '${duration.inMinutes}:${duration.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? Colors.red.shade700 : null,
      ),
    );
  }

  Future<void> _editTrack(Map<String, dynamic> track) async {
    if (!await DatabaseHelper.instance.canManageImportedTrack(track['id'] as int)) {
      _message('You do not have permission to edit this song.', error: true);
      return;
    }
    final title = TextEditingController(text: '${track['title'] ?? ''}');
    final artist = TextEditingController(text: '${track['artist'] ?? ''}');
    final album = TextEditingController(text: '${track['album'] ?? ''}');
    final genre = TextEditingController(text: '${track['genre'] ?? ''}');
    final year = TextEditingController(text: '${track['release_year'] ?? ''}');
    final description = TextEditingController(text: '${track['description'] ?? ''}');

    try {
      final values = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit song information'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _editField(title, 'Song title'),
                  _editField(artist, 'Artist'),
                  _editField(album, 'Album'),
                  _editField(genre, 'Genre'),
                  _editField(year, 'Release year', keyboardType: TextInputType.number),
                  _editField(description, 'Description', maxLines: 3),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty || artist.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Song title and artist are required.')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, {
                  'title': title.text.trim(),
                  'artist': artist.text.trim(),
                  'album': album.text.trim(),
                  'genre': genre.text.trim(),
                  'release_year': int.tryParse(year.text.trim()),
                  'description': description.text.trim(),
                });
              },
              child: const Text('Save changes'),
            ),
          ],
        ),
      );

      if (values == null || !mounted) return;
      setState(() => _busy = true);
      await DatabaseHelper.instance.updateImportedTrack(track['id'] as int, values);
      await context.read<MusicController>().refreshImportedSongs();
      _reload();
      _message('Song information updated.');
    } catch (error) {
      _message('Could not update song: $error', error: true);
    } finally {
      title.dispose();
      artist.dispose();
      album.dispose();
      genre.dispose();
      year.dispose();
      description.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _editField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Future<void> _changeArtwork(Map<String, dynamic> track) async {
    if (!await DatabaseHelper.instance.canManageImportedTrack(track['id'] as int)) {
      _message('You do not have permission to change this artwork.', error: true);
      return;
    }
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
        allowMultiple: false,
      );
      if (result.isEmpty) return;

      final selected = result.single;
      final bytes = await selected.readAsBytes();
      if (bytes.isEmpty) {
        _message('The selected artwork could not be read.', error: true);
        return;
      }

      setState(() => _busy = true);
      final documents = await getApplicationDocumentsDirectory();
      final artworkDirectory = Directory(p.join(documents.path, 'zing_music', 'artwork'));
      await artworkDirectory.create(recursive: true);
      final extension = p.extension(selected.name).replaceFirst('.', '').toLowerCase();
      final safeExtension = const ['jpg', 'jpeg', 'png', 'webp'].contains(extension) ? extension : 'jpg';
      final newPath = p.join(
        artworkDirectory.path,
        'artwork_${track['id']}_${DateTime.now().microsecondsSinceEpoch}.$safeExtension',
      );
      await File(newPath).writeAsBytes(bytes, flush: true);

      try {
        await DatabaseHelper.instance.updateImportedTrack(
          track['id'] as int,
          {'artwork_path': newPath},
        );
      } catch (_) {
        await File(newPath).delete().catchError((_) => File(newPath));
        rethrow;
      }

      await _deleteManagedFile(track['artwork_path']?.toString());
      await context.read<MusicController>().refreshImportedSongs();
      _reload();
      _message('Album artwork updated.');
    } catch (error) {
      _message('Could not update artwork: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteTrack(Map<String, dynamic> track) async {
    if (!await DatabaseHelper.instance.canManageImportedTrack(track['id'] as int)) {
      _message('You do not have permission to delete this song.', error: true);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete imported song?'),
        content: Text('“${track['title']}” will be removed from your imported music collection. This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      setState(() => _busy = true);
      final id = track['id'] as int;
      await DatabaseHelper.instance.deleteImportedTrack(id);
      await _deleteManagedFile(track['audio_path']?.toString());
      await _deleteManagedFile(track['artwork_path']?.toString());
      await context.read<MusicController>().removeImportedSong(id);
      _reload();
      _message('Song deleted from your collection.');
    } catch (error) {
      _message('Could not delete song: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteManagedFile(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    try {
      final documents = await getApplicationDocumentsDirectory();
      final managedRoot = p.normalize(p.join(documents.path, 'zing_music'));
      final normalizedPath = p.normalize(path);
      if (!p.isWithin(managedRoot, normalizedPath)) return;
      if (await DatabaseHelper.instance.isImportedFileReferenced(normalizedPath)) return;
      final file = File(normalizedPath);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // File cleanup is best effort. Do not undo a successful database edit.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Music'),
        actions: [
          IconButton(
            tooltip: 'Refresh collection',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _tracksFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Could not load music: ${snapshot.error}'));
              }
              final tracks = snapshot.data ?? const <Map<String, dynamic>>[];
              if (tracks.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.library_music_outlined, size: 58, color: colors.primary),
                        const SizedBox(height: 14),
                        Text('No imported songs yet', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 7),
                        Text(
                          'Songs imported through Add Music will appear here. Built-in songs are managed by the app and are not editable on this page.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface.withValues(alpha: 0.65)),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                itemCount: tracks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final track = tracks[index];
                  final artworkPath = track['artwork_path']?.toString() ?? '';
                  final canManage = track['can_manage'] == 1 || track['can_manage'] == true;
                  final isShared = track['visibility']?.toString() == 'shared';
                  final isUploader = track['is_owned_by_active_profile'] == 1 ||
                      track['is_owned_by_active_profile'] == true;
                  final ownerName = track['owner_display_name']?.toString() ?? 'Another profile';
                  final scopeLabel = isShared
                      ? (isUploader ? 'Shared Music • Your upload' : 'Shared Music • Uploaded by $ownerName')
                      : 'My Music • Personal upload';
                  return Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.onSurface.withValues(alpha: 0.07)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: artworkPath.isNotEmpty && File(artworkPath).existsSync()
                            ? Image.file(File(artworkPath), width: 54, height: 54, fit: BoxFit.cover)
                            : Container(
                                width: 54,
                                height: 54,
                                color: colors.primary.withValues(alpha: 0.14),
                                child: Icon(Icons.music_note_rounded, color: colors.primary),
                              ),
                      ),
                      title: Text('${track['title'] ?? 'Unknown title'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        '${track['artist'] ?? 'Unknown artist'}  •  ${_durationLabel(track['duration_ms'])}\n${track['album'] ?? 'No album'}  •  $scopeLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                      trailing: canManage
                          ? PopupMenuButton<String>(
                              enabled: !_busy,
                              onSelected: (action) {
                                if (action == 'edit') _editTrack(track);
                                if (action == 'artwork') _changeArtwork(track);
                                if (action == 'delete') _deleteTrack(track);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('Edit details'))),
                                PopupMenuItem(value: 'artwork', child: ListTile(leading: Icon(Icons.image_rounded), title: Text('Change artwork'))),
                                PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline_rounded), title: Text('Delete song'))),
                              ],
                            )
                          : Tooltip(
                              message: 'Only the uploader, Owner or Admin can manage this shared song.',
                              child: Icon(Icons.lock_outline_rounded, color: colors.onSurface.withValues(alpha: 0.45)),
                            ),
                    ),
                  );
                },
              );
            },
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.18),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}
