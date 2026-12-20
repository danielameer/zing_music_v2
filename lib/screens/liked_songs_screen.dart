import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';
import 'song_screen.dart';

class LikedSongsScreen extends StatefulWidget {
  const LikedSongsScreen({super.key});

  @override
  State<LikedSongsScreen> createState() => _LikedSongsScreenState();
}

class _LikedSongsScreenState extends State<LikedSongsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    if (mounted) setState(() => _query = _searchController.text.trim().toLowerCase());
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _playSong(BuildContext context, SongInfo song) async {
    final controller = context.read<MusicController>();
    await controller.playCollection(controller.likedSongs, startSong: song);
    if (!context.mounted) return;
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
  }

  Future<void> _shuffleAll(BuildContext context, List<SongInfo> songs) async {
    if (songs.isEmpty) return;
    final controller = context.read<MusicController>();
    await controller.playCollection(songs, shuffle: true);
    final firstSong = controller.currentSong;
    if (firstSong == null || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SongScreen(
          title: firstSong.title,
          artist: firstSong.artist,
          selectedSong: firstSong,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liked Songs'),
      ),
      body: Consumer<MusicController>(
        builder: (context, controller, _) {
          final allLiked = controller.likedSongs;
          final visibleSongs = allLiked.where((song) {
            if (_query.isEmpty) return true;
            return song.title.toLowerCase().contains(_query) ||
                song.artist.toLowerCase().contains(_query) ||
                song.album.toLowerCase().contains(_query) ||
                song.genre.toLowerCase().contains(_query);
          }).toList();

          if (allLiked.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 94,
                      height: 94,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colors.primary.withValues(alpha: 0.85),
                            Colors.pinkAccent.withValues(alpha: 0.85),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: Colors.white,
                        size: 43,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Your Liked Songs',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap the heart on any song to save it here. Your collection is private to this profile.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colors.primary.withValues(alpha: 0.92),
                      const Color(0xFFEC4899),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.20),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'LIKED SONGS',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${allLiked.length} ${allLiked.length == 1 ? 'song' : 'songs'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF8B35C9),
                          ),
                          onPressed: () => _shuffleAll(context, allLiked),
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Shuffle play'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                          ),
                          onPressed: () async {
                            if (allLiked.isEmpty) return;
                            final first = allLiked.first;
                            await controller.playCollection(allLiked);
                            if (!context.mounted) return;
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SongScreen(
                                  title: first.title,
                                  artist: first.artist,
                                  selectedSong: first,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play all'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search liked songs, artists or albums',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: _searchController.clear,
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (visibleSongs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No matching songs found.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                )
              else
                ...visibleSongs.map(
                  (song) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: SongArtwork(
                          song: song,
                          width: 52,
                          height: 52,
                        ),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${song.artist} • ${song.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove from Liked Songs',
                        onPressed: () => controller.removeSongFromLiked(song.id),
                        icon: const Icon(
                          Icons.favorite_rounded,
                          color: Colors.pinkAccent,
                        ),
                      ),
                      onTap: () => _playSong(context, song),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
