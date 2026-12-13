import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';

/// Plays a one-shot particle burst around [child] when [active] turns true.
///
/// The burst is driven by real state: it fires on the `false -> true`
/// transition of [active] (e.g. `post.isLiked` becoming true), never on first
/// build, so recycled list items do not replay it while scrolling. It never
/// loops, ignores pointers, and is skipped entirely under reduced motion.
class ReactionBurst extends StatefulWidget {
  const ReactionBurst({
    super.key,
    required this.active,
    required this.child,
    this.particleCount = 6,
    this.radius = 26,
    this.color,
  });

  final bool active;
  final Widget child;
  final int particleCount;
  final double radius;

  /// Particle color. Defaults to the brand violet.
  final Color? color;

  @override
  State<ReactionBurst> createState() => _ReactionBurstState();
}

class _ReactionBurstState extends State<ReactionBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.emphasis,
  );

  @override
  void didUpdateWidget(ReactionBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (Motion.reduced(context)) return;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                if (_controller.isDismissed || _controller.isCompleted) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _BurstPainter(
                    progress: _controller.value,
                    count: widget.particleCount,
                    maxRadius: widget.radius,
                    color: widget.color ?? PostgramColors.primaryViolet,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.progress,
    required this.count,
    required this.maxRadius,
    required this.color,
  });

  final double progress;
  final int count;
  final double maxRadius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    final paint = Paint()..color = color.withValues(alpha: 0.9 * fade);
    final dot = 3.2 * (1 - progress * 0.5);

    for (var i = 0; i < count; i++) {
      final angle = (2 * math.pi * i / count) - math.pi / 2;
      final distance = maxRadius * eased;
      final offset =
          center + Offset(math.cos(angle), math.sin(angle)) * distance;
      canvas.drawCircle(offset, dot, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.progress != progress ||
      old.count != count ||
      old.color != color ||
      old.maxRadius != maxRadius;
}
