import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/dynamic_playlist_artwork.dart';
import '../widgets/song_artwork.dart';
import 'song_screen.dart';

class SmartPlaylistScreen extends StatefulWidget {
  final String type;

  const SmartPlaylistScreen({super.key, required this.type});

  @override
  State<SmartPlaylistScreen> createState() => _SmartPlaylistScreenState();
}

class _SmartPlaylistScreenState extends State<SmartPlaylistScreen> {
  Future<List<SongInfo>>? _songsFuture;

  String get _title {
    switch (widget.type) {
      case 'recently_played':
        return 'Recently Played';
      case 'on_repeat':
        return 'On Repeat';
      case 'fresh_finds':
        return 'Fresh Finds';
      case 'your_mix':
        return 'Your Mix';
      default:
        return 'Smart Playlist';
    }
  }

  String get _description {
    switch (widget.type) {
      case 'recently_played':
        return 'The songs you listened to most recently.';
      case 'on_repeat':
        return 'Your most-played tracks, ranked by listening history.';
      case 'fresh_finds':
        return 'Tracks you have not played yet, ready to discover.';
      case 'your_mix':
        return 'A local mix based on your favourites and listening patterns.';
      default:
        return 'A playlist that updates from your music activity.';
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case 'recently_played':
        return Icons.history_rounded;
      case 'on_repeat':
        return Icons.repeat_rounded;
      case 'fresh_finds':
        return Icons.auto_awesome_rounded;
      case 'your_mix':
        return Icons.bubble_chart_rounded;
      default:
        return Icons.queue_music_rounded;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _songsFuture ??= _loadSongs(context.read<MusicController>());
  }

  Future<List<SongInfo>> _loadSongs(MusicController controller) async {
    final allSongs = List<SongInfo>.from(controller.allSongs);
    final byKey = {for (final song in allSongs) song.id: song};
    final history = await DatabaseHelper.instance.getRecentlyPlayed(limit: 100);
    final historyKeys = history
        .map((row) => row['song_key']?.toString() ?? '')
        .where((key) => key.isNotEmpty && byKey.containsKey(key))
        .toList();
    final playCounts = <String, int>{
      for (final row in history)
        row['song_key'].toString(): (row['play_count'] as num?)?.toInt() ?? 0,
    };

    switch (widget.type) {
      case 'recently_played':
        return historyKeys.map((key) => byKey[key]!).toList();

      case 'on_repeat':
        final rows = List<Map<String, dynamic>>.from(history)
          ..sort((a, b) {
            final countA = (a['play_count'] as num?)?.toInt() ?? 0;
            final countB = (b['play_count'] as num?)?.toInt() ?? 0;
            final byCount = countB.compareTo(countA);
            if (byCount != 0) return byCount;
            return (b['last_played']?.toString() ?? '')
                .compareTo(a['last_played']?.toString() ?? '');
          });
        return rows
            .map((row) => byKey[row['song_key']?.toString()])
            .whereType<SongInfo>()
            .toList();

      case 'fresh_finds':
        final playedKeys = history.map((row) => row['song_key'].toString()).toSet();
        final fresh = allSongs.where((song) => !playedKeys.contains(song.id)).toList();
        fresh.sort((a, b) {
          if (a.isImported != b.isImported) return a.isImported ? -1 : 1;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
        if (fresh.isNotEmpty) return fresh;
        // Once every track has been played, surface the least-played tracks.
        final leastPlayed = List<SongInfo>.from(allSongs)
          ..sort((a, b) => (playCounts[a.id] ?? 0).compareTo(playCounts[b.id] ?? 0));
        return leastPlayed;

      case 'your_mix':
        final liked = controller.likedSongs;
        final seeds = liked.isNotEmpty
            ? liked
            : historyKeys.take(8).map((key) => byKey[key]!).toList();
        if (seeds.isEmpty) return allSongs;

        final seedIds = seeds.map((song) => song.id).toSet();
        int score(SongInfo candidate) {
          var total = 0;
          for (final seed in seeds) {
            if (candidate.artist.trim().isNotEmpty &&
                candidate.artist.toLowerCase() == seed.artist.toLowerCase()) {
              total += 5;
            }
            if (candidate.album.trim().isNotEmpty &&
                candidate.album.toLowerCase() == seed.album.toLowerCase()) {
              total += 3;
            }
            if (candidate.genre.trim().isNotEmpty &&
                candidate.genre.toLowerCase() == seed.genre.toLowerCase()) {
              total += 2;
            }
          }
          total += (playCounts[candidate.id] ?? 0).clamp(0, 5).toInt();
          return total;
        }

        final recommendations = allSongs
            .where((song) => !seedIds.contains(song.id))
            .toList()
          ..sort((a, b) {
            final byScore = score(b).compareTo(score(a));
            if (byScore != 0) return byScore;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
        return recommendations.isNotEmpty ? recommendations : seeds;

      default:
        return allSongs;
    }
  }

  Future<void> _playSongs(List<SongInfo> songs, {bool? shuffle}) async {
    if (songs.isEmpty) return;
    final controller = context.read<MusicController>();
    await controller.playCollection(songs, shuffle: shuffle);
    final first = controller.currentSong;
    if (!mounted || first == null) return;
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
  }

  Future<void> _playOne(List<SongInfo> songs, SongInfo song) async {
    final controller = context.read<MusicController>();
    await controller.playCollection(songs, startSong: song);
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: FutureBuilder<List<SongInfo>>(
        future: _songsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Could not load this smart playlist: ${snapshot.error}'));
          }
          final songs = snapshot.data ?? const <SongInfo>[];
          if (songs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon, size: 54, color: colors.primary),
                    const SizedBox(height: 14),
                    Text('Nothing here yet', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 7),
                    Text(
                      widget.type == 'recently_played' || widget.type == 'on_repeat'
                          ? 'Play some music and this playlist will build automatically.'
                          : 'Add music or listen to a few tracks to build this mix.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface.withValues(alpha: 0.62)),
                    ),
                  ],
                ),
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: DynamicPlaylistArtwork(
                          seed: '${widget.type}:$_title:${songs.take(5).map((song) => song.artist).join('|')}',
                          size: 220,
                          radius: 26,
                          animated: true,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(_title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      Text(_description, style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface.withValues(alpha: 0.65))),
                      const SizedBox(height: 8),
                      Text('${songs.length} ${songs.length == 1 ? 'song' : 'songs'} • Updates from this profile', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.55))),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(child: FilledButton.icon(onPressed: () => _playSongs(songs), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Play all'))),
                          const SizedBox(width: 10),
                          IconButton.filledTonal(onPressed: () => _playSongs(songs, shuffle: true), icon: const Icon(Icons.shuffle_rounded), tooltip: 'Shuffle play'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, index) {
                  final song = songs[index];
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: SongArtwork(song: song, width: 48, height: 48),
                    ),
                    title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(song.formattedDuration, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.55))),
                    onTap: () => _playOne(songs, song),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          );
        },
      ),
    );
  }
}
