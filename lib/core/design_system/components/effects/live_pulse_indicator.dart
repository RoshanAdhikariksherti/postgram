import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated live indicator with pulsing dot and optional viewer count.
///
/// Used for live streaming, live audio rooms, and real-time features.
/// Respects reduced motion setting.
class LivePulseIndicator extends StatefulWidget {
  const LivePulseIndicator({
    super.key,
    this.viewerCount,
    this.size = 20,
    this.dotSize = 8,
    this.color,
    this.showViewerCount = true,
    this.viewerCountStyle,
    this.pulseColor,
  });

  /// Current viewer count to display.
  final int? viewerCount;

  /// Overall size of the indicator.
  final double size;

  /// Size of the pulsing dot.
  final double dotSize;

  /// Color of the "LIVE" text.
  final Color? color;

  /// Whether to show viewer count.
  final bool showViewerCount;

  /// Custom style for viewer count text.
  final TextStyle? viewerCountStyle;

  /// Custom pulse color. Defaults to red.
  final Color? pulseColor;

  @override
  State<LivePulseIndicator> createState() => _LivePulseIndicatorState();
}

class _LivePulseIndicatorState extends State<LivePulseIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LivePulseIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun = !Motion.reduced(context);
    if (shouldRun && !_running) {
      _controller.repeat(reverse: true);
      _running = true;
    } else if (!shouldRun && _running) {
      _controller.stop();
      _running = false;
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
    final textColor = widget.color ?? palette.onBrand;
    final pulseColor = widget.pulseColor ?? Colors.red;
    final safeSize = widget.size.isFinite
        ? widget.size.clamp(1.0, 1000.0).toDouble()
        : 20.0;
    final safeDotSize = widget.dotSize.isFinite
        ? widget.dotSize.clamp(0.0, safeSize).toDouble()
        : 8.0;
    final viewerTextStyle =
        widget.viewerCountStyle ??
        TextStyle(
          color: textColor,
          fontSize: DesignTokens.fontCaption,
          fontWeight: FontWeight.w600,
        );
    final viewerCount = widget.viewerCount == null
        ? null
        : (widget.viewerCount! < 0 ? 0 : widget.viewerCount!);
    final countLabel = viewerCount == null ? null : _formatCount(viewerCount);

    return Semantics(
      label: countLabel == null || !widget.showViewerCount
          ? 'Live'
          : 'Live, $countLabel viewers',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final pulseOpacity = 0.4 + 0.6 * _controller.value;
            final pulseScale = 0.8 + 0.4 * _controller.value;

            return SizedBox(
              height: safeSize,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pulsing dot
                    Transform.scale(
                      scale: pulseScale,
                      child: Container(
                        width: safeDotSize,
                        height: safeDotSize,
                        decoration: BoxDecoration(
                          color: pulseColor.withValues(alpha: pulseOpacity),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: pulseColor.withValues(
                                alpha: pulseOpacity * 0.5,
                              ),
                              blurRadius: 8 * pulseScale,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // LIVE text
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: textColor,
                        fontSize: DesignTokens.fontCaption,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (widget.showViewerCount && countLabel != null) ...[
                      const SizedBox(width: 6),
                      Text(countLabel, style: viewerTextStyle),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

/// Compact live indicator for app bars and list items.
class CompactLiveIndicator extends StatefulWidget {
  const CompactLiveIndicator({
    super.key,
    this.viewerCount,
    this.dotSize = 6,
    this.color,
  });

  final int? viewerCount;
  final double dotSize;
  final Color? color;

  @override
  State<CompactLiveIndicator> createState() => _CompactLiveIndicatorState();
}

class _CompactLiveIndicatorState extends State<CompactLiveIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant CompactLiveIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun = !Motion.reduced(context);
    if (shouldRun && !_running) {
      _controller.repeat(reverse: true);
      _running = true;
    } else if (!shouldRun && _running) {
      _controller.stop();
      _running = false;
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
    final textColor = widget.color ?? palette.onBrand;
    const pulseColor = Colors.red;
    final viewerCount = widget.viewerCount;
    final countLabel = viewerCount == null
        ? null
        : _formatCount(viewerCount < 0 ? 0 : viewerCount);

    return Semantics(
      label: countLabel == null ? 'Live' : 'Live, $countLabel viewers',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final pulseOpacity = 0.4 + 0.6 * _controller.value;

            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: widget.dotSize,
                    height: widget.dotSize,
                    decoration: BoxDecoration(
                      color: pulseColor.withValues(alpha: pulseOpacity),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      color: textColor,
                      fontSize: DesignTokens.fontMicro,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  if (countLabel != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      countLabel,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: DesignTokens.fontMicro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

/// Live badge for profile pictures and avatars.
class LiveBadge extends StatefulWidget {
  const LiveBadge({
    super.key,
    this.size = 16,
    this.position = BadgePosition.bottomRight,
    this.color,
  });

  final double size;
  final BadgePosition position;
  final Color? color;

  @override
  State<LiveBadge> createState() => _LiveBadgeState();
}

enum BadgePosition { topRight, topLeft, bottomRight, bottomLeft }

class _LiveBadgeState extends State<LiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun = !Motion.reduced(context);
    if (shouldRun && !_running) {
      _controller.repeat(reverse: true);
      _running = true;
    } else if (!shouldRun && _running) {
      _controller.stop();
      _running = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pulseColor = widget.color ?? Colors.red;
    final safeSize = widget.size.isFinite
        ? widget.size.clamp(0.0, 1000.0).toDouble()
        : 16.0;

    return Semantics(
      label: 'Live',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final pulseOpacity = 0.5 + 0.5 * _controller.value;

            return Container(
              width: safeSize,
              height: safeSize,
              decoration: BoxDecoration(
                color: pulseColor.withValues(alpha: pulseOpacity),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: pulseColor.withValues(alpha: pulseOpacity * 0.6),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Live ring indicator for story rings and profile avatars.
class LiveRingIndicator extends StatefulWidget {
  const LiveRingIndicator({
    super.key,
    required this.child,
    this.ringWidth = 3,
    this.gap = 2,
    this.color,
    this.animated = true,
  });

  final Widget child;
  final double ringWidth;
  final double gap;
  final Color? color;
  final bool animated;

  @override
  State<LiveRingIndicator> createState() => _LiveRingIndicatorState();
}

class _LiveRingIndicatorState extends State<LiveRingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LiveRingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun = widget.animated && !Motion.reduced(context);
    if (shouldRun && !_running) {
      _controller.repeat();
      _running = true;
    } else if (!shouldRun && _running) {
      _controller.stop();
      _running = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pulseColor = widget.color ?? Colors.red;
    final safeRingWidth = widget.ringWidth.isFinite
        ? widget.ringWidth.clamp(0.0, 1000.0).toDouble()
        : 3.0;
    final safeGap = widget.gap.isFinite
        ? widget.gap.clamp(0.0, 1000.0).toDouble()
        : 2.0;

    return Semantics(
      label: 'Live',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _LiveRingPainter(
                ringWidth: safeRingWidth,
                gap: safeGap,
                color: pulseColor,
                progress: widget.animated ? _controller.value : 0,
              ),
              child: Padding(
                padding: EdgeInsets.all(safeRingWidth + safeGap),
                child: widget.child,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LiveRingPainter extends CustomPainter {
  _LiveRingPainter({
    required this.ringWidth,
    required this.gap,
    required this.color,
    required this.progress,
  });

  final double ringWidth;
  final double gap;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const safeRingWidth = 3.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(0.0, size.shortestSide / 2 - safeRingWidth / 2);

    // Draw pulsing ring segments
    const segmentCount = 8;
    for (var i = 0; i < segmentCount; i++) {
      final angle = (i / segmentCount) * 2 * math.pi;
      final phase = angle + progress * 4 * math.pi;
      final opacity = (0.4 + 0.6 * math.sin(phase).abs()).clamp(0.0, 1.0);

      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..strokeWidth = safeRingWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final sweepAngle = (2 * math.pi / segmentCount) * 0.7;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        angle - sweepAngle / 2,
        sweepAngle,
        false,
        paint,
      );
    }

    // Draw solid background ring
    final bgPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..strokeWidth = safeRingWidth
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, bgPaint);
  }

  @override
  bool shouldRepaint(_LiveRingPainter old) =>
      old.ringWidth != ringWidth ||
      old.gap != gap ||
      old.color != color ||
      old.progress != progress;
}
