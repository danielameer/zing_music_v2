import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';

class SongScreen extends StatelessWidget {
  final String title;
  final String artist;
  final SongInfo? selectedSong;

  const SongScreen({super.key, required this.title, required this.artist, this.selectedSong});

  @override
  Widget build(BuildContext context) {
    final musicController = Provider.of<MusicController>(context);
    final song = selectedSong ?? songs6.firstWhere(
      (s) => s.title == title && s.artist == artist,
      orElse: () => songs6.first,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: BackButton(
          color: Theme.of(context).colorScheme.primary,
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 18)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Album Cover
            Container(
              width: double.infinity,
              height: 200,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
              child: SongArtwork(song: song, width: double.infinity, height: 200),
            ),

            const SizedBox(height: 16),

            // Song Title
            Text(
              song.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 4),

            // Artist
            Text(
              song.artist,
              style: const TextStyle(fontSize: 14, color: Colors.white54),
            ),
            const SizedBox(height: 24),

            // Album Info
            Row(
              children: [
                const Icon(Icons.album, color: Colors.white70, size: 20),
                const SizedBox(width: 8),
                Text(
                  song.album,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Duration
            Row(
              children: [
                const Icon(Icons.access_time, color: Colors.white70, size: 20),
                const SizedBox(width: 8),
                Text(
                  song.formattedDuration,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // Play Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () => musicController.playSong(song),
                icon: const Icon(Icons.play_arrow, size: 24),
                label: const Text("Play", style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Save Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await DatabaseHelper.instance.insertSong(
                    song.title,
                    song.artist,
                    album: song.album,
                    duration: song.duration.toString(),
                    story: "Added song ${song.title} by ${song.artist}",
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Saved to library")),
                    );
                  }
                },
                icon: const Icon(Icons.favorite, size: 24),
                label: const Text("Save to Library"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24, width: 1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),

            const SizedBox(height: 40),

            // Mood Tags
            const Text(
              "Mood Tags",
              style: TextStyle(fontSize: 14, color: Colors.white54, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildMoodChip(context, "Confident"),
                _buildMoodChip(context, "Uplifting"),
                _buildMoodChip(context, "Energetic"),
                _buildMoodChip(context, "Focus"),
              ],
            ),
            

            const SizedBox(height: 40),

            // Story
            const Text(
              "Story",
              style: TextStyle(fontSize: 14, color: Colors.white54, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              "This song is about finding confidence in yourself and believing in your dreams.",
              style: TextStyle(color: Colors.white70, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodChip(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha:0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
