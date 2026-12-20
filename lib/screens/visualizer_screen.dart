import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../music_controller.dart';
import '../song_data.dart';
import '../widgets/song_artwork.dart';

enum _VisualizerMode { spectrum, wave, orbit }

class VisualizerScreen extends StatefulWidget {
  const VisualizerScreen({super.key});

  @override
  State<VisualizerScreen> createState() => _VisualizerScreenState();
}

class _VisualizerScreenState extends State<VisualizerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  _VisualizerMode _mode = _VisualizerMode.spectrum;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _syncAnimation(bool isPlaying) {
    if (isPlaying && !_animationController.isAnimating) {
      _animationController.repeat();
    } else if (!isPlaying && _animationController.isAnimating) {
      _animationController.stop();
    }
  }

  String _formatTime(Duration value) {
    final seconds = value.inSeconds.clamp(0, 1 << 30);
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remainder = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainder';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;

    return Consumer<MusicController>(
      builder: (context, controller, _) {
        _syncAnimation(controller.isPlaying);
        final song = controller.currentSong;
        final duration = controller.duration > Duration.zero
            ? controller.duration
            : (song?.duration ?? Duration.zero);
        final maxMilliseconds = math.max(duration.inMilliseconds, 1);

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: const Text('Visualizer'),
            centerTitle: true,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      controller.isPlaying ? 'LIVE' : 'PAUSED',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: song == null
                ? const Center(child: Text('Play a song to use the visualizer.'))
                : LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: math.max(0.0, constraints.maxHeight - 38).toDouble(),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _SongHeader(song: song, accent: accent),
                              const SizedBox(height: 20),
                              Container(
                                height: math.min(
                                  340.0,
                                  math.max(230.0, constraints.maxHeight * 0.43),
                                ).toDouble(),
                                decoration: BoxDecoration(
                                  color: colors.surface.withValues(alpha: 0.68),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: colors.onSurface.withValues(alpha: 0.07),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      accent.withValues(alpha: 0.13),
                                      colors.surface.withValues(alpha: 0.76),
                                      const Color(0xFF09080D),
                                    ],
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(28),
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: _VisualizerPainter(
                                        animation: _animationController,
                                        mode: _mode,
                                        accent: accent,
                                        isPlaying: controller.isPlaying,
                                      ),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'VISUAL STYLE',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.7,
                                  fontWeight: FontWeight.w900,
                                  color: colors.onSurface.withValues(alpha: 0.55),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 9,
                                runSpacing: 8,
                                children: [
                                  _ModeChip(
                                    label: 'Spectrum',
                                    icon: Icons.equalizer_rounded,
                                    selected: _mode == _VisualizerMode.spectrum,
                                    onTap: () => setState(
                                      () => _mode = _VisualizerMode.spectrum,
                                    ),
                                  ),
                                  _ModeChip(
                                    label: 'Wave',
                                    icon: Icons.waves_rounded,
                                    selected: _mode == _VisualizerMode.wave,
                                    onTap: () => setState(
                                      () => _mode = _VisualizerMode.wave,
                                    ),
                                  ),
                                  _ModeChip(
                                    label: 'Orbit',
                                    icon: Icons.blur_circular_rounded,
                                    selected: _mode == _VisualizerMode.orbit,
                                    onTap: () => setState(
                                      () => _mode = _VisualizerMode.orbit,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              StreamBuilder<Duration>(
                                stream: controller.positionStream,
                                initialData: controller.position,
                                builder: (context, snapshot) {
                                  final position = snapshot.data ?? controller.position;
                                  final sliderValue = position.inMilliseconds
                                      .clamp(0, maxMilliseconds)
                                      .toDouble();
                                  return Column(
                                    children: [
                                      Slider(
                                        min: 0,
                                        max: maxMilliseconds.toDouble(),
                                        value: sliderValue,
                                        onChanged: (value) => controller.seek(
                                          Duration(milliseconds: value.round()),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 5),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              _formatTime(position),
                                              style: theme.textTheme.labelSmall,
                                            ),
                                            Text(
                                              _formatTime(duration),
                                              style: theme.textTheme.labelSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    tooltip: 'Previous',
                                    onPressed: controller.playPrevious,
                                    icon: const Icon(Icons.skip_previous_rounded),
                                    iconSize: 34,
                                  ),
                                  const SizedBox(width: 18),
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.28),
                                          blurRadius: 22,
                                        ),
                                      ],
                                    ),
                                    child: IconButton(
                                      tooltip: controller.isPlaying ? 'Pause' : 'Play',
                                      onPressed: controller.playPause,
                                      icon: Icon(
                                        controller.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.black,
                                        size: 36,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  IconButton(
                                    tooltip: 'Next',
                                    onPressed: controller.playNext,
                                    icon: const Icon(Icons.skip_next_rounded),
                                    iconSize: 34,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                controller.isPlaying
                                    ? 'Visualizer animation is running with playback.'
                                    : 'Press play to animate the visualizer.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurface.withValues(alpha: 0.55),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _SongHeader extends StatelessWidget {
  final SongInfo song;
  final Color accent;

  const _SongHeader({required this.song, required this.accent});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SongArtwork(song: song, width: 54, height: 54),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.graphic_eq_rounded, color: accent, size: 25),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      avatar: Icon(icon, size: 17),
      label: Text(label),
      selectedColor: accent.withValues(alpha: 0.20),
      side: BorderSide(
        color: selected ? accent.withValues(alpha: 0.65) : Colors.white12,
      ),
      labelStyle: TextStyle(
        color: selected ? accent : Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _VisualizerPainter extends CustomPainter {
  final Animation<double> animation;
  final _VisualizerMode mode;
  final Color accent;
  final bool isPlaying;

  _VisualizerPainter({
    required this.animation,
    required this.mode,
    required this.accent,
    required this.isPlaying,
  }) : super(repaint: animation);

  double _energy(double phase, int index) {
    if (!isPlaying) return 0.13;
    final a = math.sin(phase * (0.8 + index * 0.045) + index * 0.73).abs();
    final b = math.cos(phase * 0.57 + index * 0.39).abs();
    return 0.18 + (a * 0.65 + b * 0.35) * 0.82;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final shortest = math.min(size.width, size.height);
    final phase = animation.value * math.pi * 2;

    switch (mode) {
      case _VisualizerMode.spectrum:
        _paintSpectrum(canvas, size, phase);
        break;
      case _VisualizerMode.wave:
        _paintWave(canvas, size, phase);
        break;
      case _VisualizerMode.orbit:
        _paintOrbit(canvas, center, shortest, phase);
        break;
    }
  }

  void _paintSpectrum(Canvas canvas, Size size, double phase) {
    const count = 36;
    final gap = size.width * 0.009;
    final barWidth = (size.width * 0.78 - gap * (count - 1)) / count;
    final baseline = size.height * 0.76;
    final maxHeight = size.height * 0.57;
    final startX = (size.width - (barWidth * count + gap * (count - 1))) / 2;

    for (var i = 0; i < count; i++) {
      final distance = (i - (count - 1) / 2).abs() / (count / 2);
      final envelope = 0.42 + (1 - distance) * 0.58;
      final height = (maxHeight * _energy(phase, i) * envelope)
          .clamp(5.0, maxHeight)
          .toDouble();
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(startX + i * (barWidth + gap), baseline - height, barWidth, height),
        Radius.circular(barWidth),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            accent.withValues(alpha: 0.28),
            accent,
            Color.lerp(accent, Colors.white, 0.38)!,
          ],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, paint);
    }
    final linePaint = Paint()
      ..color = accent.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width * 0.10, baseline + 10),
      Offset(size.width * 0.90, baseline + 10),
      linePaint,
    );
  }

  void _paintWave(Canvas canvas, Size size, double phase) {
    final centerY = size.height * 0.51;
    final amplitudes = [0.20, 0.13, 0.075];
    final opacities = [0.90, 0.52, 0.28];
    for (var layer = 0; layer < amplitudes.length; layer++) {
      final path = Path();
      for (var step = 0; step <= 120; step++) {
        final x = size.width * step / 120;
        final progress = step / 120;
        final envelope = math.pow(math.sin(progress * math.pi), 0.72).toDouble();
        final y = centerY + math.sin(progress * math.pi * 4 + phase * (1 + layer * 0.14) + layer)
            * size.height * amplitudes[layer] * envelope * (isPlaying ? 1 : 0.12);
        if (step == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4 - layer * 0.7
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: opacities[layer]);
      canvas.drawPath(path, paint);
    }
    final glow = Paint()
      ..color = accent.withValues(alpha: 0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22);
    canvas.drawCircle(Offset(size.width / 2, centerY), size.width * 0.16, glow);
  }

  void _paintOrbit(Canvas canvas, Offset center, double shortest, double phase) {
    final baseRadius = shortest * 0.18;
    for (var ring = 0; ring < 4; ring++) {
      final radius = baseRadius + ring * shortest * 0.075;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring == 0 ? 3 : 1.2
        ..color = accent.withValues(alpha: 0.66 - ring * 0.12);
      canvas.drawCircle(center, radius, paint);
    }

    final pulse = isPlaying ? 1 + math.sin(phase) * 0.08 : 1.0;
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [Color.lerp(accent, Colors.white, 0.25)!, accent, accent.withValues(alpha: 0.15)],
      ).createShader(Rect.fromCircle(center: center, radius: baseRadius * pulse));
    canvas.drawCircle(center, baseRadius * pulse, corePaint);

    final orbitPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.88)
      ..style = PaintingStyle.fill;
    for (var i = 0; i < 12; i++) {
      final angle = (math.pi * 2 * i / 12) + phase * (isPlaying ? 0.45 : 0);
      final radius = baseRadius + shortest * (0.075 + (i % 3) * 0.075);
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawCircle(point, i % 3 == 0 ? 3.8 : 2.4, orbitPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VisualizerPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.accent != accent ||
        oldDelegate.isPlaying != isPlaying;
  }
}
