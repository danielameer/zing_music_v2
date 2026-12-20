import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database_helper.dart';

class PlaylistEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? playlist;
  const PlaylistEditorScreen({super.key, this.playlist});

  @override
  State<PlaylistEditorScreen> createState() => _PlaylistEditorScreenState();
}

class _PlaylistEditorScreenState extends State<PlaylistEditorScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  String? _coverPath;
  bool _saving = false;

  bool get _isEditing => widget.playlist != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.playlist?['name']?.toString() ?? '');
    _descriptionController = TextEditingController(text: widget.playlist?['description']?.toString() ?? '');
    _coverPath = widget.playlist?['cover_path']?.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseCover() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result.isEmpty) return;
      final picked = result.single;
      final sourcePath = picked.path;
      if (sourcePath == null || sourcePath.trim().isEmpty) {
        _showMessage('Unable to read the selected image. Try another image file.');
        return;
      }
      final source = File(sourcePath);
      if (!await source.exists()) {
        _showMessage('The selected image could not be found.');
        return;
      }
      final documents = await getApplicationDocumentsDirectory();
      final directory = Directory(p.join(documents.path, 'zing_music', 'playlist_artwork'));
      await directory.create(recursive: true);
      final extension = p.extension(sourcePath).toLowerCase();
      final safeExtension = ['.jpg', '.jpeg', '.png', '.webp'].contains(extension) ? extension : '.jpg';
      final destination = p.join(directory.path, 'playlist_${DateTime.now().microsecondsSinceEpoch}$safeExtension');
      await source.copy(destination);
      if (!mounted) return;
      setState(() => _coverPath = destination);
    } catch (error) {
      _showMessage('Could not select playlist artwork: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Please enter a playlist name.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await DatabaseHelper.instance.updatePlaylist(
          playlistId: widget.playlist!['id'] as int,
          name: name,
          description: _descriptionController.text,
          coverPath: _coverPath,
        );
      } else {
        await DatabaseHelper.instance.createPlaylist(
          name: name,
          description: _descriptionController.text,
          coverPath: _coverPath,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      _showMessage('Unable to save playlist: $error');
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit playlist' : 'Create playlist')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Center(
            child: InkWell(
              onTap: _saving ? null : _chooseCover,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(24),
                  gradient: _coverPath == null || _coverPath!.isEmpty
                      ? LinearGradient(colors: [colors.primary, const Color(0xFFEC4899)], begin: Alignment.topLeft, end: Alignment.bottomRight)
                      : null,
                  image: _coverPath != null && _coverPath!.isNotEmpty
                      ? DecorationImage(image: FileImage(File(_coverPath!)), fit: BoxFit.cover)
                      : null,
                  boxShadow: [BoxShadow(color: colors.primary.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))],
                ),
                child: Stack(
                  children: [
                    if (_coverPath == null || _coverPath!.isEmpty)
                      const Center(child: Icon(Icons.queue_music_rounded, color: Colors.white, size: 64)),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), shape: BoxShape.circle),
                        child: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text('Tap to choose playlist artwork', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurface.withValues(alpha: 0.6)))),
          const SizedBox(height: 28),
          Text('Playlist name', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 40,
            decoration: const InputDecoration(hintText: 'e.g. Late Night Vibes', prefixIcon: Icon(Icons.music_note_rounded)),
          ),
          const SizedBox(height: 14),
          Text('Description', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _descriptionController,
            minLines: 3,
            maxLines: 5,
            maxLength: 180,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Add a short description (optional)', alignLabelWithHint: true),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Saving...' : (_isEditing ? 'Save changes' : 'Create playlist')),
            ),
          ),
        ],
      ),
    );
  }
}
