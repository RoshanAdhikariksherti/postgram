import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Three-dot animated typing indicator for real-time chat.
/// Stops animating under [Motion.reduced].
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({
    super.key,
    this.dotSize = 6,
    this.color,
  });

  final double dotSize;
  final Color? color;

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _sync() {
    final reduce = Motion.reduced(context);
    if (!reduce && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat();
    } else if (reduce && _controller != null) {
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
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dotColor = widget.color ?? context.palette.brand;
    final controller = _controller;

    if (controller == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (i) => Padding(
            padding: EdgeInsets.only(right: i < 2 ? 4 : 0),
            child: _Dot(size: widget.dotSize, color: dotColor),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (controller.value - i * 0.18) % 1.0;
            final wave = math.sin(phase * math.pi * 2).clamp(-1.0, 1.0);
            final dy = -3.0 * math.max(0.0, wave);
            final alpha = 0.45 + 0.55 * math.max(0.0, wave);
            return Padding(
              padding: EdgeInsets.only(right: i < 2 ? 4 : 0),
              child: Transform.translate(
                offset: Offset(0, dy),
                child: _Dot(
                  size: widget.dotSize,
                  color: dotColor.withValues(alpha: alpha),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Interactive audio/voice-note waveform bars driven by [progress] (`0..1`)
/// and [isPlaying] state.
class VoiceWaveform extends StatefulWidget {
  const VoiceWaveform({
    super.key,
    this.barCount = 24,
    this.progress = 0.0,
    this.isPlaying = false,
    this.height = 28,
    this.activeColor,
    this.inactiveColor,
  });

  final int barCount;
  final double progress;
  final bool isPlaying;
  final double height;
  final Color? activeColor;
  final Color? inactiveColor;

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _sync() {
    final run = widget.isPlaying && !Motion.reduced(context);
    if (run && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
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
  void didUpdateWidget(covariant VoiceWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _sync();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final active = widget.activeColor ?? palette.brand;
    final inactive = widget.inactiveColor ?? palette.border;
    final controller = _controller;

    Widget buildBars(double phase) {
      return SizedBox(
        height: widget.height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(widget.barCount, (i) {
            final base = 0.3 + 0.6 * ((math.sin(i * 1.35) + 1) / 2);
            final liveBoost = widget.isPlaying
                ? 0.25 * math.sin(phase * math.pi * 2 + i * 0.65)
                : 0.0;
            final factor = (base + liveBoost).clamp(0.2, 1.0);
            final filled = (i / widget.barCount) <= widget.progress;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: FractionallySizedBox(
                  heightFactor: factor,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: filled ? active : inactive,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      );
    }

    if (controller == null) return buildBars(0);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => buildBars(controller.value),
    );
  }
}
