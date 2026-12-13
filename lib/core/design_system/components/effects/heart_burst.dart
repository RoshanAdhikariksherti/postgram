import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';

/// Double-tap heart burst with floating particles and center scaling.
///
/// Fires on `active` transition from false to true. Respects reduced motion.
class HeartBurst extends StatefulWidget {
  const HeartBurst({
    super.key,
    required this.active,
    required this.child,
    this.particleCount = 12,
    this.maxRadius = 40,
    this.colors = const [
      PostgramColors.primaryViolet,
      PostgramColors.accentPurple,
      Color(0xFFEC4899),
      Color(0xFFF43F5E),
    ],
  });

  final bool active;
  final Widget child;
  final int particleCount;
  final double maxRadius;
  final List<Color> colors;

  @override
  State<HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<HeartBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.emphasis,
  );

  @override
  void didUpdateWidget(HeartBurst oldWidget) {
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
                  painter: _HeartBurstPainter(
                    progress: _controller.value,
                    count: widget.particleCount,
                    maxRadius: widget.maxRadius,
                    colors: widget.colors,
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

class _HeartBurstPainter extends CustomPainter {
  _HeartBurstPainter({
    required this.progress,
    required this.count,
    required this.maxRadius,
    required this.colors,
  });

  final double progress;
  final int count;
  final double maxRadius;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);

    // Draw expanding ring
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * (1 - progress * 0.5)
      ..color = colors.first.withValues(alpha: 0.8 * fade);
    canvas.drawCircle(center, maxRadius * eased * 0.6, ringPaint);

    // Draw heart particles
    for (var i = 0; i < count; i++) {
      final angle = (2 * math.pi * i / count) - math.pi / 2;
      final distance = maxRadius * eased;
      final offset = center +
          Offset(math.cos(angle), math.sin(angle)) * distance;

      final color = colors[i % colors.length];
      final paint = Paint()..color = color.withValues(alpha: 0.9 * fade);

      // Draw small heart shape
      final path = _buildHeartPath(offset, 4.0 * (1 - progress * 0.3));
      canvas.drawPath(path, paint);
    }

    // Draw floating sparkles
    final sparklePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9 * fade);
    for (var i = 0; i < count ~/ 2; i++) {
      final angle = (2 * math.pi * i / (count ~/ 2)) + progress * math.pi;
      final distance = maxRadius * eased * 0.7;
      final offset = center +
          Offset(math.cos(angle), math.sin(angle)) * distance;
      canvas.drawCircle(offset, 1.5, sparklePaint);
    }
  }

  Path _buildHeartPath(Offset center, double size) {
    final path = Path();
    final halfSize = size / 2;
    path.moveTo(center.dx, center.dy + halfSize * 0.3);
    path.cubicTo(
      center.dx - halfSize,
      center.dy - halfSize * 0.5,
      center.dx - halfSize * 1.5,
      center.dy + halfSize * 0.5,
      center.dx,
      center.dy + size,
    );
    path.cubicTo(
      center.dx + halfSize * 1.5,
      center.dy + halfSize * 0.5,
      center.dx + halfSize,
      center.dy - halfSize * 0.5,
      center.dx,
      center.dy + halfSize * 0.3,
    );
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(_HeartBurstPainter old) =>
      old.progress != progress ||
      old.count != count ||
      old.maxRadius != maxRadius ||
      old.colors != colors;
}
