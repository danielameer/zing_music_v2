import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/press_scale.dart';
import '../widgets/dynamic_playlist_artwork.dart';
import '../widgets/song_artwork.dart';
import 'add_music_screen.dart';
import 'manage_music_screen.dart';
import 'liked_songs_screen.dart';
import 'playlist_detail_screen.dart';
import 'playlist_editor_screen.dart';
import 'song_screen.dart';
import 'smart_playlist_screen.dart';

class _SmartPlaylistItem {
  final String type;
  final String title;
  final String subtitle;

  const _SmartPlaylistItem(this.type, this.title, this.subtitle);
}

const List<_SmartPlaylistItem> _smartPlaylistItems = [
  _SmartPlaylistItem('recently_played', 'Recently Played', 'Your recent tracks'),
  _SmartPlaylistItem('on_repeat', 'On Repeat', 'Most played'),
  _SmartPlaylistItem('fresh_finds', 'Fresh Finds', 'Not played yet'),
  _SmartPlaylistItem('your_mix', 'Your Mix', 'Based on your taste'),
];

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _selectedTab = 0;
  final TextEditingController _searchController = TextEditingController();
  String _selectedGenre = 'All genres';
  String _sortMode = 'Recently added';
  late Future<List<Map<String, dynamic>>> _recentlyPlayedFuture;
  late Future<List<Map<String, dynamic>>> _playlistsFuture;
  MusicController? _musicController;

  static const List<String> _sortOptions = [
    'Recently added',
    'Title (A–Z)',
    'Artist (A–Z)',
    'Album (A–Z)',
    'Duration (shortest)',
    'Duration (longest)',
  ];

  @override
  void initState() {
    super.initState();
    _recentlyPlayedFuture = DatabaseHelper.instance.getRecentlyPlayed();
    _playlistsFuture = DatabaseHelper.instance.getPlaylists();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<MusicController>();
    if (!identical(controller, _musicController)) {
      _musicController?.removeListener(_onMusicControllerChanged);
      _musicController = controller;
      _musicController!.addListener(_onMusicControllerChanged);
    }
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  void _onMusicControllerChanged() {
    if (!mounted) return;
    setState(() {
      _recentlyPlayedFuture = DatabaseHelper.instance.getRecentlyPlayed();
      _playlistsFuture = DatabaseHelper.instance.getPlaylists();
    });
  }

  @override
  void dispose() {
    _musicController?.removeListener(_onMusicControllerChanged);
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  List<SongInfo> _allSongs(MusicController controller) => [
        ...controller.importedSongs,
        ...songs6,
      ];

  Future<void> _playSong(SongInfo song) async {
    final controller = context.read<MusicController>();
    await controller.playSong(song);
    if (!mounted) return;

    setState(() {
      _recentlyPlayedFuture = DatabaseHelper.instance.getRecentlyPlayed();
    });

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SongScreen(
          title: song.title,
          artist: song.artist,
          selectedSong: song,
        ),
      ),
    );

    if (mounted) {
      setState(() {
        _recentlyPlayedFuture = DatabaseHelper.instance.getRecentlyPlayed();
      });
    }
  }

  List<SongInfo> _filterAndSort(List<SongInfo> songs) {
    final query = _searchController.text.trim().toLowerCase();
    var result = songs.where((song) {
      final matchesQuery = query.isEmpty ||
          song.title.toLowerCase().contains(query) ||
          song.artist.toLowerCase().contains(query) ||
          song.album.toLowerCase().contains(query) ||
          song.genre.toLowerCase().contains(query);

      final genre = song.genre.trim().isEmpty ? 'Unspecified' : song.genre.trim();
      final matchesGenre = _selectedGenre == 'All genres' ||
          genre.toLowerCase() == _selectedGenre.toLowerCase();
      return matchesQuery && matchesGenre;
    }).toList();

    switch (_sortMode) {
      case 'Title (A–Z)':
        result.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case 'Artist (A–Z)':
        result.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case 'Album (A–Z)':
        result.sort((a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()));
        break;
      case 'Duration (shortest)':
        result.sort((a, b) => a.duration.compareTo(b.duration));
        break;
      case 'Duration (longest)':
        result.sort((a, b) => b.duration.compareTo(a.duration));
        break;
      case 'Recently added':
      default:
        // Imported tracks arrive from SQLite in newest-first order. Built-in
        // catalogue tracks follow them because they have no imported date.
        break;
    }
    return result;
  }

  List<String> _genres(List<SongInfo> songs) {
    final values = songs
        .map((song) => song.genre.trim().isEmpty ? 'Unspecified' : song.genre.trim())
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ['All genres', ...values];
  }

  Map<String, List<SongInfo>> _groupAlbums(List<SongInfo> songs) {
    final groups = <String, List<SongInfo>>{};
    for (final song in songs) {
      final album = song.album.trim();
      if (album.isEmpty) continue;
      final key = '${album.toLowerCase()}::${song.artist.toLowerCase()}';
      groups.putIfAbsent(key, () => <SongInfo>[]).add(song);
    }
    return groups;
  }

  Map<String, List<SongInfo>> _groupArtists(List<SongInfo> songs) {
    final groups = <String, List<SongInfo>>{};
    for (final song in songs) {
      final artist = song.artist.trim();
      if (artist.isEmpty) continue;
      groups.putIfAbsent(artist, () => <SongInfo>[]).add(song);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = context.watch<MusicController>();
    final allSongs = _allSongs(controller);
    final filteredSongs = _filterAndSort(allSongs);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Text(
          'Your Library',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Manage imported music',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ManageMusicScreen()),
              );
              if (mounted) {
                await controller.refreshImportedSongs();
                setState(() {
                  _recentlyPlayedFuture = DatabaseHelper.instance.getRecentlyPlayed();
                });
              }
            },
          ),
          IconButton(
            tooltip: 'Add music',
            icon: const Icon(Icons.add_rounded, size: 29),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddMusicScreen()),
              );
              if (mounted) {
                await controller.refreshImportedSongs();
                setState(() {});
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.onSurface.withValues(alpha: 0.07)),
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Find songs, artists, albums or genres',
                  prefixIcon: Icon(Icons.search_rounded, color: colors.primary),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: _searchController.clear,
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _CategoryTab(title: 'Songs', selected: _selectedTab == 0, onTap: () => setState(() => _selectedTab = 0)),
                _CategoryTab(title: 'Albums', selected: _selectedTab == 1, onTap: () => setState(() => _selectedTab = 1)),
                _CategoryTab(title: 'Playlists', selected: _selectedTab == 2, onTap: () => setState(() => _selectedTab = 2)),
                _CategoryTab(title: 'Artists', selected: _selectedTab == 3, onTap: () => setState(() => _selectedTab = 3)),
              ],
            ),
          ),
          Divider(height: 1, color: colors.onSurface.withValues(alpha: 0.10)),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final offset = Tween<Offset>(
                  begin: const Offset(0, 0.025),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: offset, child: child),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<int>(_selectedTab),
                child: _buildTabContent(
                  context,
                  allSongs,
                  filteredSongs,
                  controller.importedSongs,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context,
    List<SongInfo> allSongs,
    List<SongInfo> filteredSongs,
    List<SongInfo> importedSongs,
  ) {
    switch (_selectedTab) {
      case 0:
        return _buildSongsTab(context, allSongs, filteredSongs, importedSongs);
      case 1:
        return _buildAlbumsTab(context, filteredSongs);
      case 2:
        return _buildPlaylistsTab(context);
      case 3:
        return _buildArtistsTab(context, filteredSongs);
      default:
        return _buildSongsTab(context, allSongs, filteredSongs, importedSongs);
    }
  }

  Widget _buildSongsTab(
    BuildContext context,
    List<SongInfo> allSongs,
    List<SongInfo> filteredSongs,
    List<SongInfo> importedSongs,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final genres = _genres(allSongs);

    return SingleChildScrollView(
      key: const PageStorageKey<String>('library-songs-tab'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeading(title: 'Recently Played', trailing: 'Your listening history'),
          const SizedBox(height: 12),
          _buildRecentlyPlayed(context, allSongs),
          const SizedBox(height: 24),
          _SectionHeading(
            title: importedSongs.isEmpty ? 'Your Music' : 'Recently Added',
            trailing: '${allSongs.length} tracks',
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 146,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: (importedSongs.isNotEmpty ? importedSongs : allSongs).take(8).length,
              separatorBuilder: (_, __) => const SizedBox(width: 13),
              itemBuilder: (context, index) {
                final displaySongs = importedSongs.isNotEmpty ? importedSongs : allSongs;
                final song = displaySongs[index];
                return _RecentSongCard(song: song, onTap: () => _playSong(song));
              },
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _SectionHeading(
                  title: 'All Songs',
                  trailing: '${filteredSongs.length} found',
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Sort songs',
                initialValue: _sortMode,
                onSelected: (value) => setState(() => _sortMode = value),
                itemBuilder: (context) => _sortOptions
                    .map((value) => PopupMenuItem(value: value, child: Text(value)))
                    .toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort_rounded, size: 17, color: colors.primary),
                      const SizedBox(width: 5),
                      Text('Sort', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: genres.map((genre) {
                final selected = _selectedGenre == genre;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(genre),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedGenre = genre),
                    selectedColor: colors.primary.withValues(alpha: 0.20),
                    labelStyle: TextStyle(
                      color: selected ? colors.primary : colors.onSurface.withValues(alpha: 0.72),
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    ),
                    side: BorderSide(
                      color: selected ? colors.primary.withValues(alpha: 0.55) : colors.onSurface.withValues(alpha: 0.10),
                    ),
                    backgroundColor: colors.surface,
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (filteredSongs.isEmpty)
            _EmptyLibraryState(
              icon: Icons.search_off_rounded,
              title: 'No matching songs',
              message: 'Try another search term or choose a different genre.',
            )
          else
            ...filteredSongs.map(
              (song) => _LibrarySongTile(
                song: song,
                onTap: () => _playSong(song),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentlyPlayed(BuildContext context, List<SongInfo> allSongs) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final songsById = {for (final song in allSongs) song.id: song};

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _recentlyPlayedFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const SizedBox(height: 4);
        }
        final recentSongs = (snapshot.data ?? const <Map<String, dynamic>>[])
            .map((row) => songsById[row['song_key']?.toString()])
            .whereType<SongInfo>()
            .toList();

        if (recentSongs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                Icon(Icons.history_rounded, color: colors.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Songs you play will appear here.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface.withValues(alpha: 0.62),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recentSongs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final song = recentSongs[index];
              return InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () => _playSong(song),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: SongArtwork(song: song, width: 58, height: 58),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
                          ],
                        ),
                      ),
                      Icon(Icons.play_circle_fill_rounded, color: colors.primary, size: 24),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildAlbumsTab(BuildContext context, List<SongInfo> songs) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final albums = _groupAlbums(songs).entries.toList()
      ..sort((a, b) => a.value.first.album.toLowerCase().compareTo(b.value.first.album.toLowerCase()));

    if (albums.isEmpty) {
      return const _EmptyLibraryState(
        icon: Icons.album_outlined,
        title: 'No albums found',
        message: 'Albums will appear when your music includes album information.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 4 : constraints.maxWidth >= 560 ? 3 : 2;
        return GridView.builder(
          key: const PageStorageKey<String>('library-albums-tab'),
          padding: const EdgeInsets.all(18),
          itemCount: albums.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 15,
            mainAxisSpacing: 17,
            childAspectRatio: 0.78,
          ),
          itemBuilder: (context, index) {
            final entry = albums[index];
            final albumSongs = entry.value;
            final first = albumSongs.first;
            return PressScale(
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => _showSongsSheet(context, first.album, '${first.artist} • ${albumSongs.length} tracks', albumSongs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            SongArtwork(song: first, width: double.infinity),
                            Positioned(
                              right: 9,
                              bottom: 9,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.68),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text('${albumSongs.length} tracks',
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(first.album, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(first.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildArtistsTab(BuildContext context, List<SongInfo> songs) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final artists = _groupArtists(songs).entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

    if (artists.isEmpty) {
      return const _EmptyLibraryState(
        icon: Icons.person_outline_rounded,
        title: 'No artists found',
        message: 'Artists will appear when songs are available in your library.',
      );
    }

    return ListView.separated(
      key: const PageStorageKey<String>('library-artists-tab'),
      padding: const EdgeInsets.all(18),
      itemCount: artists.length,
      separatorBuilder: (_, __) => const SizedBox(height: 9),
      itemBuilder: (context, index) {
        final entry = artists[index];
        final artistSongs = entry.value;
        final first = artistSongs.first;
        return PressScale(
          pressedScale: 0.985,
          child: Material(
            color: colors.surface,
            borderRadius: BorderRadius.circular(15),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              leading: ClipOval(child: SongArtwork(song: first, width: 52, height: 52)),
              title: Text(entry.key, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              subtitle: Text('${artistSongs.length} ${artistSongs.length == 1 ? 'song' : 'songs'}',
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
              trailing: Icon(Icons.chevron_right_rounded, color: colors.primary),
              onTap: () => _showSongsSheet(context, entry.key, '${artistSongs.length} tracks', artistSongs),
            ),
          ),
        );
      },
    );
  }

  Future<void> _createPlaylist() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PlaylistEditorScreen()),
    );
    if (created == true && mounted) {
      setState(() => _playlistsFuture = DatabaseHelper.instance.getPlaylists());
    }
  }

  Future<void> _openPlaylist(int playlistId) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlistId: playlistId)),
    );
    if (changed == true && mounted) {
      setState(() => _playlistsFuture = DatabaseHelper.instance.getPlaylists());
    }
  }

  Widget _buildPlaylistsTab(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final likedCount = context.watch<MusicController>().likedSongs.length;

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _playlistsFuture,
      builder: (context, snapshot) {
        final playlists = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Made for you',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 5),
            Text(
              'Smart playlists that update from this profile’s listening activity.',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.60)),
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 155,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _smartPlaylistItems.length,
                separatorBuilder: (_, __) => const SizedBox(width: 11),
                itemBuilder: (context, index) {
                  final item = _smartPlaylistItems[index];
                  return SizedBox(
                    width: 158,
                    child: Material(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SmartPlaylistScreen(type: item.type),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DynamicPlaylistArtwork(
                                seed: item.type,
                                size: 72,
                                radius: 13,
                              ),
                              const Spacer(),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
            Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const LikedSongsScreen()));
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [colors.primary, const Color(0xFFEC4899)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Liked Songs', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text('$likedCount ${likedCount == 1 ? 'song' : 'songs'} • Your personal collection', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.62))),
                    ])),
                    Icon(Icons.chevron_right_rounded, color: colors.primary),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: Text('Your playlists', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
              FilledButton.tonalIcon(onPressed: _createPlaylist, icon: const Icon(Icons.add_rounded), label: const Text('Create')),
            ]),
            const SizedBox(height: 12),
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (playlists.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
                decoration: BoxDecoration(color: colors.surface.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(18), border: Border.all(color: colors.onSurface.withValues(alpha: 0.07))),
                child: Column(children: [
                  Icon(Icons.queue_music_rounded, color: colors.primary, size: 42),
                  const SizedBox(height: 10),
                  Text('Create your first playlist', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text('Collect songs for every mood, moment and memory.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.62))),
                  const SizedBox(height: 14),
                  FilledButton.icon(onPressed: _createPlaylist, icon: const Icon(Icons.add_rounded), label: const Text('New playlist')),
                ]),
              )
            else
              ...playlists.map((playlist) {
                final coverPath = playlist['cover_path']?.toString() ?? '';
                final playlistName = playlist['name']?.toString() ?? 'Untitled playlist';
                final playlistId = playlist['id'] as int;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: colors.surface.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openPlaylist(playlistId),
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: Row(children: [
                          DynamicPlaylistArtwork(
                            seed: '$playlistName:${playlist['description'] ?? ''}',
                            imagePath: coverPath,
                            size: 58,
                            radius: 11,
                          ),
                          const SizedBox(width: 13),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(playlistName, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text((playlist['description']?.toString().isNotEmpty ?? false) ? playlist['description'].toString() : 'Playlist', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
                          ])),
                          Icon(Icons.chevron_right_rounded, color: colors.onSurface.withValues(alpha: 0.55)),
                        ]),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  void _showSongsSheet(BuildContext context, String title, String subtitle, List<SongInfo> songs) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => _AlbumArtistSheet(
        title: title,
        subtitle: subtitle,
        songs: songs,
        onPlay: (song) {
          Navigator.pop(sheetContext);
          _playSong(song);
        },
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String? trailing;
  const _SectionHeading({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Expanded(child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
        if (trailing != null)
          Text(trailing!, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.48))),
      ],
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryTab({required this.title, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Expanded(
      child: PressScale(
        pressedScale: 0.96,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Column(
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    color: selected ? colors.primary : colors.onSurface.withValues(alpha: 0.60),
                    fontSize: selected ? 13 : 12,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                  ),
                  child: Text(title),
                ),
                const SizedBox(height: 7),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 3,
                  width: selected ? 30 : 8,
                  decoration: BoxDecoration(
                    color: selected ? colors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: selected
                        ? [BoxShadow(color: colors.primary.withValues(alpha: 0.34), blurRadius: 8)]
                        : const [],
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

class _RecentSongCard extends StatelessWidget {
  final SongInfo song;
  final VoidCallback onTap;
  const _RecentSongCard({required this.song, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PressScale(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          width: 104,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SongArtwork(song: song, width: 104, height: 99),
                ),
              ),
              const SizedBox(height: 6),
              Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text(song.isImported ? 'Imported' : 'Built-in', maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(color: colors.primary, fontSize: 9)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibrarySongTile extends StatelessWidget {
  final SongInfo song;
  final VoidCallback onTap;
  const _LibrarySongTile({required this.song, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: PressScale(
        pressedScale: 0.985,
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SongArtwork(song: song, width: 52, height: 52),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text('${song.artist}${song.album.trim().isNotEmpty ? ' • ${song.album}' : ''}',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
                        const SizedBox(height: 5),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(song.isImported ? 'IMPORTED' : 'BUILT-IN',
                                style: TextStyle(color: colors.primary, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(song.formattedDuration,
                      style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.48))),
                  const SizedBox(width: 7),
                  Icon(Icons.play_circle_fill_rounded, color: colors.primary, size: 26),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const _EmptyLibraryState({required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: colors.primary),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.62))),
          ],
        ),
      ),
    );
  }
}

class _AlbumArtistSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<SongInfo> songs;
  final ValueChanged<SongInfo> onPlay;
  const _AlbumArtistSheet({required this.title, required this.subtitle, required this.songs, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.78),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58))),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: songs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 5),
                  itemBuilder: (context, index) {
                    final song = songs[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: SongArtwork(song: song, width: 44, height: 44)),
                      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Icon(Icons.play_arrow_rounded, color: colors.primary),
                      onTap: () => onPlay(song),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
