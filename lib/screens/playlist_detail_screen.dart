import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';
import '../widgets/dynamic_playlist_artwork.dart';
import 'playlist_editor_screen.dart';
import 'song_screen.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final int playlistId;
  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  late Future<_PlaylistData?> _dataFuture;
  String _sortMode = 'Custom order';

  @override
  void initState() {
    super.initState();
    _dataFuture = _load();
  }

  Future<_PlaylistData?> _load() async {
    final db = DatabaseHelper.instance;
    final playlist = await db.getPlaylistById(widget.playlistId);
    if (playlist == null) return null;
    final rows = await db.getPlaylistSongKeys(widget.playlistId);
    return _PlaylistData(playlist, rows.map((row) => row['song_key'].toString()).toList());
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _dataFuture = _load();
      });
    }
  }

  List<SongInfo> _resolveSongs(List<String> keys, MusicController controller) {
    final lookup = {for (final song in controller.allSongs) song.id: song};
    return keys.map((key) => lookup[key]).whereType<SongInfo>().toList();
  }

  Future<void> _playSongs(List<SongInfo> songs, {bool? shuffle, SongInfo? start}) async {
    if (songs.isEmpty) return;
    final controller = context.read<MusicController>();
    await controller.playCollection(songs, shuffle: shuffle, startSong: start);
    final first = controller.currentSong;
    if (!mounted || first == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SongScreen(
      title: first.title,
      artist: first.artist,
      selectedSong: first,
    )));
  }

  Future<void> _openEditor(Map<String, dynamic> playlist) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PlaylistEditorScreen(playlist: playlist)));
    if (changed == true) _reload();
  }

  Future<void> _deletePlaylist(Map<String, dynamic> playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('“${playlist['name']}” will be deleted. The songs themselves will remain in your music library.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deletePlaylist(widget.playlistId);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _addSongs(List<SongInfo> existing) async {
    final addedKeys = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _AddSongsSheet(existingSongKeys: existing.map((song) => song.id).toSet()),
    );
    if (addedKeys == null || addedKeys.isEmpty) return;
    try {
      final added = await DatabaseHelper.instance.addSongsToPlaylist(widget.playlistId, addedKeys);
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added == 0 ? 'Those songs are already in this playlist.' : '$added song${added == 1 ? '' : 's'} added.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add songs: $error')));
    }
  }

  Future<void> _removeSong(SongInfo song) async {
    await DatabaseHelper.instance.removeSongFromPlaylist(widget.playlistId, song.id);
    _reload();
  }

  Future<void> _chooseSortMode() async {
    final options = ['Custom order', 'Recently added', 'Title (A–Z)', 'Artist (A–Z)', 'Duration (shortest)', 'Duration (longest)'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Sort playlist', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
          ...options.map((option) => ListTile(
            title: Text(option),
            trailing: option == _sortMode ? Icon(Icons.check_rounded, color: Theme.of(context).colorScheme.primary) : null,
            onTap: () => Navigator.pop(sheetContext, option),
          )),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (selected != null && mounted) setState(() => _sortMode = selected);
  }

  List<SongInfo> _sortSongs(List<SongInfo> songs) {
    final result = List<SongInfo>.from(songs);
    switch (_sortMode) {
      case 'Recently added':
        // The database's custom order is retained as the recent-add order.
        break;
      case 'Title (A–Z)':
        result.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case 'Artist (A–Z)':
        result.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case 'Duration (shortest)':
        result.sort((a, b) => a.duration.compareTo(b.duration));
        break;
      case 'Duration (longest)':
        result.sort((a, b) => b.duration.compareTo(a.duration));
        break;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlist'),
        actions: [
          FutureBuilder<_PlaylistData?>(
            future: _dataFuture,
            builder: (context, snapshot) {
              final playlist = snapshot.data?.playlist;
              if (playlist == null) return const SizedBox.shrink();
              return PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') _openEditor(playlist);
                  if (value == 'delete') _deletePlaylist(playlist);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_rounded), title: Text('Edit playlist'))),
                  PopupMenuItem(value: 'delete', child: ListTile(dense: true, leading: Icon(Icons.delete_outline_rounded), title: Text('Delete playlist'))),
                ],
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<_PlaylistData?>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data;
          if (data == null) return const Center(child: Text('This playlist is no longer available.'));
          return Consumer<MusicController>(builder: (context, controller, _) {
            final songs = _resolveSongs(data.songKeys, controller);
            final shownSongs = _sortSongs(songs);
            final coverPath = data.playlist['cover_path']?.toString() ?? '';
            final description = data.playlist['description']?.toString() ?? '';
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Center(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [BoxShadow(color: colors.primary.withValues(alpha: 0.20), blurRadius: 26, offset: const Offset(0, 10))],
                          ),
                          child: DynamicPlaylistArtwork(
                            seed: '${data.playlist['name']}:${songs.take(5).map((song) => song.artist).join('|')}',
                            imagePath: coverPath,
                            size: 210,
                            radius: 26,
                            animated: coverPath.isEmpty,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(data.playlist['name']?.toString() ?? 'Untitled playlist', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface.withValues(alpha: 0.65))),
                      ],
                      const SizedBox(height: 8),
                      Text('${songs.length} ${songs.length == 1 ? 'song' : 'songs'}', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.55))),
                      const SizedBox(height: 18),
                      Row(children: [
                        Expanded(child: FilledButton.icon(onPressed: songs.isEmpty ? null : () => _playSongs(songs), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Play all'))),
                        const SizedBox(width: 10),
                        IconButton.filledTonal(onPressed: songs.isEmpty ? null : () => _playSongs(songs, shuffle: true), icon: const Icon(Icons.shuffle_rounded), tooltip: 'Shuffle play'),
                        const SizedBox(width: 6),
                        IconButton.filledTonal(onPressed: () => _addSongs(songs), icon: const Icon(Icons.add_rounded), tooltip: 'Add songs'),
                      ]),
                      const SizedBox(height: 18),
                      Row(children: [
                        Text('Songs', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                        const Spacer(),
                        TextButton.icon(onPressed: _chooseSortMode, icon: const Icon(Icons.sort_rounded, size: 18), label: Text(_sortMode)),
                      ]),
                    ]),
                  ),
                ),
                if (shownSongs.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(30, 10, 30, 50),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.music_off_rounded, size: 48, color: colors.onSurface.withValues(alpha: 0.35)),
                        const SizedBox(height: 12),
                        Text('Your playlist is waiting', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text('Add songs from your music library to get started.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(onPressed: () => _addSongs(songs), icon: const Icon(Icons.add_rounded), label: const Text('Add songs')),
                      ]),
                    ),
                  )
                else if (_sortMode == 'Custom order')
                  SliverReorderableList(
                    itemCount: songs.length,
                    onReorder: (oldIndex, newIndex) async {
                      var target = newIndex;
                      if (target > oldIndex) target -= 1;
                      final reordered = List<SongInfo>.from(songs);
                      final item = reordered.removeAt(oldIndex);
                      reordered.insert(target, item);
                      setState(() {
                        _dataFuture = Future.value(
                          _PlaylistData(data.playlist, reordered.map((song) => song.id).toList()),
                        );
                      });
                      try {
                        await DatabaseHelper.instance.reorderPlaylistSongs(widget.playlistId, reordered.map((song) => song.id).toList());
                      } catch (error) {
                        _reload();
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not reorder songs: $error')));
                      }
                    },
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return _PlaylistSongTile(
                        key: ValueKey(song.id), song: song, index: index,
                        onTap: () => _playSongs(songs, start: song),
                        onRemove: () => _removeSong(song),
                      );
                    },
                  )
                else
                  SliverList.builder(
                    itemCount: shownSongs.length,
                    itemBuilder: (context, index) {
                      final song = shownSongs[index];
                      return _PlaylistSongTile(
                        key: ValueKey(song.id), song: song, index: index,
                        onTap: () => _playSongs(shownSongs, start: song),
                        onRemove: () => _removeSong(song),
                        showDragHandle: false,
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            );
          });
        },
      ),
    );
  }
}

class _PlaylistData {
  final Map<String, dynamic> playlist;
  final List<String> songKeys;
  const _PlaylistData(this.playlist, this.songKeys);
}

class _PlaylistSongTile extends StatelessWidget {
  final SongInfo song;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final bool showDragHandle;
  const _PlaylistSongTile({super.key, required this.song, required this.index, required this.onTap, required this.onRemove, this.showDragHandle = true});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Reorderable items can be lifted into an Overlay while dragging.
    // Give ListTile its own Material ancestor so it remains valid there too.
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
        leading: SizedBox(width: 48, height: 48, child: ClipRRect(borderRadius: BorderRadius.circular(9), child: SongArtwork(song: song))),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: onTap,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: 'Remove from playlist', onPressed: onRemove, icon: Icon(Icons.remove_circle_outline_rounded, color: colors.onSurface.withValues(alpha: 0.55))),
          if (showDragHandle) ReorderableDragStartListener(index: index, child: Icon(Icons.drag_handle_rounded, color: colors.onSurface.withValues(alpha: 0.55))),
        ]),
      ),
    );
  }
}

class _AddSongsSheet extends StatefulWidget {
  final Set<String> existingSongKeys;
  const _AddSongsSheet({required this.existingSongKeys});
  @override
  State<_AddSongsSheet> createState() => _AddSongsSheetState();
}

class _AddSongsSheetState extends State<_AddSongsSheet> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = {};
  String _query = '';
  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() => _query = _search.text.trim().toLowerCase()));
  }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MusicController>();
    final available = controller.allSongs.where((song) => !widget.existingSongKeys.contains(song.id)).where((song) =>
      _query.isEmpty || song.title.toLowerCase().contains(_query) || song.artist.toLowerCase().contains(_query) || song.album.toLowerCase().contains(_query)
    ).toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.82,
      child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 8), child: Row(children: [
          const Expanded(child: Text('Add songs', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
          Text('${_selected.length} selected', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: TextField(controller: _search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search your music')),
        ),
        Expanded(child: available.isEmpty
          ? const Center(child: Text('No more songs available to add.'))
          : ListView.builder(itemCount: available.length, itemBuilder: (context, index) {
              final song = available[index];
              final selected = _selected.contains(song.id);
              return CheckboxListTile(
                value: selected,
                onChanged: (value) => setState(() { if (value == true) { _selected.add(song.id); } else { _selected.remove(song.id); } }),
                secondary: SizedBox(width: 48, height: 48, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: SongArtwork(song: song))),
                title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                controlAffinity: ListTileControlAffinity.trailing,
              );
            }),
        ),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(16), child: SizedBox(width: double.infinity, height: 50, child: FilledButton(
          onPressed: _selected.isEmpty ? null : () => Navigator.pop(context, _selected.toList()),
          child: Text('Add ${_selected.length} ${_selected.length == 1 ? 'song' : 'songs'}'),
        )))),
      ]),
    );
  }
}
