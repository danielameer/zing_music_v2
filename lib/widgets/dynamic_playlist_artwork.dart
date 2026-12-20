import 'dart:io';

import 'package:flutter/material.dart';

/// A lightweight, generated playlist cover. Custom artwork takes priority;
/// otherwise a stable colour palette is derived from the playlist metadata.
/// Rotation is enabled only on the playlist detail screen to keep list views
/// inexpensive on lower-memory devices.
class DynamicPlaylistArtwork extends StatefulWidget {
  final String seed;
  final String? imagePath;
  final double size;
  final double radius;
  final bool animated;

  const DynamicPlaylistArtwork({
    super.key,
    required this.seed,
    this.imagePath,
    this.size = 72,
    this.radius = 14,
    this.animated = false,
  });

  @override
  State<DynamicPlaylistArtwork> createState() => _DynamicPlaylistArtworkState();
}

class _DynamicPlaylistArtworkState extends State<DynamicPlaylistArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  static const List<List<Color>> _palettes = [
    [Color(0xFF7C3AED), Color(0xFFEC4899)],
    [Color(0xFF312E81), Color(0xFF9333EA)],
    [Color(0xFFBE185D), Color(0xFFF973A8)],
    [Color(0xFF0F766E), Color(0xFF38BDF8)],
    [Color(0xFF4338CA), Color(0xFF06B6D4)],
    [Color(0xFF9A3412), Color(0xFFF59E0B)],
  ];

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    if (widget.animated) _rotationController.repeat();
  }

  @override
  void didUpdateWidget(covariant DynamicPlaylistArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animated && !_rotationController.isAnimating) {
      _rotationController.repeat();
    } else if (!widget.animated && _rotationController.isAnimating) {
      _rotationController.stop();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  int _paletteIndex() {
    var value = 0;
    for (final unit in widget.seed.codeUnits) {
      value = (value * 31 + unit) & 0x7fffffff;
    }
    return value % _palettes.length;
  }

  Widget _fallbackArtwork(List<Color> palette) {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -widget.size * 0.18,
            top: -widget.size * 0.20,
            child: Container(
              width: widget.size * 0.72,
              height: widget.size * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          Center(
            child: widget.animated
                ? RotationTransition(
                    turns: _rotationController,
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      size: widget.size * 0.43,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    Icons.graphic_eq_rounded,
                    size: widget.size * 0.43,
                    color: Colors.white,
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[_paletteIndex()];
    final path = widget.imagePath?.trim() ?? '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: path.isEmpty
            ? _fallbackArtwork(palette)
            : Image.file(
                File(path),
                width: widget.size,
                height: widget.size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallbackArtwork(palette),
              ),
      ),
    );
  }
}
