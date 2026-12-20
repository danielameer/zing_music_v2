import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../music_controller.dart';
import '../song_data.dart';
import 'artist_screen.dart';
import 'song_screen.dart';

class AlbumScreen extends StatelessWidget {
  const AlbumScreen({super.key});

  final List<Map<String, String>> tracklist = const [
    {'num': '1', 'title': 'Alone Again', 'duration': '4:10'},
    {'num': '2', 'title': 'Too Late', 'duration': '3:59'},
    {'num': '3', 'title': 'Hardest To Love', 'duration': '3:31'},
    {'num': '4', 'title': 'Scared To Live', 'duration': '3:11'},
    {'num': '5', 'title': 'Snowchild', 'duration': '4:07'},
    {'num': '6', 'title': 'Escape From LA', 'duration': '5:55'},
    {'num': '7', 'title': 'Heartless', 'duration': '3:18'},
    {'num': '8', 'title': 'Faith', 'duration': '4:43'},
    {'num': '9', 'title': 'Blinding Lights', 'duration': '3:20'},
    {'num': '10', 'title': 'In Your Eyes', 'duration': '3:57'},
    {'num': '11', 'title': 'Save Your Tears', 'duration': '3:35'},
    {'num': '12', 'title': 'Repeat After Me', 'duration': '3:15'},
    {'num': '13', 'title': 'After Hours', 'duration': '6:01'},
    {'num': '14', 'title': 'Until I Bleed Out', 'duration': '3:10'},
  ];

  SongInfo _trackToSong(Map<String, String> track) {
    final minutes = int.tryParse(track['duration']!.split(':').first) ?? 0;
    final seconds = int.tryParse(track['duration']!.split(':').last) ?? 0;
    return SongInfo(
      id: 'ah_${track['num']}',
      title: track['title']!,
      artist: 'The Weeknd',
      album: 'After Hours',
      audioPath: 'audio/Confident.mp3',
      albumArt: 'assets/images/Confident.jpg',
      duration: Duration(minutes: minutes, seconds: seconds),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF333333), // Charcoal Black
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        // 1: BACK BUTTON
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chevron_left, color: Colors.white, size: 24),
          ),
        ),
        title: const Text(
          "Album",
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Column(
          children: [
            const SizedBox(height: 10),

            // 2: ALBUM COVER PLACEHOLDER (Large square cover image)
            Center(
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Diagonal cross indicator per wireframe style
                    Icon(Icons.close, size: 140, color: Colors.white.withValues(alpha: 0.04)),
                    const Icon(Icons.album, size: 85, color: Color(0xFF9EA793)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 25),

            // 3: ALBUM TITLE (Large bold text)
            const Text(
              "After Hours",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),

            // 4: ARTIST NAME (Underlined to show tappable)
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ArtistScreen(artistName: "The Weeknd")),
                );
              },
              child: const Text(
                "The Weeknd",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF9EA793), // Sage Green
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // 5: RELEASE YEAR AND GENRE
            const Text(
              "2020 â€¢ Pop / R&B â€¢ 14 tracks",
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
            const SizedBox(height: 25),

            // 6 & 7: PLAY BUTTON & SHUFFLE BUTTON
            Row(
              children: [
                // 6: PLAY BUTTON
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF9EA793), // Sage Green
                      foregroundColor: const Color(0xFF333333),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.play_arrow, size: 20),
                    label: const Text(
                      "Play",
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Provider.of<MusicController>(context, listen: false).playSong(_trackToSong(tracklist[0]));
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SongScreen(title: tracklist[0]['title']!, artist: "The Weeknd"),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 14),

                // 7: SHUFFLE BUTTON
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24, width: 1.5),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      // Shuffle opens Blinding Lights
                      Provider.of<MusicController>(context, listen: false).playSong(
                        songs6.firstWhere((s) => s.title == "Blinding Lights", orElse: () => songs6.first),
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SongScreen(title: "Blinding Lights", artist: "The Weeknd"),
                        ),
                      );
                    },
                    child: const Text(
                      "Shuffle",
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),

            // 8 & 9: TRACKLIST HEADER
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Tracklist",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 8 & 9: TRACKLIST ROWS
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tracklist.length,
              itemBuilder: (context, index) {
                final track = tracklist[index];
                return GestureDetector(
                  onTap: () {
                    Provider.of<MusicController>(context, listen: false).playSong(_trackToSong(tracklist[index]));
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SongScreen(
                          title: track['title']!,
                          artist: "The Weeknd",
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Colors.white10, width: 0.8)),
                    ),
                    child: Row(
                      children: [
                        // Number
                        SizedBox(
                          width: 25,
                          child: Text(
                            track['num']!,
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Title
                        Expanded(
                          child: Text(
                            track['title']!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        // Duration right-aligned
                        Text(
                          track['duration']!,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}