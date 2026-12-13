import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated voice waveform for recording and playback.
///
/// Supports both live recording (with real audio levels) and playback
/// visualization with animated bars. Respects reduced motion.
class VoiceWaveform extends StatefulWidget {
  const VoiceWaveform({
    super.key,
    required this.levels,
    this.barCount = 20,
    this.barWidth = 3,
    this.spacing = 2,
    this.height = 40,
    this.color,
    this.animated = true,
    this.symmetric = true,
  });

  /// Audio levels for each bar (0.0 to 1.0).
  /// If empty and animated=true, generates mock levels.
  final List<double> levels;

  /// Number of bars in the waveform.
  final int barCount;

  /// Width of each bar.
  final double barWidth;

  /// Spacing between bars.
  final double spacing;

  /// Total height of the waveform.
  final double height;

  /// Bar color. Defaults to brand color.
  final Color? color;

  /// Whether to animate the bars.
  final bool animated;

  /// Whether to show symmetric waveform (up and down).
  final bool symmetric;

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  bool _running = false;
  late List<double> _displayLevels;

  @override
  void initState() {
    super.initState();
    _displayLevels = List.filled(widget.barCount, 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running && widget.animated) {
      _controller.repeat();
      _running = true;
    }
  }

  @override
  void didUpdateWidget(VoiceWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.levels.isNotEmpty) {
      _displayLevels = List.from(widget.levels);
      // Ensure correct length
      if (_displayLevels.length < widget.barCount) {
        _displayLevels.addAll(List.filled(widget.barCount - _displayLevels.length, 0.0));
      } else if (_displayLevels.length > widget.barCount) {
        _displayLevels = _displayLevels.sublist(0, widget.barCount);
      }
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
    final color = widget.color ?? palette.brand;

    if (widget.levels.isNotEmpty) {
      // Use provided levels
      return _buildWaveform(_displayLevels, color);
    }

    // Generate animated mock levels
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (!widget.animated || _controller.isDismissed) {
          return _buildWaveform(_displayLevels, color);
        }

        final progress = _controller.value;
        final levels = List.generate(widget.barCount, (index) {
          // Create a wave-like pattern
          final phase = (index / widget.barCount * 2 * math.pi) + progress * 4 * math.pi;
          final base = 0.3 + 0.4 * math.sin(phase).abs();
          final noise = 0.2 * math.sin(phase * 3 + progress * 2 * math.pi).abs();
          return (base + noise).clamp(0.0, 1.0);
        });

        return _buildWaveform(levels, color);
      },
    );
  }

  Widget _buildWaveform(List<double> levels, Color color) {
    final halfHeight = widget.height / 2;
    final barWidgets = List.generate(widget.barCount, (index) {
      final level = index < levels.length ? levels[index] : 0.0;
      final barHeight = (level * halfHeight).clamp(2.0, halfHeight);

      return Container(
        width: widget.barWidth,
        height: widget.symmetric ? widget.height : barHeight,
        margin: EdgeInsets.symmetric(horizontal: widget.spacing / 2),
        child: widget.symmetric
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      width: widget.barWidth,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.3 + 0.7 * level),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(widget.barWidth / 2),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: widget.barWidth,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.3 + 0.7 * level),
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(widget.barWidth / 2),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: widget.barWidth,
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.3 + 0.7 * level),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(widget.barWidth / 2),
                    ),
                  ),
                ),
              ),
      );
    });

    return SizedBox(
      height: widget.height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: widget.symmetric
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.end,
        children: barWidgets,
      ),
    );
  }
}

/// Circular voice waveform for recording button.
class CircularVoiceWaveform extends StatefulWidget {
  const CircularVoiceWaveform({
    super.key,
    required this.level,
    this.size = 60,
    this.maxRadius = 30,
    this.barCount = 24,
    this.color,
    this.animated = true,
  });

  /// Current audio level (0.0 to 1.0).
  final double level;

  /// Size of the circular waveform.
  final double size;

  /// Maximum radius of the bars.
  final double maxRadius;

  /// Number of bars around the circle.
  final int barCount;

  /// Bar color.
  final Color? color;

  /// Whether to animate.
  final bool animated;

  @override
  State<CircularVoiceWaveform> createState() => _CircularVoiceWaveformState();
}

class _CircularVoiceWaveformState extends State<CircularVoiceWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running && widget.animated) {
      _controller.repeat();
      _running = true;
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
    final color = widget.color ?? palette.brand;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _CircularWaveformPainter(
              level: widget.level,
              maxRadius: widget.maxRadius,
              barCount: widget.barCount,
              color: color,
              progress: widget.animated ? _controller.value : 0,
            ),
          ),
        );
      },
    );
  }
}

class _CircularWaveformPainter extends CustomPainter {
  _CircularWaveformPainter({
    required this.level,
    required this.maxRadius,
    required this.barCount,
    required this.color,
    required this.progress,
  });

  final double level;
  final double maxRadius;
  final int barCount;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = maxRadius * 0.5;
    final levelRadius = maxRadius * level;

    for (var i = 0; i < barCount; i++) {
      final angle = (i / barCount) * 2 * math.pi;
      final phase = angle + progress * 2 * math.pi;
      final variation = 0.15 * math.sin(phase * 3).abs();
      final barLength = (levelRadius * (1 + variation)).clamp(baseRadius, maxRadius);

      final startOffset = Offset(
        center.dx + math.cos(angle) * baseRadius,
        center.dy + math.sin(angle) * baseRadius,
      );
      final endOffset = Offset(
        center.dx + math.cos(angle) * barLength,
        center.dy + math.sin(angle) * barLength,
      );

      final paint = Paint()
        ..color = color.withValues(alpha: 0.4 + 0.6 * level)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(startOffset, endOffset, paint);
    }

    // Draw center circle
    final centerPaint = Paint()
      ..color = color.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, baseRadius * 0.6, centerPaint);
  }

  @override
  bool shouldRepaint(_CircularWaveformPainter old) =>
      old.level != level ||
      old.maxRadius != maxRadius ||
      old.barCount != barCount ||
      old.color != color ||
      old.progress != progress;
}

/// Voice waveform with duration display.
class VoiceWaveformWithDuration extends StatelessWidget {
  const VoiceWaveformWithDuration({
    super.key,
    required this.levels,
    required this.duration,
    this.isRecording = false,
    this.onCancel,
    this.onSend,
  });

  final List<double> levels;
  final Duration duration;
  final bool isRecording;
  final VoidCallback? onCancel;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VoiceWaveform(
          levels: levels,
          barCount: 30,
          barWidth: 3,
          spacing: 2,
          height: 60,
          color: isRecording ? palette.negative : palette.brand,
          animated: isRecording,
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (onCancel != null)
              TextButton.icon(
                onPressed: onCancel,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Cancel'),
                style: TextButton.styleFrom(
                  foregroundColor: palette.textSecondary,
                ),
              )
            else
              const SizedBox(width: 60),
            Text(
              _formatDuration(duration),
              style: TextStyle(
                color: isRecording ? palette.negative : palette.textPrimary,
                fontSize: DesignTokens.fontBody,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
            if (onSend != null)
              FilledButton.icon(
                onPressed: isRecording ? onSend : null,
                icon: Icon(isRecording ? Icons.send_rounded : Icons.mic_rounded, size: 18),
                label: Text(isRecording ? 'Send' : 'Record'),
                style: FilledButton.styleFrom(
                  backgroundColor: isRecording ? palette.brand : palette.negative,
                ),
              )
            else
              const SizedBox(width: 60),
          ],
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
