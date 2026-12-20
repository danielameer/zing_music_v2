import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import 'lyrics_screen.dart';
import 'visualizer_screen.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _vinylController;
  late final AnimationController _visualiserController;
  String? _lastSongId;

  @override
  void initState() {
    super.initState();
    _vinylController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    _visualiserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  @override
  void dispose() {
    _vinylController.dispose();
    _visualiserController.dispose();
    super.dispose();
  }

  String _formatTime(Duration value) {
    final safeSeconds = value.inSeconds < 0 ? 0 : value.inSeconds;
    final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (safeSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _syncAnimations(bool isPlaying, String songId) {
    if (_lastSongId != songId) {
      _lastSongId = songId;
      _vinylController.stop();
      _vinylController.value = 0;
      _visualiserController.stop();
      _visualiserController.value = 0;
    }

    if (isPlaying) {
      if (!_vinylController.isAnimating) {
        _vinylController.repeat();
      }
      if (!_visualiserController.isAnimating) {
        _visualiserController.repeat(reverse: true);
      }
    } else {
      if (_vinylController.isAnimating) _vinylController.stop();
      if (_visualiserController.isAnimating) _visualiserController.stop();
    }
  }

  void _showQueue(BuildContext context, MusicController controller) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.76,
          child: Consumer<MusicController>(
            builder: (context, liveController, _) {
              final current = liveController.currentSong;
              final upcoming = liveController.upcomingQueue;
              final upcomingStart = liveController.upcomingQueueStartIndex;

              return Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.onSurface.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Queue & Up Next',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${upcoming.length} upcoming ${upcoming.length == 1 ? 'song' : 'songs'}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurface.withValues(alpha: 0.58),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Add songs to queue',
                          onPressed: () => _showAddSongsToQueue(
                            sheetContext,
                            liveController,
                          ),
                          icon: const Icon(Icons.add_rounded),
                        ),
                        const SizedBox(width: 6),
                        PopupMenuButton<String>(
                          tooltip: 'Queue options',
                          onSelected: (value) {
                            if (value == 'clear') {
                              liveController.clearUpcomingQueue();
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem<String>(
                              value: 'clear',
                              enabled: upcoming.isNotEmpty,
                              child: const Row(
                                children: [
                                  Icon(Icons.clear_all_rounded),
                                  SizedBox(width: 10),
                                  Text('Clear upcoming'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (current != null) ...[
                      Text(
                        'NOW PLAYING',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Material(
                        color: colors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(16),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: SongArtwork(song: current, width: 48, height: 48),
                          ),
                          title: Text(
                            current.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            current.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Icon(Icons.equalizer_rounded, color: colors.primary),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Row(
                      children: [
                        Text(
                          'UP NEXT',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurface.withValues(alpha: 0.62),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const Spacer(),
                        if (upcoming.length > 1)
                          Text(
                            'Hold and drag to reorder',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurface.withValues(alpha: 0.45),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: upcoming.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.queue_music_rounded,
                                    size: 42,
                                    color: colors.onSurface.withValues(alpha: 0.28),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Nothing up next',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Add songs from your library to build the queue.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.tonalIcon(
                                    onPressed: () => _showAddSongsToQueue(
                                      sheetContext,
                                      liveController,
                                    ),
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('Add songs'),
                                  ),
                                ],
                              ),
                            )
                          : ReorderableListView.builder(
                              buildDefaultDragHandles: false,
                              itemCount: upcoming.length,
                              onReorder: liveController.reorderUpcoming,
                              proxyDecorator: (child, index, animation) {
                                return Material(
                                  color: colors.surfaceContainerHighest,
                                  elevation: 8,
                                  borderRadius: BorderRadius.circular(14),
                                  child: child,
                                );
                              },
                              itemBuilder: (context, index) {
                                final song = upcoming[index];
                                final queueIndex = upcomingStart + index;
                                return Material(
                                  key: ValueKey('${song.id}-$queueIndex'),
                                  color: Colors.transparent,
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: SongArtwork(song: song, width: 46, height: 46),
                                    ),
                                    title: Text(
                                      song.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    subtitle: Text(
                                      song.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          song.formattedDuration,
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            color: colors.onSurface.withValues(alpha: 0.5),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Remove from queue',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => liveController.removeQueuedSongAt(queueIndex),
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 19,
                                            color: colors.onSurface.withValues(alpha: 0.58),
                                          ),
                                        ),
                                        ReorderableDragStartListener(
                                          index: index,
                                          child: Icon(
                                            Icons.drag_handle_rounded,
                                            color: colors.onSurface.withValues(alpha: 0.48),
                                          ),
                                        ),
                                      ],
                                    ),
                                    onTap: () async {
                                      await liveController.playQueueIndex(queueIndex);
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showAddSongsToQueue(
    BuildContext context,
    MusicController controller,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (selectionContext) {
        final availableSongs = controller.allSongs;
        return SizedBox(
          height: MediaQuery.of(selectionContext).size.height * 0.68,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add to queue',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(selectionContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Add a song to the end or place it immediately next.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: availableSongs.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    indent: 76,
                    color: colors.onSurface.withValues(alpha: 0.07),
                  ),
                  itemBuilder: (context, index) {
                    final song = availableSongs[index];
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SongArtwork(song: song, width: 44, height: 44),
                        ),
                        title: Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Add to end of queue',
                              onPressed: () {
                                controller.addToQueue(song);
                                Navigator.pop(selectionContext);
                              },
                              icon: Icon(Icons.add_rounded, color: colors.primary),
                            ),
                            IconButton(
                              tooltip: 'Play next',
                              onPressed: () {
                                controller.addNextInQueue(song);
                                Navigator.pop(selectionContext);
                              },
                              icon: Icon(Icons.redo_rounded, color: colors.secondary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showVolume(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
          child: Consumer<MusicController>(
            builder: (context, controller, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Volume',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.volume_down_rounded),
                    Expanded(
                      child: Slider(
                        value: controller.volume.clamp(0.0, 1.0).toDouble(),
                        onChanged: controller.setVolume,
                      ),
                    ),
                    const Icon(Icons.volume_up_rounded),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPlaybackSpeed(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const rates = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Consumer<MusicController>(
        builder: (context, liveController, _) {
          final currentRate = liveController.playbackRate;
          final currentLabel = currentRate == currentRate.roundToDouble()
              ? '${currentRate.toStringAsFixed(0)}x'
              : '${currentRate}x';

          return Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.onSurface.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(Icons.speed_rounded, color: colors.primary),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Playback speed',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Adjust how fast your music plays.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurface.withValues(alpha: 0.58),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        currentLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'SPEED',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w900,
                    color: colors.onSurface.withValues(alpha: 0.58),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 9,
                  runSpacing: 10,
                  children: [
                    for (final rate in rates)
                      ChoiceChip(
                        label: Text(
                          rate == rate.roundToDouble()
                              ? '${rate.toStringAsFixed(0)}x'
                              : '${rate}x',
                        ),
                        selected: (currentRate - rate).abs() < 0.001,
                        onSelected: (selected) async {
                          if (!selected) return;
                          final applied =
                              await liveController.setPlaybackRate(rate);
                          if (!applied) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not change playback speed on this device.',
                                  ),
                                ),
                              );
                            }
                            return;
                          }
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '1x is normal speed. Changes remain active when the next song starts.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface.withValues(alpha: 0.58),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showCrossfadeSettings(BuildContext context, MusicController controller) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      showDragHandle: true,
      builder: (sheetContext) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final accent = Theme.of(context).colorScheme.primary;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.compare_arrows_rounded, color: accent),
                      const SizedBox(width: 10),
                      Text(
                        'Crossfade',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Blend the end of one song into the beginning of the next.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.68),
                        ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable crossfade'),
                    subtitle: const Text('Songs overlap instead of stopping between tracks.'),
                    value: controller.crossfadeEnabled,
                    activeColor: accent,
                    onChanged: controller.setCrossfadeEnabled,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Transition duration',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [3, 5, 8, 10].map((seconds) {
                      final selected =
                          controller.crossfadeDuration.inSeconds == seconds;
                      return ChoiceChip(
                        label: Text('${seconds}s'),
                        selected: selected,
                        onSelected: controller.crossfadeEnabled
                            ? (_) => controller.setCrossfadeDuration(
                                  Duration(seconds: seconds),
                                )
                            : null,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    controller.crossfadeEnabled
                        ? 'Crossfade is active for automatic queue transitions. Manual Next and Previous remain immediate.'
                        : 'Crossfade is off. Your songs will use the normal playback transition.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.58),
                        ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSleepTimer(BuildContext context, MusicController controller) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const presets = [5, 10, 15, 30, 45, 60, 90];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Consumer<MusicController>(
          builder: (context, liveController, _) {
            final active = liveController.isSleepTimerActive;
            final remainingLabel =
                liveController.sleepTimerEndsAfterCurrentSong
                    ? 'After this song'
                    : _formatTime(liveController.sleepTimerRemaining);

            return Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.bedtime_rounded,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sleep timer',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Choose when playback should stop.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurface.withValues(alpha: 0.58),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (active) ...[
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.timer_outlined, color: colors.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Timer active',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  remainingLabel,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => liveController.cancelSleepTimer(),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'STOP AFTER',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w900,
                      color: colors.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 9,
                    runSpacing: 9,
                    children: [
                      for (final minutes in presets)
                        ActionChip(
                          label: Text('$minutes min'),
                          onPressed: () {
                            liveController.startSleepTimer(
                              Duration(minutes: minutes),
                            );
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: liveController.currentSong == null
                          ? null
                          : () {
                              liveController
                                  .startSleepTimerAtEndOfCurrentSong();
                              Navigator.of(sheetContext).pop();
                            },
                      icon: const Icon(Icons.music_note_rounded),
                      label: const Text('At the end of this song'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAlbumArtwork({
    required SongInfo song,
    required double size,
    required Color accent,
  }) {
    final coverSize = size * 0.82;
    final discSize = size * 0.82;

    return SizedBox(
      width: size,
      height: size * 0.88,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 0,
            top: size * 0.025,
            child: AnimatedBuilder(
              animation: _vinylController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _vinylController.value * math.pi * 2,
                  child: child,
                );
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.square(discSize),
                  painter: _VinylDiscPainter(accent: accent),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: size * 0.045,
            child: AnimatedBuilder(
              animation: _visualiserController,
              builder: (context, child) {
                final pulse = 1 +
                    (math.sin(_visualiserController.value * math.pi) * 0.012);
                final glow = 0.20 +
                    (math.sin(_visualiserController.value * math.pi) * 0.12);

                return Transform.scale(
                  scale: pulse,
                  child: Container(
                    width: coverSize,
                    height: coverSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(
                            alpha: glow.clamp(0.12, 0.34).toDouble(),
                          ),
                          blurRadius: 32,
                          spreadRadius: 2,
                          offset: const Offset(0, 12),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.32),
                          blurRadius: 22,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: child,
                  ),
                );
              },
              child: Hero(
                tag: 'now-playing-art-${song.id}',
                child: Material(
                  color: Colors.transparent,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: SongArtwork(song: song, width: coverSize, height: coverSize),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Consumer<MusicController>(
      builder: (context, controller, _) {
        final song = controller.currentSong;
        if (song == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Text('No song is currently selected.'),
            ),
          );
        }

        _syncAnimations(controller.isPlaying, song.id);

        final duration = controller.duration > Duration.zero
            ? controller.duration
            : song.duration;
        final maxMs = math.max(duration.inMilliseconds, 1);

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 650),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: RepaintBoundary(
                    key: ValueKey('background-${song.id}'),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(
                            sigmaX: 28,
                            sigmaY: 28,
                          ),
                          child: SongArtwork(song: song, fit: BoxFit.cover),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(
                                  theme.scaffoldBackgroundColor,
                                  accent,
                                  0.38,
                                )!.withValues(alpha: 0.88),
                                theme.scaffoldBackgroundColor.withValues(
                                  alpha: 0.94,
                                ),
                                theme.scaffoldBackgroundColor,
                              ],
                              stops: const [0, 0.52, 1],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 7, 14, 4),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Minimise player',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 31,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'NOW PLAYING',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontSize: 11,
                                    letterSpacing: 2.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Playing from your music',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.60),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Queue',
                            onPressed: () => _showQueue(context, controller),
                            icon: const Icon(Icons.queue_music_rounded),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final artSize = math
                              .min(
                                constraints.maxWidth - 42,
                                constraints.maxHeight * 0.43,
                              )
                              .clamp(190.0, 330.0)
                              .toDouble();

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(22, 6, 22, 20),
                            child: Column(
                              children: [
                                const SizedBox(height: 8),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 520),
                                  switchInCurve: Curves.easeOutBack,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, animation) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: ScaleTransition(
                                        scale: Tween<double>(
                                          begin: 0.94,
                                          end: 1,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: KeyedSubtree(
                                    key: ValueKey('artwork-${song.id}'),
                                    child: _buildAlbumArtwork(
                                      song: song,
                                      size: artSize,
                                      accent: accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 26),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 320),
                                  transitionBuilder: (child, animation) =>
                                      FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.12),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  ),
                                  child: SizedBox(
                                    key: ValueKey('metadata-${song.id}'),
                                    width: double.infinity,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          song.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.headlineSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '${song.artist}  •  ${song.album}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.64),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: IconButton(
                                    tooltip: controller.isSongLiked(song)
                                        ? 'Remove from Liked Songs'
                                        : 'Add to Liked Songs',
                                    onPressed: () async {
                                      await controller.toggleSongLike(song);
                                    },
                                    icon: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 220),
                                      transitionBuilder: (child, animation) =>
                                          ScaleTransition(scale: animation, child: child),
                                      child: Icon(
                                        controller.isSongLiked(song)
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        key: ValueKey(controller.isSongLiked(song)),
                                        color: controller.isSongLiked(song)
                                            ? Colors.pinkAccent
                                            : theme.colorScheme.onSurface.withValues(alpha: 0.68),
                                        size: 27,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _AnimatedEqualizer(
                                  controller: _visualiserController,
                                  color: accent,
                                  active: controller.isPlaying,
                                  compact: false,
                                ),
                                const SizedBox(height: 8),
                                StreamBuilder<Duration>(
                                  stream: controller.positionStream,
                                  initialData: controller.position,
                                  builder: (context, snapshot) {
                                    final position =
                                        snapshot.data ?? controller.position;
                                    final safeValue = position.inMilliseconds
                                        .clamp(0, maxMs)
                                        .toDouble();

                                    return Column(
                                      children: [
                                        Slider(
                                          min: 0,
                                          max: maxMs.toDouble(),
                                          value: safeValue,
                                          onChanged: (value) => controller.seek(
                                            Duration(
                                              milliseconds: value.round(),
                                            ),
                                          ),
                                          activeColor: accent,
                                          inactiveColor: theme
                                              .colorScheme.onSurface
                                              .withValues(alpha: 0.18),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                _formatTime(position),
                                                style: theme.textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: theme
                                                      .colorScheme.onSurface
                                                      .withValues(alpha: 0.58),
                                                ),
                                              ),
                                              Text(
                                                _formatTime(duration),
                                                style: theme.textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: theme
                                                      .colorScheme.onSurface
                                                      .withValues(alpha: 0.58),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    IconButton(
                                      tooltip: 'Shuffle',
                                      onPressed: controller.toggleShuffle,
                                      icon: Icon(
                                        Icons.shuffle_rounded,
                                        color: controller.isShuffled
                                            ? accent
                                            : theme.colorScheme.onSurface
                                                .withValues(alpha: 0.65),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Previous',
                                      onPressed: controller.playPrevious,
                                      icon: const Icon(
                                        Icons.skip_previous_rounded,
                                        size: 39,
                                      ),
                                    ),
                                    Container(
                                      width: 70,
                                      height: 70,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accent,
                                        boxShadow: [
                                          BoxShadow(
                                            color: accent.withValues(
                                              alpha: 0.35,
                                            ),
                                            blurRadius: 24,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                      child: IconButton(
                                        tooltip: controller.isPlaying
                                            ? 'Pause'
                                            : 'Play',
                                        onPressed: controller.playPause,
                                        icon: AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          transitionBuilder: (child, animation) =>
                                              ScaleTransition(
                                            scale: animation,
                                            child: child,
                                          ),
                                          child: Icon(
                                            controller.isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            key: ValueKey(controller.isPlaying),
                                            color: Colors.black,
                                            size: 39,
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Next',
                                      onPressed: controller.playNext,
                                      icon: const Icon(
                                        Icons.skip_next_rounded,
                                        size: 39,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip:
                                          'Repeat: ${controller.repeatModeLabel}',
                                      onPressed: controller.cycleRepeatMode,
                                      icon: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Icon(
                                            Icons.repeat_rounded,
                                            color: controller.isRepeatOff
                                                ? theme.colorScheme.onSurface
                                                    .withValues(alpha: 0.65)
                                                : accent,
                                          ),
                                          if (controller.isRepeatOne)
                                            Positioned(
                                              right: -3,
                                              top: -4,
                                              child: Container(
                                                padding: const EdgeInsets.all(2),
                                                decoration: BoxDecoration(
                                                  color: accent,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Text(
                                                  '1',
                                                  style: TextStyle(
                                                    color: Colors.black,
                                                    fontSize: 8,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  alignment: WrapAlignment.spaceEvenly,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _showVolume(context),
                                      icon: const Icon(
                                        Icons.volume_up_rounded,
                                        size: 19,
                                      ),
                                      label: const Text('Volume'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showPlaybackSpeed(context),
                                      icon: const Icon(
                                        Icons.speed_rounded,
                                        size: 19,
                                      ),
                                      label: Text(
                                        controller.playbackRate ==
                                                controller.playbackRate
                                                    .roundToDouble()
                                            ? '${controller.playbackRate.toStringAsFixed(0)}x'
                                            : '${controller.playbackRate}x',
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showSleepTimer(context, controller),
                                      icon: Icon(
                                        Icons.bedtime_rounded,
                                        size: 19,
                                        color: controller.isSleepTimerActive
                                            ? accent
                                            : null,
                                      ),
                                      label: Text(
                                        controller.isSleepTimerActive
                                            ? (controller
                                                    .sleepTimerEndsAfterCurrentSong
                                                ? 'End of song'
                                                : _formatTime(controller
                                                    .sleepTimerRemaining))
                                            : 'Sleep',
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showCrossfadeSettings(context, controller),
                                      icon: Icon(
                                        Icons.compare_arrows_rounded,
                                        size: 19,
                                        color: controller.crossfadeEnabled ? accent : null,
                                      ),
                                      label: Text(
                                        controller.crossfadeEnabled
                                            ? 'Crossfade ${controller.crossfadeDuration.inSeconds}s'
                                            : 'Crossfade',
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showQueue(context, controller),
                                      icon: const Icon(
                                        Icons.queue_music_rounded,
                                        size: 19,
                                      ),
                                      label: const Text('Up Next'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => const VisualizerScreen(),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.equalizer_rounded,
                                        size: 19,
                                      ),
                                      label: const Text('Visualizer'),
                                    ),
                                    TextButton.icon(
                                      onPressed: controller.currentSong == null
                                          ? null
                                          : () {
                                              final song = controller.currentSong!;
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) => LyricsScreen(song: song),
                                                ),
                                              );
                                            },
                                      icon: const Icon(
                                        Icons.lyrics_rounded,
                                        size: 19,
                                      ),
                                      label: const Text('Lyrics'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'A little music, a better moment.',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.42),
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedEqualizer extends StatelessWidget {
  final Animation<double> controller;
  final Color color;
  final bool active;
  final bool compact;

  const _AnimatedEqualizer({
    required this.controller,
    required this.color,
    required this.active,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) {
    final height = compact ? 22.0 : 30.0;
    final width = compact ? 54.0 : 92.0;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return SizedBox(
          height: height,
          width: width,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(7, (index) {
              final phase = controller.value * math.pi * 2;
              final wave = math.sin(phase * (0.75 + index * 0.08) + index * 0.88)
                  .abs();
              final secondary = math.cos(phase * 0.55 + index * 0.62).abs();
              final barHeight = active
                  ? 5 + (wave * 0.72 + secondary * 0.28) * (height - 6)
                  : 4.0;

              return Container(
                width: compact ? 3.5 : 5,
                height: barHeight,
                margin: EdgeInsets.symmetric(horizontal: compact ? 1.5 : 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      color.withValues(alpha: 0.45),
                      color,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.22),
                            blurRadius: 7,
                          ),
                        ]
                      : null,
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _VinylDiscPainter extends CustomPainter {
  final Color accent;

  const _VinylDiscPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    final vinylPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFF35313D), Color(0xFF17151D), Color(0xFF08080B)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, vinylPaint);

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = Colors.white.withValues(alpha: 0.075);

    for (var index = 1; index <= 13; index++) {
      final grooveRadius = radius * (0.34 + index * 0.043);
      canvas.drawCircle(center, grooveRadius, groovePaint);
    }

    final labelRadius = radius * 0.23;
    final labelPaint = Paint()
      ..shader = RadialGradient(
        colors: [accent, Color.lerp(accent, Colors.black, 0.55)!],
      ).createShader(
        Rect.fromCircle(center: center, radius: labelRadius),
      );
    canvas.drawCircle(center, labelRadius, labelPaint);

    canvas.drawCircle(
      center,
      radius * 0.045,
      Paint()..color = const Color(0xFF08080B),
    );

    final shinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.91),
      -math.pi * 0.85,
      math.pi * 0.58,
      false,
      shinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _VinylDiscPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}
