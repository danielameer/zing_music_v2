import 'package:flutter/material.dart';
import 'song_screen.dart';

class GenreScreen extends StatelessWidget {
  final String title;
  const GenreScreen({super.key, this.title = 'Explore Genres'});

  final List<Map<String, dynamic>> genres = const [
    {'name': 'Pop', 'song': 'Levitating', 'artist': 'Dua Lipa'},
    {'name': 'Rock', 'song': 'Circles', 'artist': 'Post Malone'},
    {'name': 'Hip-Hop', 'song': 'Starboy', 'artist': 'The Weeknd'},
    {'name': 'EDM', 'song': 'Stay', 'artist': 'The Kid LAROI'},
    {'name': 'Indie', 'song': 'Happier Than Ever', 'artist': 'Billie Eilish'},
    {'name': 'Metal', 'song': 'Master of Puppets', 'artist': 'Metallica'},
    {'name': 'Jazz', 'song': 'Fly Me To The Moon', 'artist': 'Frank Sinatra'},
    {'name': 'Classical', 'song': 'Moonlight Sonata', 'artist': 'Beethoven'},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;
    final secondary = foreground.withValues(alpha: 0.62);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: foreground)),
                  const SizedBox(height: 6),
                  Text('Pick a genre to discover artists and songs', style: TextStyle(color: secondary, fontSize: 13)),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                itemCount: genres.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.95,
                ),
                itemBuilder: (context, index) {
                  final genre = genres[index];
                  return _buildGenreCard(context, genre['name'] as String, genre['song'] as String, genre['artist'] as String);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenreCard(BuildContext context, String name, String sampleSong, String artist) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onSurface;
    final accent = colors.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SongScreen(title: sampleSong, artist: artist))),
        child: Ink(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.30)),
          ),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent.withValues(alpha: 0.20), colors.surface],
                    ),
                    borderRadius: const BorderRadius.only(topLeft: Radius.circular(15), topRight: Radius.circular(15)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.music_note_rounded, size: 76, color: accent.withValues(alpha: 0.13)),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                        child: Icon(Icons.graphic_eq_rounded, color: accent, size: 30),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: foreground)),
                    Icon(Icons.chevron_right, color: accent, size: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
