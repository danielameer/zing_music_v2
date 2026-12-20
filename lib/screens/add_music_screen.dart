import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../services/music_import_service.dart';

class _PendingTrack {
  final InspectedMusicFile inspected;
  final TextEditingController title;
  final TextEditingController artist;
  final TextEditingController album;
  final TextEditingController genre;
  final TextEditingController year;
  final TextEditingController description;
  Uint8List? artworkBytes;
  String artworkExtension;
  Map<String, dynamic>? duplicate;
  bool isBatchDuplicate = false;
  String duplicateReason = '';
  String duplicateAction = 'skip';
  String? lastError;

  _PendingTrack(this.inspected)
      : title = TextEditingController(text: inspected.title),
        artist = TextEditingController(text: inspected.artist),
        album = TextEditingController(text: inspected.album),
        genre = TextEditingController(text: inspected.genre),
        year = TextEditingController(text: inspected.releaseYear?.toString() ?? ''),
        description = TextEditingController(),
        artworkBytes = inspected.embeddedArtwork,
        artworkExtension = inspected.artworkExtension;

  void dispose() {
    title.dispose();
    artist.dispose();
    album.dispose();
    genre.dispose();
    year.dispose();
    description.dispose();
  }
}

class AddMusicScreen extends StatefulWidget {
  const AddMusicScreen({super.key});

  @override
  State<AddMusicScreen> createState() => _AddMusicScreenState();
}

class _AddMusicScreenState extends State<AddMusicScreen> {
  final MusicImportService _importService = MusicImportService();
  final List<_PendingTrack> _pending = [];
  bool _isPreparing = false;
  bool _isImporting = false;
  String _destination = 'personal';
  int _processedCount = 0;
  int _preparingTotal = 0;
  final List<String> _selectionErrors = [];

  @override
  void dispose() {
    for (final item in _pending) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAudio({required bool multiple}) async {
    if (_isPreparing || _isImporting) return;

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'mp3', 'm4a', 'mp4', 'flac', 'ogg',
          'opus', 'wav', 'aif', 'aiff', 'ape',
        ],
        allowMultiple: multiple,
      );

      if (result.isEmpty) return;

      final newItems = <_PendingTrack>[];
      final scanErrors = <String>[];

      setState(() {
        _isPreparing = true;
        _processedCount = 0;
        _preparingTotal = result.length;
        _selectionErrors.clear();
      });

      for (final picked in result) {
        try {
          final path = picked.path;
          if (path == null || path.isEmpty) {
            throw Exception('The selected file path is unavailable.');
          }

          final inspected = await _importService.inspect(File(path), picked.name);
          final pending = _PendingTrack(inspected);

          // Detect duplicates in the files already queued for this review and
          // in the current selection. Avoid treating blank title/artist tags
          // as a metadata match.
          _PendingTrack? batchMatch;
          final candidates = <_PendingTrack>[..._pending, ...newItems];
          for (final previous in candidates) {
            final sameHash = previous.inspected.fileHash == inspected.fileHash;
            final previousTitle = previous.title.text.trim();
            final previousArtist = previous.artist.text.trim();
            final currentTitle = inspected.title.trim();
            final currentArtist = inspected.artist.trim();
            final hasComparableMetadata = previousTitle.isNotEmpty &&
                previousArtist.isNotEmpty &&
                currentTitle.isNotEmpty &&
                currentArtist.isNotEmpty;
            final sameMetadata = hasComparableMetadata &&
                _normalise(previousTitle) == _normalise(currentTitle) &&
                _normalise(previousArtist) == _normalise(currentArtist) &&
                _normalise(previous.album.text) == _normalise(inspected.album);

            if (sameHash || sameMetadata) {
              batchMatch = previous;
              break;
            }
          }

          if (batchMatch != null) {
            pending.isBatchDuplicate = true;
            pending.duplicateReason =
                'Matches another track already selected for this import.';
          } else {
            final duplicate = await DatabaseHelper.instance.findImportedDuplicate(
              fileHash: inspected.fileHash,
              title: inspected.title,
              artist: inspected.artist,
              album: inspected.album,
            );
            pending.duplicate = duplicate;
            if (duplicate != null) {
              pending.duplicateReason = duplicate['file_hash'] == inspected.fileHash
                  ? 'The same audio file already exists in your collection.'
                  : 'A track with matching title, artist and album exists.';
            }
          }

          newItems.add(pending);
        } catch (error) {
          scanErrors.add('${picked.name}: $error');
        } finally {
          if (mounted) {
            setState(() => _processedCount++);
          }
        }
      }

      if (!mounted) {
        for (final item in newItems) {
          item.dispose();
        }
        return;
      }

      setState(() {
        _pending.addAll(newItems);
        _selectionErrors
          ..clear()
          ..addAll(scanErrors);
        _isPreparing = false;
      });

      if (scanErrors.isNotEmpty) {
        _showMessage(
          '${newItems.length} file(s) ready; ${scanErrors.length} file(s) could not be scanned.',
          isError: true,
        );
      } else {
        _showMessage('${newItems.length} file(s) ready for review.');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isPreparing = false);
      _showMessage('Could not select audio files: $error', isError: true);
    }
  }

  String _normalise(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _pickArtwork(_PendingTrack item) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
        allowMultiple: false,
      );
      if (result.isEmpty) return;

      final picked = result.single;
      final Uint8List bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        _showMessage('Could not read the selected artwork.', isError: true);
        return;
      }
      if (!mounted) return;
      setState(() {
        item.artworkBytes = bytes;
        item.artworkExtension = p.extension(picked.name).replaceFirst('.', '').toLowerCase();
      });
    } catch (error) {
      _showMessage('Artwork selection failed: $error', isError: true);
    }
  }

  Future<void> _importAll() async {
    if (_pending.isEmpty || _isImporting || _isPreparing) return;

    setState(() {
      _isImporting = true;
      _processedCount = 0;
    });

    int imported = 0;
    int skipped = 0;
    final remaining = <_PendingTrack>[];
    final errors = <String>[];
    final tracksToProcess = List<_PendingTrack>.from(_pending);

    for (final item in tracksToProcess) {
      StoredMusicFiles? stored;
      var keepForRetry = false;

      try {
        final title = item.title.text.trim();
        final artist = item.artist.text.trim();
        if (title.isEmpty || artist.isEmpty) {
          throw Exception('Song title and artist are required.');
        }

        final duplicate = item.duplicate;
        final isDuplicate = duplicate != null || item.isBatchDuplicate;
        if (isDuplicate && item.duplicateAction == 'skip') {
          skipped++;
          continue;
        }

        stored = await _importService.copyIntoAppStorage(
          inspected: item.inspected,
          artworkOverride: item.artworkBytes,
          artworkOverrideExtension: item.artworkExtension,
        );

        final values = <String, dynamic>{
          'title': title,
          'artist': artist,
          'album': item.album.text.trim(),
          'genre': item.genre.text.trim(),
          'duration_ms': item.inspected.duration.inMilliseconds,
          'release_year': int.tryParse(item.year.text.trim()),
          'description': item.description.text.trim(),
          'audio_path': stored.audioPath,
          'artwork_path': stored.artworkPath,
          'source_type': 'imported',
          'visibility': _destination,
          'owner_profile_id': await DatabaseHelper.instance.getActiveProfileId(),
          'file_hash': item.inspected.fileHash,
          'created_at': DateTime.now().toIso8601String(),
        };

        if (duplicate != null && item.duplicateAction == 'replace') {
          final oldAudioPath = duplicate['audio_path']?.toString();
          final oldArtworkPath = duplicate['artwork_path']?.toString();
          final updated = await DatabaseHelper.instance.updateImportedTrack(
            duplicate['id'] as int,
            values,
          );
          if (updated == 0) {
            throw Exception('The existing track could not be replaced.');
          }
          await _deletePreviousManagedFile(oldAudioPath);
          await _deletePreviousManagedFile(oldArtworkPath);
        } else {
          await DatabaseHelper.instance.insertImportedTrack(values);
        }

        imported++;
        stored = null; // The database now owns these paths.
      } catch (error) {
        keepForRetry = true;
        item.lastError = error.toString();
        errors.add('${item.title.text.trim().isEmpty ? item.inspected.fileName : item.title.text.trim()}: $error');
      } finally {
        // Remove newly copied files if the database write failed.
        if (stored != null) {
          await _deletePreviousManagedFile(stored.audioPath);
          await _deletePreviousManagedFile(stored.artworkPath);
        }
        if (keepForRetry) {
          remaining.add(item);
        } else {
          item.dispose();
        }
        if (mounted) {
          setState(() => _processedCount++);
        }
      }
    }

    if (!mounted) return;
    try {
      await context.read<MusicController>().refreshImportedSongs();
    } catch (error) {
      errors.add('Library refresh failed: $error');
    }

    if (!mounted) return;

    setState(() {
      _pending
        ..clear()
        ..addAll(remaining);
      _isImporting = false;
    });

    final summary = '$imported imported · $skipped skipped · ${remaining.length} failed';
    if (remaining.isEmpty) {
      _showMessage(summary, isError: errors.isNotEmpty);
      if (imported > 0 || skipped > 0) {
        Navigator.of(context).pop();
      }
    } else {
      _showMessage(
        '$summary. Failed tracks remain here so you can correct them and retry.',
        isError: true,
      );
    }
  }

  Future<void> _deletePreviousManagedFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final documents = await getApplicationDocumentsDirectory();
      final managedRoot = p.normalize(p.join(documents.path, 'zing_music'));
      final normalized = p.normalize(path);
      if (!p.isWithin(managedRoot, normalized)) return;
      // A replaced shared track may still have another database reference.
      if (await DatabaseHelper.instance.isImportedFileReferenced(normalized)) return;
      final file = File(normalized);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // A stale cover/audio file should not fail an otherwise valid replace.
    }
  }

  void _removePending(_PendingTrack item) {
    setState(() => _pending.remove(item));
    item.dispose();
  }

  void _clearPending() {
    if (_isImporting || _isPreparing) return;
    final items = List<_PendingTrack>.from(_pending);
    setState(() => _pending.clear());
    for (final item in items) {
      item.dispose();
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Music'),
        actions: [
          if (_pending.isNotEmpty)
            TextButton.icon(
              onPressed: _isImporting || _isPreparing ? null : _importAll,
              icon: const Icon(Icons.library_add_check_rounded),
              label: const Text('Import All'),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: [colors.primary.withValues(alpha: 0.22), colors.surface],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: colors.primary.withValues(alpha: 0.22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.library_music_rounded, color: colors.primary, size: 30),
                  const SizedBox(height: 10),
                  Text('Build your music collection', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Choose audio files from your computer or device. Zing Music will read available tags and let you review them before saving.',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.68), height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _isPreparing || _isImporting ? null : () => _pickAudio(multiple: false),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Import Single'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isPreparing || _isImporting ? null : () => _pickAudio(multiple: true),
                        icon: const Icon(Icons.library_add_rounded),
                        label: const Text('Batch Import'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Import destination', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'personal', label: Text('My Music'), icon: Icon(Icons.person_rounded)),
                ButtonSegment(value: 'shared', label: Text('Shared Music'), icon: Icon(Icons.people_alt_rounded)),
              ],
              selected: {_destination},
              onSelectionChanged: _isImporting ? null : (selection) => setState(() => _destination = selection.first),
            ),
            const SizedBox(height: 8),
            Text(
              _destination == 'personal'
                  ? 'Saved to the current profile collection.'
                  : 'Available to every profile. The uploader, Owner or Admin can manage this shared track.',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.58)),
            ),
            const SizedBox(height: 22),
            if (_isPreparing || _isImporting) ...[
              LinearProgressIndicator(value: _isImporting && _pending.isNotEmpty ? _processedCount / _pending.length : null),
              const SizedBox(height: 8),
              Text(_isPreparing ? 'Scanning files… $_processedCount / $_preparingTotal' : 'Importing… $_processedCount / ${_pending.length}'),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Expanded(child: Text('Review tracks', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
                Text('${_pending.length} selected', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.6))),
                if (_pending.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  TextButton(onPressed: _isImporting || _isPreparing ? null : _clearPending, child: const Text('Clear')),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (_selectionErrors.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_selectionErrors.length} file(s) could not be scanned', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    ..._selectionErrors.take(4).map((message) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                    )),
                    if (_selectionErrors.length > 4)
                      Text('And ${_selectionErrors.length - 4} more…', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
            if (_pending.isEmpty && !_isPreparing)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
                decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  children: [
                    Icon(Icons.queue_music_rounded, size: 42, color: colors.primary),
                    const SizedBox(height: 10),
                    Text('No tracks selected yet', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Choose Import Single or Batch Import to begin.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.6))),
                  ],
                ),
              ),
            ..._pending.map(_buildPendingCard),
            if (_pending.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: _isImporting || _isPreparing ? null : _importAll,
                  icon: const Icon(Icons.save_alt_rounded),
                  label: Text('Import ${_pending.length} track(s)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPendingCard(_PendingTrack item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final duplicate = item.duplicate != null || item.isBatchDuplicate;

    return Container(
      key: ValueKey('${item.inspected.fileHash}_${identityHashCode(item)}'),
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: duplicate ? Colors.orange.withValues(alpha: 0.5) : colors.onSurface.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: item.artworkBytes != null
                    ? Image.memory(item.artworkBytes!, width: 58, height: 58, fit: BoxFit.cover)
                    : Container(width: 58, height: 58, color: colors.primary.withValues(alpha: 0.14), child: Icon(Icons.music_note_rounded, color: colors.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.inspected.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(item.inspected.duration == Duration.zero ? 'Duration will be detected during playback' : _formatDuration(item.inspected.duration), style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.6))),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _statusChip(
                          item.title.text.trim().isNotEmpty && item.artist.text.trim().isNotEmpty
                              ? 'Required details ready'
                              : 'Title / artist needed',
                          item.title.text.trim().isNotEmpty && item.artist.text.trim().isNotEmpty
                              ? Colors.green
                              : Colors.orange,
                        ),
                        if (item.album.text.trim().isEmpty || item.genre.text.trim().isEmpty)
                          _statusChip('Metadata incomplete', Colors.orange),
                        if (duplicate) _statusChip('Possible duplicate', Colors.orange),
                      ],
                    ),
                    if (duplicate) ...[
                      const SizedBox(height: 5),
                      Text(item.duplicateReason, style: theme.textTheme.labelSmall?.copyWith(color: Colors.orange.shade700)),
                    ],
                    if (item.lastError != null) ...[
                      const SizedBox(height: 5),
                      Text('Import failed: ${item.lastError}', style: theme.textTheme.labelSmall?.copyWith(color: Colors.red.shade400)),
                    ],
                  ],
                ),
              ),
              IconButton(tooltip: 'Remove from batch', onPressed: _isImporting ? null : () => _removePending(item), icon: const Icon(Icons.close_rounded)),
            ],
          ),
          const SizedBox(height: 12),
          _field(item.title, 'Song title'),
          _field(item.artist, 'Artist'),
          _field(item.album, 'Album'),
          _field(item.genre, 'Genre'),
          _field(item.year, 'Release year', keyboardType: TextInputType.number),
          _field(item.description, 'Description (optional)'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _isImporting ? null : () => _pickArtwork(item),
              icon: const Icon(Icons.image_outlined),
              label: Text(item.artworkBytes == null ? 'Choose artwork' : 'Change artwork'),
            ),
          ),
          if (duplicate)
            DropdownButtonFormField<String>(
              value: item.duplicateAction,
              decoration: const InputDecoration(labelText: 'Duplicate action'),
              items: item.isBatchDuplicate
                  ? const [
                      DropdownMenuItem(value: 'skip', child: Text('Skip this track')),
                      DropdownMenuItem(value: 'keepBoth', child: Text('Keep both copies')),
                    ]
                  : const [
                      DropdownMenuItem(value: 'skip', child: Text('Skip this track')),
                      DropdownMenuItem(value: 'keepBoth', child: Text('Keep both copies')),
                      DropdownMenuItem(value: 'replace', child: Text('Replace existing track')),
                    ],
              onChanged: _isImporting ? null : (value) => setState(() => item.duplicateAction = value ?? 'skip'),
            ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, {TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        enabled: !_isImporting,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.55),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
