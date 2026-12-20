import 'package:flutter/material.dart';
import 'album_screen.dart';
import 'song_screen.dart';

class ArtistScreen extends StatefulWidget {
  final String artistName;
  const ArtistScreen({super.key, this.artistName = "The Weeknd"});

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  bool isFollowing = false;
  bool showFullBio = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF333333), // Charcoal Black
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1 & 2: BACK BUTTON + ARTIST BANNER (Wide image placeholder)
            _buildBanner(context),

            // Padding for the overlapping profile section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Transform.translate(
                offset: const Offset(0, -35), // Tarik ke atas supaya bertindih dengan banner
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 3 & 4: PROFILE IMAGE + ARTIST NAME & GENRES
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Round profile image placeholder
                        Container(
                          height: 100,
                          width: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF9EA793), // Sage Green
                            border: Border.all(color: const Color(0xFF333333), width: 4),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black45,
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.person,
                            size: 55,
                            color: Color(0xFF333333),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.artistName,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                "Pop â€¢ R&B â€¢ Synth-pop",
                                style: TextStyle(color: Colors.white54, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 5: FOLLOW BUTTON & MONTHLY LISTENERS
                    Row(
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isFollowing
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFF9EA793),
                            foregroundColor: isFollowing
                                ? Colors.white
                                : const Color(0xFF333333),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                            side: isFollowing
                                ? const BorderSide(color: Color(0xFF9EA793), width: 1.5)
                                : null,
                            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                          ),
                          onPressed: () {
                            setState(() {
                              isFollowing = !isFollowing;
                            });
                          },
                          child: Text(
                            isFollowing ? "Following" : "+ Follow",
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          "98M monthly listeners",
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Content Section (Below the translated header)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Transform.translate(
                offset: const Offset(0, -15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 6: BIOGRAPHY SECTION
                    const Text(
                      "Biography",
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      showFullBio
                          ? "The Weeknd (real name Abel Tesfaye) is a Canadian singer-songwriter known for his dark, atmospheric pop and R&B sound. Rose to fame with the album After Hours and the hit single \"Blinding Lights\". He is widely regarded as one of the most influential artists of the 2020s, known for his distinctive vocals, moody aesthetics, and record-breaking streaming achievements."
                          : "Canadian singer-songwriter known for dark, atmospheric pop and R&B. Rose to fame with the album After Hours and the hit single \"Blinding Lights\".",
                      style: const TextStyle(color: Colors.white60, height: 1.5, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => showFullBio = !showFullBio),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          showFullBio ? "Read less" : "Read more",
                          style: const TextStyle(
                            color: Color(0xFF9EA793),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),

                    // 7: POPULAR SONGS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Popular Songs",
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: const Text("See all", style: TextStyle(color: Color(0xFF9EA793), fontSize: 13)),
                        ),
                      ],
                    ),
                    _buildSongRow("Blinding Lights", "After Hours", "3:20"),
                    _buildSongRow("Starboy", "Starboy", "3:50"),
                    _buildSongRow("Save Your Tears", "After Hours", "3:35"),
                    const SizedBox(height: 25),

                    // 8: ALBUMS ROW
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Albums",
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: const Text("See all", style: TextStyle(color: Color(0xFF9EA793), fontSize: 13)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildAlbumCard("After Hours"),
                        const SizedBox(width: 16),
                        _buildAlbumCard("Starboy"),
                        const SizedBox(width: 16),
                        _buildAlbumCard("Dawn FM"),
                      ],
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // WIDGET HELPER: ARTIST BANNER WITH BACK BUTTON
  Widget _buildBanner(BuildContext context) {
    return Stack(
      children: [
        // Wide banner placeholder (image placeholder per wireframe)
        Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF9EA793).withValues(alpha: 0.9),
                const Color(0xFF555D4E),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(Icons.music_note, size: 60, color: Colors.white24),
        ),
        // Back button positioned at the top left (over the banner)
        Positioned(
          top: 40,
          left: 16,
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            ),
          ),
        ),
      ],
    );
  }

  // WIDGET HELPER: POPULAR SONG ROW
  Widget _buildSongRow(String title, String album, String duration) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SongScreen(title: title, artist: widget.artistName),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.music_note, color: Color(0xFF9EA793), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(album, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ],
              ),
            ),
            Text(duration, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  // WIDGET HELPER: ALBUM CARD
  Widget _buildAlbumCard(String albumName) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AlbumScreen()),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            children: [
              Container(
                height: 75,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Icon(Icons.album, color: Color(0xFF9EA793), size: 35),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                albumName,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}