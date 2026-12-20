import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';
import 'account_screen.dart';
import 'search_screen.dart';
import 'song_screen.dart';

/// Premium Home screen for Zing Music.
/// Uses the active ThemeData so Dark/Light mode and Accent Colour stay in sync.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _playSong(BuildContext context, SongInfo song) {
    Provider.of<MusicController>(context, listen: false).playSong(song);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SongScreen(title: song.title, artist: song.artist, selectedSong: song),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allSongs = context.watch<MusicController>().allSongs;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;
    final foreground = colors.onSurface;
    final secondary = foreground.withValues(alpha: 0.62);
    final surface = colors.surface;
    final featuredSong = allSongs.first;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: TextStyle(
                              color: secondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Good music, good mood.',
                            style: TextStyle(
                              color: foreground,
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _Pressable(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AccountScreen(),
                        ),
                      ),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [accent, accent.withValues(alpha: 0.55)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.person_rounded,
                          color: ThemeData.estimateBrightnessForColor(accent) ==
                                  Brightness.dark
                              ? Colors.white
                              : Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _Pressable(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: foreground.withValues(alpha: 0.07),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: accent, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'What do you want to listen to?',
                          style: TextStyle(color: secondary, fontSize: 13),
                        ),
                      ),
                      Icon(Icons.graphic_eq_rounded, color: secondary, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                child: _FeaturedCard(
                  song: featuredSong,
                  accent: accent,
                  foreground: foreground,
                  secondary: secondary,
                  onTap: () => _playSong(context, featuredSong),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _SectionHeading(
                title: 'Explore your music',
                subtitle: 'A collection ready for your next listen',
                foreground: foreground,
                secondary: secondary,
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 148,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: allSongs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final song = allSongs[index];
                    return _ArtworkCard(
                      song: song,
                      accent: accent,
                      foreground: foreground,
                      onTap: () => _playSong(context, song),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _SectionHeading(
                title: 'Your tracks',
                subtitle: 'Choose a song and start listening',
                foreground: foreground,
                secondary: secondary,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final song = allSongs[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SongRow(
                        song: song,
                        accent: accent,
                        foreground: foreground,
                        secondary: secondary,
                        surface: surface,
                        onTap: () => _playSong(context, song),
                      ),
                    );
                  },
                  childCount: allSongs.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Consumer<MusicController>(
                builder: (context, controller, _) {
                  final song = controller.currentSong;
                  if (song == null) return const SizedBox(height: 8);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                    child: _HomeNowPlayingCard(
                      song: song,
                      isPlaying: controller.isPlaying,
                      accent: accent,
                      foreground: foreground,
                      secondary: secondary,
                      surface: surface,
                      onPlayPause: controller.playPause,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'GOOD MORNING';
    if (hour < 18) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }
}

class _FeaturedCard extends StatelessWidget {
  final SongInfo song;
  final Color accent;
  final Color foreground;
  final Color secondary;
  final VoidCallback onTap;

  const _FeaturedCard({
    required this.song,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: onTap,
      child: Container(
        height: 188,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: 0.92),
              const Color(0xFF39205A),
              const Color(0xFF191522),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Text(
                      'FEATURED TRACK',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'A sound for\nyour moment.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${song.title}  •  ${song.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, size: 17, color: Colors.black),
                        SizedBox(width: 4),
                        Text(
                          'Listen now',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Hero(
              tag: 'home-featured-${song.id}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SongArtwork(song: song, width: 112, height: 145),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color foreground;
  final Color secondary;

  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.foreground,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: foreground,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(color: secondary, fontSize: 11)),
        ],
      ),
    );
  }
}

class _ArtworkCard extends StatelessWidget {
  final SongInfo song;
  final Color accent;
  final Color foreground;
  final VoidCallback onTap;

  const _ArtworkCard({
    required this.song,
    required this.accent,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 104,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SongArtwork(song: song, width: 104, height: 104),
            ),
            const SizedBox(height: 8),
            Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground.withValues(alpha: 0.58),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  final SongInfo song;
  final Color accent;
  final Color foreground;
  final Color secondary;
  final Color surface;
  final VoidCallback onTap;

  const _SongRow({
    required this.song,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.surface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: foreground.withValues(alpha: 0.055)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SongArtwork(song: song, width: 52, height: 52),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: secondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(song.formattedDuration, style: TextStyle(color: secondary, fontSize: 10)),
            const SizedBox(width: 5),
            Icon(Icons.play_circle_fill_rounded, color: accent, size: 27),
          ],
        ),
      ),
    );
  }
}

class _HomeNowPlayingCard extends StatelessWidget {
  final SongInfo song;
  final bool isPlaying;
  final Color accent;
  final Color foreground;
  final Color secondary;
  final Color surface;
  final VoidCallback onPlayPause;

  const _HomeNowPlayingCard({
    required this.song,
    required this.isPlaying,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.surface,
    required this.onPlayPause,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.34)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SongArtwork(song: song, width: 44, height: 44),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NOW PLAYING', style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                const SizedBox(height: 3),
                Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: foreground, fontWeight: FontWeight.w700, fontSize: 12)),
                Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: secondary, fontSize: 10)),
              ],
            ),
          ),
          IconButton(
            tooltip: isPlaying ? 'Pause' : 'Play',
            onPressed: onPlayPause,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                key: ValueKey<bool>(isPlaying),
                color: accent,
                size: 29,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _Pressable({required this.child, required this.onTap});

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
