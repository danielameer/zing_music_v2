import 'package:flutter/material.dart';
import 'song_screen.dart';

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  String selectedMood = "Relaxed";

  final List<Map<String, dynamic>> moods = const [
    {'name': 'Happy', 'icon': Icons.sentiment_very_satisfied},
    {'name': 'Sad', 'icon': Icons.sentiment_dissatisfied},
    {'name': 'Relaxed', 'icon': Icons.spa},
    {'name': 'Focused', 'icon': Icons.center_focus_strong},
    {'name': 'Energetic', 'icon': Icons.bolt},
  ];

  // Senarai lagu berubah mengikut mood yang dipilih (Seksyen 10)
  Map<String, List<Map<String, String>>> moodSongs = {
    'Happy': [
      {'title': 'Levitating', 'artist': 'Dua Lipa', 'duration': '3:23'},
      {'title': 'Can\'t Stop The Feeling', 'artist': 'Justin Timberlake', 'duration': '3:56'},
    ],
    'Sad': [
      {'title': 'Happier Than Ever', 'artist': 'Billie Eilish', 'duration': '4:58'},
      {'title': 'Someone Like You', 'artist': 'Adele', 'duration': '4:45'},
    ],
    'Relaxed': [
      {'title': 'Monokrom', 'artist': 'Tulus', 'duration': '3:34'},
      {'title': 'Iqro', 'artist': 'Raim Laode', 'duration': '3:53'},
    ],
    'Focused': [
      {'title': 'Lo-Fi Chill Beats', 'artist': 'Lofi Girl', 'duration': '2:40'},
      {'title': 'Deep Work Study', 'artist': 'Ambient Flow', 'duration': '3:10'},
    ],
    'Energetic': [
      {'title': 'Blinding Lights', 'artist': 'The Weeknd', 'duration': '3:20'},
      {'title': 'Starboy', 'artist': 'The Weeknd', 'duration': '3:50'},
    ],
  };

  @override
  Widget build(BuildContext context) {
    final currentSongs = moodSongs[selectedMood] ?? [];

    return Scaffold(
      backgroundColor: const Color(0xFF333333),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Mood Explorer", style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("How are you feeling today?", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 6),
            const Text("Choose a mood and Zing will suggest music.", style: TextStyle(color: Colors.white54, fontSize: 13)),
            const SizedBox(height: 20),

            // Pilihan Mood Grid
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: moods.map((m) {
                final isSelected = selectedMood == m['name'];
                return ChoiceChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(m['icon'], size: 18, color: isSelected ? const Color(0xFF333333) : const Color(0xFF9EA793)),
                      const SizedBox(width: 8),
                      Text(m['name']),
                      if (isSelected) const SizedBox(width: 6),
                      if (isSelected) const Icon(Icons.check, size: 16, color: Color(0xFF333333)),
                    ],
                  ),
                  selected: isSelected,
                  selectedColor: const Color(0xFF9EA793),
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  labelStyle: TextStyle(
                    color: isSelected ? const Color(0xFF333333) : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (val) {
                    setState(() => selectedMood = m['name']);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 35),

            // Cadangan Lagu
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Recommended for \"$selectedMood\"", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                Icon(Icons.auto_awesome, color: const Color(0xFF9EA793), size: 20),
              ],
            ),
            const SizedBox(height: 15),

            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: currentSongs.length,
              itemBuilder: (context, index) {
                final song = currentSongs[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9EA793).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.play_arrow, color: Color(0xFF9EA793)),
                    ),
                    title: Text(song['title']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: Text(song['artist']!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    trailing: Text(song['duration']!, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => SongScreen(title: song['title']!, artist: song['artist']!)));
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}