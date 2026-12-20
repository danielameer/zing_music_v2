import 'dart:io';

import 'package:flutter/material.dart';

import '../song_data.dart';

class SongArtwork extends StatelessWidget {
  final SongInfo song;
  final double? width;
  final double? height;
  final BoxFit fit;

  const SongArtwork({
    super.key,
    required this.song,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: 26,
        color: Theme.of(context).colorScheme.primary,
      ),
    );

    if (song.isImported) {
      final path = song.albumArt.trim();
      if (path.isEmpty) return fallback;
      return Image.file(
        File(path),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return Image.asset(
      song.albumArt,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
