import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Metadata and source-file details collected before a track is imported.
class InspectedMusicFile {
  final File sourceFile;
  final String fileName;
  final String fileHash;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final Duration duration;
  final int? releaseYear;
  final Uint8List? embeddedArtwork;
  final String artworkExtension;

  const InspectedMusicFile({
    required this.sourceFile,
    required this.fileName,
    required this.fileHash,
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    required this.duration,
    required this.releaseYear,
    required this.embeddedArtwork,
    required this.artworkExtension,
  });
}

/// Paths for files copied into Zing Music's application-owned storage.
class StoredMusicFiles {
  final String audioPath;
  final String? artworkPath;

  const StoredMusicFiles({
    required this.audioPath,
    required this.artworkPath,
  });
}

class MusicImportService {
  /// Reads file metadata and computes a SHA-256 hash for duplicate detection.
  Future<InspectedMusicFile> inspect(File file, String originalName) async {
    if (!await file.exists()) {
      throw FileSystemException('The selected audio file does not exist.', file.path);
    }

    final fileHash = await sha256.bind(file.openRead()).first;
    final displayName = originalName.trim().isEmpty
        ? p.basename(file.path)
        : originalName.trim();

    AudioMetadata? metadata;
    try {
      // Read embedded cover art as well as the common audio tags.
      metadata = readMetadata(file, getImage: true);
    } catch (_) {
      // Some valid audio files have no readable tags. The user can fill the
      // missing fields in the review form, so metadata failure is non-fatal.
      metadata = null;
    }

    Uint8List? artwork;
    var artworkExtension = 'jpg';
    if (metadata != null && metadata.pictures.isNotEmpty) {
      final picture = metadata.pictures.first;
      if (picture.bytes.isNotEmpty) {
        artwork = picture.bytes;
        artworkExtension = _extensionFromMime(picture.mimetype);
      }
    }

    final metadataTitle = metadata?.title?.trim() ?? '';
    final fallbackTitle = p.basenameWithoutExtension(displayName).trim();
    final title = metadataTitle.isNotEmpty ? metadataTitle : fallbackTitle;
    final artist = metadata?.artist?.trim() ?? '';
    final album = metadata?.album?.trim() ?? '';
    final genres = metadata?.genres ?? const <String>[];
    final genre = genres.isEmpty ? '' : genres.first.trim();

    return InspectedMusicFile(
      sourceFile: file,
      fileName: displayName,
      fileHash: fileHash.toString(),
      title: title,
      artist: artist,
      album: album,
      genre: genre,
      duration: metadata?.duration ?? Duration.zero,
      releaseYear: metadata?.year?.year,
      embeddedArtwork: artwork,
      artworkExtension: artworkExtension,
    );
  }

  /// Copies the selected audio and optional artwork into application storage.
  /// A unique filename is used even when the same audio is imported twice
  /// with the Keep Both option.
  Future<StoredMusicFiles> copyIntoAppStorage({
    required InspectedMusicFile inspected,
    Uint8List? artworkOverride,
    String artworkOverrideExtension = 'jpg',
  }) async {
    final documents = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(documents.path, 'zing_music'));
    final musicDirectory = Directory(p.join(root.path, 'music'));
    final artworkDirectory = Directory(p.join(root.path, 'artwork'));

    await musicDirectory.create(recursive: true);
    await artworkDirectory.create(recursive: true);

    final sourceExtension = p.extension(inspected.sourceFile.path).toLowerCase();
    final audioExtension = sourceExtension.isEmpty ? '.audio' : sourceExtension;
    final uniqueId = '${DateTime.now().microsecondsSinceEpoch}_${inspected.fileHash.substring(0, inspected.fileHash.length < 12 ? inspected.fileHash.length : 12)}';
    final audioPath = p.join(musicDirectory.path, '$uniqueId$audioExtension');

    await inspected.sourceFile.copy(audioPath);

    String? artworkPath;
    final artworkBytes = artworkOverride ?? inspected.embeddedArtwork;
    if (artworkBytes != null && artworkBytes.isNotEmpty) {
      final rawExtension = artworkOverride != null
          ? artworkOverrideExtension
          : inspected.artworkExtension;
      final normalizedExtension = _normalizeImageExtension(rawExtension);
      artworkPath = p.join(artworkDirectory.path, '$uniqueId.$normalizedExtension');

      try {
        await File(artworkPath).writeAsBytes(artworkBytes, flush: true);
      } catch (_) {
        // Roll back the copied audio if writing its artwork fails.
        final copiedAudio = File(audioPath);
        if (await copiedAudio.exists()) {
          await copiedAudio.delete();
        }
        rethrow;
      }
    }

    return StoredMusicFiles(
      audioPath: audioPath,
      artworkPath: artworkPath,
    );
  }

  String _extensionFromMime(String mimeType) {
    final mime = mimeType.toLowerCase();
    if (mime.contains('png')) return 'png';
    if (mime.contains('webp')) return 'webp';
    if (mime.contains('gif')) return 'gif';
    return 'jpg';
  }

  String _normalizeImageExtension(String extension) {
    final clean = extension.toLowerCase().replaceAll('.', '').trim();
    switch (clean) {
      case 'jpeg':
      case 'jpg':
      case 'png':
      case 'webp':
        return clean;
      default:
        return 'jpg';
    }
  }
}
