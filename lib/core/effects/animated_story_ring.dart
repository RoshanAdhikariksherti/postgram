import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Instagram-style story ring with Postgram's official violet gradient.
///
/// When [hasUnseen] is true and [animate] is true, the gradient slowly rotates
/// (respecting [Motion.reduced]). Viewed stories show a clean muted hairline ring.
class AnimatedStoryRing extends StatefulWidget {
  const AnimatedStoryRing({
    super.key,
    required this.child,
    this.hasUnseen = true,
    this.isCloseFriends = false,
    this.isLive = false,
    this.animate = false,
    this.strokeWidth = 2.5,
    this.padding = 2.5,
  });

  final Widget child;
  final bool hasUnseen;
  final bool isCloseFriends;
  final bool isLive;
  final bool animate;
  final double strokeWidth;
  final double padding;

  @override
  State<AnimatedStoryRing> createState() => _AnimatedStoryRingState();
}

class _AnimatedStoryRingState extends State<AnimatedStoryRing>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _syncController() {
    final shouldRun = widget.animate &&
        (widget.hasUnseen || widget.isLive) &&
        !Motion.reduced(context);
    if (shouldRun && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 6),
      )..repeat();
    } else if (!shouldRun && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant AnimatedStoryRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.hasUnseen != widget.hasUnseen ||
        oldWidget.isLive != widget.isLive) {
      _syncController();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (!widget.hasUnseen && !widget.isLive) {
      return Container(
        padding: EdgeInsets.all(widget.padding),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: palette.border,
            width: widget.strokeWidth * 0.65,
          ),
        ),
        child: widget.child,
      );
    }

    final colors = widget.isLive
        ? const [Color(0xFFEF4444), PostgramColors.primaryViolet, Color(0xFFEC4899), Color(0xFFEF4444)]
        : widget.isCloseFriends
            ? const [Color(0xFF10B981), Color(0xFF34D399), Color(0xFF059669), Color(0xFF10B981)]
            : const [
                PostgramColors.primaryViolet,
                PostgramColors.accentPurple,
                PostgramColors.secondaryViolet,
                PostgramColors.primaryViolet,
              ];

    final controller = _controller;
    if (controller == null) {
      return _buildRing(colors, 0, palette.surface);
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) =>
          _buildRing(colors, controller.value * math.pi * 2, palette.surface),
    );
  }

  Widget _buildRing(List<Color> colors, double angle, Color innerBg) {
    return Container(
      padding: EdgeInsets.all(widget.strokeWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: colors,
          transform: GradientRotation(angle),
        ),
      ),
      child: Container(
        padding: EdgeInsets.all(widget.padding),
        decoration: BoxDecoration(
          color: innerBg,
          shape: BoxShape.circle,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Subtle pulsing indicator for live streams, active calls, or real-time online
/// presence. Stops pulsing under [Motion.reduced].
class LivePulseIndicator extends StatefulWidget {
  const LivePulseIndicator({
    super.key,
    this.color = const Color(0xFFEF4444),
    this.size = 10,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<LivePulseIndicator> createState() => _LivePulseIndicatorState();
}

class _LivePulseIndicatorState extends State<LivePulseIndicator>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _sync() {
    final run = widget.active && !Motion.reduced(context);
    if (run && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      )..repeat();
    } else if (!run && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant LivePulseIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    final controller = _controller;
    if (controller == null) return dot;

    return SizedBox(
      width: widget.size * 2.2,
      height: widget.size * 2.2,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1.0 + t * 1.1,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: (1 - t) * 0.45),
                  ),
                ),
              ),
              dot,
            ],
          );
        },
      ),
    );
  }
}
