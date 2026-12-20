class SongInfo {
  final String id;
  final String title;
  final String artist;
  final String album;
  final String audioPath;
  final String albumArt;
  final Duration duration;
  final bool isImported;
  final int? databaseId;
  final String genre;
  final int? releaseYear;
  final String visibility;
  final int? ownerProfileId;
  final String description;

  const SongInfo({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.audioPath,
    required this.albumArt,
    required this.duration,
    this.isImported = false,
    this.databaseId,
    this.genre = '',
    this.releaseYear,
    this.visibility = 'personal',
    this.ownerProfileId,
    this.description = '',
  });

  factory SongInfo.fromImportedMap(Map<String, dynamic> map) {
    final databaseId = map['id'] as int;
    return SongInfo(
      id: 'imported_$databaseId',
      title: (map['title'] ?? 'Unknown title').toString(),
      artist: (map['artist'] ?? 'Unknown Artist').toString(),
      album: (map['album'] ?? 'Unknown Album').toString(),
      audioPath: (map['audio_path'] ?? '').toString(),
      albumArt: (map['artwork_path'] ?? '').toString(),
      duration: Duration(milliseconds: (map['duration_ms'] as int?) ?? 0),
      isImported: true,
      databaseId: databaseId,
      genre: (map['genre'] ?? '').toString(),
      releaseYear: map['release_year'] as int?,
      visibility: (map['visibility'] ?? 'personal').toString(),
      ownerProfileId: map['owner_profile_id'] as int?,
      description: (map['description'] ?? '').toString(),
    );
  }

  String get formattedDuration {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

/// Built-in songs that match available audio + album art files
final List<SongInfo> songs6 = [
  const SongInfo(
    id: 's1',
    title: 'Confident',
    artist: 'Justin Bieber',
    album: 'Journals',
    audioPath: 'audio/Confident.mp3',
    albumArt: 'assets/images/Confident.jpg',
    duration: Duration(minutes: 4, seconds: 9),
  ),
  const SongInfo(
    id: 's2',
    title: 'Jatuh Suka',
    artist: 'Tulus',
    album: 'Manusia',
    audioPath: 'audio/jatuh suka.mp3',
    albumArt: 'assets/images/jatuh suka.jpg',
    duration: Duration(minutes: 3, seconds: 57),
  ),
  const SongInfo(
    id: 's3',
    title: 'Membasuh',
    artist: 'Hindia',
    album: 'Menari Dengan Bayangan',
    audioPath: 'audio/membasuh.mp3',
    albumArt: 'assets/images/membasuh.jpg',
    duration: Duration(minutes: 6, seconds: 13),
  ),
  const SongInfo(
    id: 's4',
    title: 'Monokrom',
    artist: 'Tulus',
    album: 'Monokrom',
    audioPath: 'audio/monokrom.mp3',
    albumArt: 'assets/images/monokrom.jpg',
    duration: Duration(minutes: 3, seconds: 34),
  ),
  const SongInfo(
    id: 's5',
    title: 'Rumah Ke Rumah',
    artist: 'Hindia',
    album: 'Menari Dengan Bayangan',
    audioPath: 'audio/Rumah Ke Rumah.mp3',
    albumArt: 'assets/images/Rumah Ke Rumah.jpg',
    duration: Duration(minutes: 4, seconds: 37),
  ),
  const SongInfo(
    id: 's6',
    title: 'Thinking Out Loud',
    artist: 'Ed Sheeran',
    album: 'x(Deluxe Edition)',
    audioPath: 'audio/thinking out loud.mp3',
    albumArt: 'assets/images/thinking out loud.jpg',
    duration: Duration(minutes: 4, seconds: 49),
  ),
  const SongInfo(
    id: 's7',
    title: 'Panasea',
    artist: 'Rumah Sakit',
    album: 'officialrumahsakit',
    audioPath: 'audio/Panasea.mp3',
    albumArt: 'assets/images/Panasea.jpg',
    duration: Duration(minutes: 4, seconds: 31),
  ),
  const SongInfo(
    id: 's8',
    title: 'Night',
    artist: 'Frank Ocean',
    album: 'Blonded',
    audioPath: 'audio/Night.mp3',
    albumArt: 'assets/images/Night.jpg',
    duration: Duration(minutes: 5, seconds: 07),
  ),
   const SongInfo(
    id: 's9',
    title: 'Rahasia Hati',
    artist: 'Nidji',
    album: '5 cm',
    audioPath: 'audio/Rahasia Hati.mp3',
    albumArt: 'assets/images/Rahasia Hati.jpg',
    duration: Duration(minutes: 5, seconds: 33),
  ),
];  