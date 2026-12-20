class Song {
  final int? id;
  final String title;
  final String artist;
  final String album;
  final String duration;
  final String story;

  Song({this.id, required this.title, required this.artist, required this.album, required this.duration, required this.story});

  Map<String, dynamic> toMap() {
    return {'id': id, 'title': title, 'artist': artist, 'album': album, 'duration': duration, 'story': story};
  }

  factory Song.fromMap(Map<String, dynamic> map) {
    return Song(
      id: map['id'],
      title: map['title'],
      artist: map['artist'],
      album: map['album'],
      duration: map['duration'],
      story: map['story'],
    );
  }
}