import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../music_controller.dart';
import '../song_data.dart';

class LyricsScreen extends StatefulWidget {
  final SongInfo song;

  const LyricsScreen({super.key, required this.song});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _TimedLyricLine {
  final Duration timestamp;
  final String text;

  const _TimedLyricLine(this.timestamp, this.text);
}

class _LyricsScreenState extends State<LyricsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _lineKeys = [];
  String _lyricsText = '';
  String _lyricsFormat = 'plain';
  bool _isLoading = true;
  bool _isBusy = false;
  int _lastScrolledIndex = -1;

  List<_TimedLyricLine> get _timedLines => _parseLrc(_lyricsText);
  bool get _hasTimedLyrics =>
      _lyricsFormat == 'lrc' && _timedLines.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<_TimedLyricLine> _parseLrc(String source) {
    final timestampPattern =
        RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
    final result = <_TimedLyricLine>[];

    for (final rawLine in source.split(RegExp(r'\r?\n'))) {
      final matches = timestampPattern.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;

      final lyricText = rawLine.substring(matches.last.end).trim();
      if (lyricText.isEmpty) continue;

      for (final match in matches) {
        final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
        final fractionText = match.group(3) ?? '';
        final fractionMs = fractionText.isEmpty
            ? 0
            : int.parse(fractionText.padRight(3, '0').substring(0, 3));
        result.add(
          _TimedLyricLine(
            Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: fractionMs,
            ),
            lyricText,
          ),
        );
      }
    }

    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return result;
  }

  Future<void> _loadLyrics() async {
    try {
      final row = await DatabaseHelper.instance.getLyricsForSong(widget.song.id);
      if (!mounted) return;
      setState(() {
        _lyricsText = row?['lyrics_text']?.toString() ?? '';
        _lyricsFormat = row?['lyrics_format']?.toString() ?? 'plain';
        _isLoading = false;
        _lineKeys = List.generate(_timedLines.length, (_) => GlobalKey());
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load lyrics: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _importLyrics() async {
    if (_isBusy) return;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['lrc', 'txt'],
        allowMultiple: false,
      );
      if (result.isEmpty) return;

      final picked = result.single;
      final bytes = await picked.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);

      if (content.trim().isEmpty) {
        _showMessage('The selected lyrics file is empty.');
        return;
      }

      final detectedFormat = _parseLrc(content).isNotEmpty ? 'lrc' : 'plain';
      await _saveLyrics(content, detectedFormat);
      _showMessage(detectedFormat == 'lrc'
          ? 'Synchronized lyrics imported.'
          : 'Text lyrics imported.');
    } catch (error) {
      _showMessage('Could not import lyrics: $error');
    }
  }

  Future<void> _editLyrics() async {
    final editor = TextEditingController(text: _lyricsText);
    final edited = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('Edit lyrics'),
          content: SizedBox(
            width: 560,
            child: TextField(
              controller: editor,
              autofocus: true,
              minLines: 10,
              maxLines: 18,
              keyboardType: TextInputType.multiline,
              textAlignVertical: TextAlignVertical.top,
              decoration: InputDecoration(
                hintText:
                    'Paste plain lyrics or synchronized .LRC text here...',
                filled: true,
                fillColor:
                    colors.surfaceContainerHighest.withValues(alpha: 0.45),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, editor.text),
              child: const Text('Save lyrics'),
            ),
          ],
        );
      },
    );
    editor.dispose();

    if (edited == null) return;
    if (edited.trim().isEmpty) {
      _showMessage('Lyrics cannot be empty. Use Clear lyrics to remove them.');
      return;
    }
    final detectedFormat = _parseLrc(edited).isNotEmpty ? 'lrc' : 'plain';
    await _saveLyrics(edited, detectedFormat);
    _showMessage('Lyrics saved.');
  }

  Future<void> _saveLyrics(String text, String format) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await DatabaseHelper.instance.saveLyricsForSong(
        songKey: widget.song.id,
        lyricsText: text,
        lyricsFormat: format,
      );
      if (!mounted) return;
      setState(() {
        _lyricsText = text;
        _lyricsFormat = format;
        _lineKeys = List.generate(_timedLines.length, (_) => GlobalKey());
        _lastScrolledIndex = -1;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _clearLyrics() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove lyrics?'),
        content: const Text('The saved lyrics for this song will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await DatabaseHelper.instance.deleteLyricsForSong(widget.song.id);
    if (!mounted) return;
    setState(() {
      _lyricsText = '';
      _lyricsFormat = 'plain';
      _lineKeys = [];
      _lastScrolledIndex = -1;
    });
    _showMessage('Lyrics removed.');
  }

  int _activeLineIndex(Duration position, List<_TimedLyricLine> lines) {
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= position) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToActiveLine(int index) {
    if (index < 0 || index >= _lineKeys.length || index == _lastScrolledIndex) {
      return;
    }
    _lastScrolledIndex = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients || index >= _lineKeys.length) {
        return;
      }
      final lineContext = _lineKeys[index].currentContext;
      if (lineContext != null) {
        Scrollable.ensureVisible(
          lineContext,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          alignment: 0.42,
        );
      }
    });
  }

  Widget _buildLyricsContent(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lines = _timedLines;

    if (_hasTimedLyrics) {
      final controller = context.read<MusicController>();
      return StreamBuilder<Duration>(
        stream: controller.positionStream,
        initialData: controller.position,
        builder: (context, snapshot) {
          final position = snapshot.data ?? controller.position;
          final activeIndex = _activeLineIndex(position, lines);
          _scrollToActiveLine(activeIndex);

          return ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 90),
            children: [
              for (var index = 0; index < lines.length; index++)
                GestureDetector(
                  key: _lineKeys[index],
                  behavior: HitTestBehavior.opaque,
                  onTap: () => controller.seek(lines[index].timestamp),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOut,
                    style: theme.textTheme.headlineSmall!.copyWith(
                      fontSize: index == activeIndex ? 27 : 22,
                      height: 1.45,
                      fontWeight: index == activeIndex
                          ? FontWeight.w900
                          : FontWeight.w700,
                      color: index == activeIndex
                          ? colors.primary
                          : colors.onSurface.withValues(
                              alpha: activeIndex >= 0 && index < activeIndex
                                  ? 0.34
                                  : 0.62,
                            ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Text(lines[index].text),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    final plainLines = _lyricsText.split(RegExp(r'\r?\n'));
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 90),
      children: [
        for (final line in plainLines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              line.isEmpty ? ' ' : line,
              style: theme.textTheme.titleLarge?.copyWith(
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: colors.onSurface.withValues(alpha: 0.88),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lyrics'),
        actions: [
          IconButton(
            tooltip: 'Import .LRC or .TXT',
            onPressed: _isBusy ? null : _importLyrics,
            icon: const Icon(Icons.file_open_rounded),
          ),
          IconButton(
            tooltip: 'Edit lyrics',
            onPressed: _isBusy ? null : _editLyrics,
            icon: const Icon(Icons.edit_rounded),
          ),
          if (_lyricsText.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'clear') _clearLyrics();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded),
                      SizedBox(width: 10),
                      Text('Clear lyrics'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.primary.withValues(alpha: 0.13),
              theme.scaffoldBackgroundColor,
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Column(
                  children: [
                    Text(
                      widget.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.song.artist} • ${widget.song.album}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface.withValues(alpha: 0.58),
                      ),
                    ),
                    const SizedBox(height: 9),
                    if (_lyricsText.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _hasTimedLyrics
                              ? 'SYNCHRONIZED LYRICS'
                              : 'PLAIN LYRICS',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _lyricsText.isEmpty
                        ? _buildEmptyState(context)
                        : _buildLyricsContent(context),
              ),
              if (_isBusy) const LinearProgressIndicator(minHeight: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                Icons.lyrics_rounded,
                size: 42,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No lyrics yet',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Import an .LRC or .TXT file, or add your lyrics manually.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface.withValues(alpha: 0.58),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _isBusy ? null : _importLyrics,
              icon: const Icon(Icons.file_open_rounded),
              label: const Text('Import lyrics'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isBusy ? null : _editLyrics,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Write manually'),
            ),
          ],
        ),
      ),
    );
  }
}
