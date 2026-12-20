import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import '../screens/now_playing_screen.dart';
import 'press_scale.dart';
import 'song_artwork.dart';

/// A persistent mini player displayed above the main bottom navigation bar.
/// It is shared by all five main tabs and follows the active app theme.
class GlobalMiniPlayer extends StatelessWidget {
  const GlobalMiniPlayer({super.key});

  String _formatTime(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final surface = theme.colorScheme.surface;

    return Consumer<MusicController>(
      builder: (context, controller, _) {
        final song = controller.currentSong;

        return AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: song == null
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 7),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(17),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(17),
                      onTap: () {
                        Navigator.of(context).push(
                          PageRouteBuilder(
                            transitionDuration:
                                const Duration(milliseconds: 320),
                            reverseTransitionDuration:
                                const Duration(milliseconds: 260),
                            pageBuilder: (_, animation, secondaryAnimation) =>
                                const NowPlayingScreen(),
                            transitionsBuilder:
                                (_, animation, secondaryAnimation, child) {
                              final curved = CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOutCubic,
                              );
                              return FadeTransition(
                                opacity: curved,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.035),
                                    end: Offset.zero,
                                  ).animate(curved),
                                  child: child,
                                ),
                              );
                            },
                          ),
                        );
                      },
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color.lerp(surface, accent, 0.13)!,
                              surface,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.32),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.10),
                              blurRadius: 18,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 9, 8, 7),
                              child: Row(
                                children: [
                                  AnimatedSwitcher(
                                    duration:
                                        const Duration(milliseconds: 280),
                                    switchInCurve: Curves.easeOutBack,
                                    switchOutCurve: Curves.easeIn,
                                    transitionBuilder: (child, animation) {
                                      return FadeTransition(
                                        opacity: animation,
                                        child: ScaleTransition(
                                          scale: animation,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Hero(
                                      tag: 'now-playing-art-${song.id}',
                                      child: ClipRRect(
                                        key: ValueKey(song.id),
                                        borderRadius: BorderRadius.circular(10),
                                        child: SongArtwork(song: song, width: 43, height: 43),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          song.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: theme.colorScheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          song.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.62),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PressScale(
                                    pressedScale: 0.88,
                                    child: IconButton(
                                      tooltip: controller.isPlaying ? 'Pause' : 'Play',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: controller.playPause,
                                      icon: AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 180),
                                        transitionBuilder: (child, animation) {
                                          return ScaleTransition(
                                            scale: animation,
                                            child: child,
                                          );
                                        },
                                        child: Icon(
                                          controller.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          key: ValueKey(controller.isPlaying),
                                          color: accent,
                                          size: 29,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StreamBuilder<Duration>(
                              stream: controller.positionStream,
                              initialData: controller.position,
                              builder: (context, snapshot) {
                                final position = snapshot.data ?? Duration.zero;
                                final totalMs = controller.duration.inMilliseconds;
                                final progress = totalMs <= 0
                                    ? 0.0
                                    : (position.inMilliseconds / totalMs)
                                        .clamp(0.0, 1.0);

                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(9, 0, 9, 7),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: LinearProgressIndicator(
                                            value: progress,
                                            minHeight: 2.5,
                                            backgroundColor: theme
                                                .colorScheme.onSurface
                                                .withValues(alpha: 0.10),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${_formatTime(position)} / ${_formatTime(controller.duration)}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          fontSize: 9,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.55),
                                          fontFeatures: const [],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
