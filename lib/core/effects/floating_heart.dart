import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';

/// Immutable description of one floating heart.
class FloatingHeartData {
  const FloatingHeartData({
    required this.id,
    required this.left,
    required this.color,
  });

  /// Unique key within the parent's list (used for removal).
  final int id;

  /// Horizontal start position as a fraction of the available width (0..1).
  final double left;
  final Color color;
}

/// A heart that floats up from the bottom with a gentle side-to-side sway.
///
/// Calls [onDone] once when the animation finishes so the parent can remove
/// it. Place it inside a [Stack] that fills the area it should float across.
class FloatingHeart extends StatefulWidget {
  const FloatingHeart({super.key, required this.heart, required this.onDone});

  final FloatingHeartData heart;
  final VoidCallback onDone;

  @override
  State<FloatingHeart> createState() => _FloatingHeartState();
}

class _FloatingHeartState extends State<FloatingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(
          vsync: this,
          duration: Motion.emphasis + const Duration(milliseconds: 1100),
        )
        ..forward().whenComplete(() {
          if (mounted) widget.onDone();
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        final size = MediaQuery.sizeOf(context);
        final sway = math.sin(_c.value * math.pi * 3) * 28;
        // Clamp so sway never yields negative padding (invalid for Padding).
        final maxX = math.max(0.0, size.width - 40);
        final x =
            (widget.heart.left.clamp(0.0, 1.0) * (size.width - 60) + 10 + sway)
                .clamp(0.0, maxX);
        final y = math.max(0.0, size.height * 0.85 - t * size.height * 0.6);
        return Padding(
          padding: EdgeInsets.only(left: x, top: y),
          child: Opacity(
            opacity: (1 - _c.value).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 0.6 + 0.8 * math.min(t * 2, 1.0),
              child: Icon(Icons.favorite, color: widget.heart.color, size: 40),
            ),
          ),
        );
      },
    );
  }
}
