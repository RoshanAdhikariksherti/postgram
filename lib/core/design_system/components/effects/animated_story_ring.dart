import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated story ring with progress indicator.
///
/// Shows a gradient ring around avatar indicating story availability.
/// Supports animated progress for viewing stories.
class AnimatedStoryRing extends StatefulWidget {
  const AnimatedStoryRing({
    super.key,
    required this.avatar,
    this.radius = 32,
    this.ringWidth = 3,
    this.gap = 2,
    this.progress = 0.0,
    this.hasUnviewed = true,
    this.colors,
    this.onTap,
    this.onLongPress,
    this.showProgress = false,
  });

  /// Avatar widget (typically CircleAvatar).
  final Widget avatar;

  /// Overall radius including ring.
  final double radius;

  /// Width of the ring stroke.
  final double ringWidth;

  /// Gap between avatar and ring.
  final double gap;

  /// Current progress (0.0 to 1.0).
  final double progress;

  /// Whether user has unviewed stories.
  final bool hasUnviewed;

  /// Custom gradient colors for the ring.
  final List<Color>? colors;

  /// Tap handler.
  final VoidCallback? onTap;

  /// Long press handler.
  final VoidCallback? onLongPress;

  /// Whether to show progress animation.
  final bool showProgress;

  @override
  State<AnimatedStoryRing> createState() => _AnimatedStoryRingState();
}

class _AnimatedStoryRingState extends State<AnimatedStoryRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  bool _pulseRunning = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _pulseRunning) {
      _pulseController.stop();
      _pulseRunning = false;
    } else if (!reduce && !_pulseRunning && widget.hasUnviewed) {
      _pulseController.repeat(reverse: true);
      _pulseRunning = true;
    }
  }

  @override
  void didUpdateWidget(AnimatedStoryRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduce = Motion.reduced(context);
    if (oldWidget.hasUnviewed != widget.hasUnviewed) {
      if (widget.hasUnviewed && !reduce) {
        _pulseController.repeat(reverse: true);
        _pulseRunning = true;
      } else if (!widget.hasUnviewed) {
        _pulseController.stop();
        _pulseRunning = false;
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final colors = widget.colors ??
        (widget.hasUnviewed
            ? [
                PostgramColors.primaryViolet,
                PostgramColors.accentPurple,
                PostgramColors.secondaryViolet,
              ]
            : [
                palette.border,
                palette.borderStrong,
              ]);

    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, _) {
          final pulse = widget.hasUnviewed ? _pulseController.value : 0.0;
          final pulseOpacity = 0.6 + 0.4 * (0.5 + 0.5 * math.sin(pulse * 2 * math.pi)).abs();

          return CustomPaint(
            painter: _StoryRingPainter(
              radius: widget.radius,
              ringWidth: widget.ringWidth,
              gap: widget.gap,
              progress: widget.showProgress ? widget.progress : (widget.hasUnviewed ? 1.0 : 0.0),
              colors: colors,
              pulse: pulse,
              pulseOpacity: pulseOpacity,
              hasUnviewed: widget.hasUnviewed,
            ),
            child: Padding(
              padding: EdgeInsets.all(widget.ringWidth + widget.gap),
              child: widget.avatar,
            ),
          );
        },
      ),
    );
  }
}

class _StoryRingPainter extends CustomPainter {
  _StoryRingPainter({
    required this.radius,
    required this.ringWidth,
    required this.gap,
    required this.progress,
    required this.colors,
    required this.pulse,
    required this.pulseOpacity,
    required this.hasUnviewed,
  });

  final double radius;
  final double ringWidth;
  final double gap;
  final double progress;
  final List<Color> colors;
  final double pulse;
  final double pulseOpacity;
  final bool hasUnviewed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = radius + ringWidth + gap;

    if (!hasUnviewed) {
      // Draw muted ring for viewed stories
      final paint = Paint()
        ..color = colors.length > 1 ? colors[1] : colors[0]
        ..strokeWidth = ringWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(center, outerRadius, paint);
      return;
    }

    // Draw background ring
    final bgPaint = Paint()
      ..color = colors[0].withValues(alpha: 0.15)
      ..strokeWidth = ringWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, outerRadius, bgPaint);

    // Draw progress ring
    if (progress > 0) {
      final progressPaint = Paint()
        ..shader = SweepGradient(
          colors: colors,
          startAngle: -math.pi / 2,
          endAngle: 3 * math.pi / 2,
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius))
        ..strokeWidth = ringWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: outerRadius),
        -math.pi / 2,
        progress * 2 * math.pi,
        false,
        progressPaint,
      );
    }

    // Draw pulsing glow ring
    if (hasUnviewed) {
      final glowPaint = Paint()
        ..color = colors[0].withValues(alpha: pulseOpacity * 0.3)
        ..strokeWidth = ringWidth + 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawCircle(center, outerRadius + 2, glowPaint);
    }
  }

  @override
  bool shouldRepaint(_StoryRingPainter old) =>
      old.radius != radius ||
      old.ringWidth != ringWidth ||
      old.gap != gap ||
      old.progress != progress ||
      old.colors != colors ||
      old.pulse != pulse ||
      old.pulseOpacity != pulseOpacity ||
      old.hasUnviewed != hasUnviewed;
}

/// Story ring with multiple segments for multiple stories.
class MultiStoryRing extends StatefulWidget {
  const MultiStoryRing({
    super.key,
    required this.avatar,
    this.radius = 32,
    this.ringWidth = 3,
    this.gap = 2,
    this.storyCount = 1,
    this.viewedCount = 0,
    this.colors,
    this.onTap,
  });

  final Widget avatar;
  final double radius;
  final double ringWidth;
  final double gap;
  final int storyCount;
  final int viewedCount;
  final List<Color>? colors;
  final VoidCallback? onTap;

  @override
  State<MultiStoryRing> createState() => _MultiStoryRingState();
}

class _MultiStoryRingState extends State<MultiStoryRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  @override
  void didUpdateWidget(MultiStoryRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewedCount != widget.viewedCount) {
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
    final palette = context.palette;
    final colors = widget.colors ??
        [
          PostgramColors.primaryViolet,
          PostgramColors.accentPurple,
          PostgramColors.secondaryViolet,
        ];

    final unviewedCount = (widget.storyCount - widget.viewedCount).clamp(0, widget.storyCount);
    final progress = widget.storyCount > 0 ? widget.viewedCount / widget.storyCount : 0.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _MultiStoryRingPainter(
              radius: widget.radius,
              ringWidth: widget.ringWidth,
              gap: widget.gap,
              storyCount: widget.storyCount,
              viewedCount: widget.viewedCount,
              colors: colors,
              progress: _controller.value * progress,
            ),
            child: Padding(
              padding: EdgeInsets.all(widget.ringWidth + widget.gap),
              child: widget.avatar,
            ),
          );
        },
      ),
    );
  }
}

class _MultiStoryRingPainter extends CustomPainter {
  _MultiStoryRingPainter({
    required this.radius,
    required this.ringWidth,
    required this.gap,
    required this.storyCount,
    required this.viewedCount,
    required this.colors,
    required this.progress,
  });

  final double radius;
  final double ringWidth;
  final double gap;
  final int storyCount;
  final int viewedCount;
  final List<Color> colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = radius + ringWidth + gap;

    if (storyCount <= 0) return;

    // Draw background ring segments
    final segmentAngle = 2 * math.pi / storyCount;
    final viewedAngle = segmentAngle * viewedCount * progress;

    // Background ring
    final bgPaint = Paint()
      ..color = colors[0].withValues(alpha: 0.1)
      ..strokeWidth = ringWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawCircle(center, outerRadius, bgPaint);

    // Draw viewed segments
    for (int i = 0; i < viewedCount; i++) {
      final startAngle = -math.pi / 2 + i * segmentAngle;
      final segmentPaint = Paint()
        ..shader = SweepGradient(
          colors: colors,
          startAngle: startAngle,
          endAngle: startAngle + segmentAngle,
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius))
        ..strokeWidth = ringWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: outerRadius),
        startAngle,
        segmentAngle * progress,
        false,
        segmentPaint,
      );
    }

    // Draw unviewed segments with pulsing
    final unviewedCount = storyCount - viewedCount;
    if (unviewedCount > 0) {
      final pulse = math.sin(DateTime.now().millisecondsSinceEpoch / 500) * 0.5 + 0.5;
      for (int i = viewedCount; i < storyCount; i++) {
        final startAngle = -math.pi / 2 + i * segmentAngle;
        final segmentPaint = Paint()
          ..color = colors[0].withValues(alpha: 0.3 + 0.3 * pulse)
          ..strokeWidth = ringWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt;

        canvas.drawArc(
          Rect.fromCircle(center: center, radius: outerRadius),
          startAngle,
          segmentAngle,
          false,
          segmentPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MultiStoryRingPainter old) =>
      old.radius != radius ||
      old.ringWidth != ringWidth ||
      old.gap != gap ||
      old.storyCount != storyCount ||
      old.viewedCount != viewedCount ||
      old.colors != colors ||
      old.progress != progress;
}

/// Compact story ring for list items.
class CompactStoryRing extends StatelessWidget {
  const CompactStoryRing({
    super.key,
    required this.avatar,
    this.radius = 18,
    this.ringWidth = 2,
    this.gap = 1,
    this.hasUnviewed = true,
    this.colors,
    this.onTap,
  });

  final Widget avatar;
  final double radius;
  final double ringWidth;
  final double gap;
  final bool hasUnviewed;
  final List<Color>? colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final colors = this.colors ??
        (hasUnviewed
            ? [
                PostgramColors.primaryViolet,
                PostgramColors.accentPurple,
              ]
            : [
                palette.border,
              ]);

    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: _CompactStoryRingPainter(
          radius: radius,
          ringWidth: ringWidth,
          gap: gap,
          colors: colors,
          hasUnviewed: hasUnviewed,
        ),
        child: Padding(
          padding: EdgeInsets.all(ringWidth + gap),
          child: avatar,
        ),
      ),
    );
  }
}

class _CompactStoryRingPainter extends CustomPainter {
  _CompactStoryRingPainter({
    required this.radius,
    required this.ringWidth,
    required this.gap,
    required this.colors,
    required this.hasUnviewed,
  });

  final double radius;
  final double ringWidth;
  final double gap;
  final List<Color> colors;
  final bool hasUnviewed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = radius + ringWidth + gap;

    if (!hasUnviewed) {
      final paint = Paint()
        ..color = colors[0]
        ..strokeWidth = ringWidth
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(center, outerRadius, paint);
      return;
    }

    final paint = Paint()
      ..shader = SweepGradient(
        colors: colors,
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius))
      ..strokeWidth = ringWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, outerRadius, paint);
  }

  @override
  bool shouldRepaint(_CompactStoryRingPainter old) =>
      old.radius != radius ||
      old.ringWidth != ringWidth ||
      old.gap != gap ||
      old.colors != colors ||
      old.hasUnviewed != hasUnviewed;
}
