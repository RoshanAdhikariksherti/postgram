import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Audio frequency spectrum visualizer.
///
/// Displays frequency bands as vertical bars with smooth animations.
/// Can be used for music playback, voice visualization, or audio analysis.
class AudioSpectrum extends StatefulWidget {
  const AudioSpectrum({
    super.key,
    this.frequencies,
    this.bandCount = 32,
    this.barWidth = 4,
    this.spacing = 2,
    this.height = 80,
    this.color,
    this.gradientColors,
    this.animated = true,
    this.mirror = false,
    this.smoothing = 0.8,
  });

  /// Frequency band magnitudes (0.0 to 1.0).
  /// If null and animated=true, generates mock visualization.
  final List<double>? frequencies;

  /// Number of frequency bands.
  final int bandCount;

  /// Width of each bar.
  final double barWidth;

  /// Spacing between bars.
  final double spacing;

  /// Total height of the spectrum.
  final double height;

  /// Single color for bars.
  final Color? color;

  /// Gradient colors for bars (overrides color).
  final List<Color>? gradientColors;

  /// Whether to animate.
  final bool animated;

  /// Whether to mirror spectrum (up and down).
  final bool mirror;

  /// Smoothing factor for frequency transitions (0.0 to 1.0).
  final double smoothing;

  @override
  State<AudioSpectrum> createState() => _AudioSpectrumState();
}

class _AudioSpectrumState extends State<AudioSpectrum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  bool _running = false;
  late List<double> _displayFrequencies;
  late List<double> _smoothedFrequencies;

  @override
  void initState() {
    super.initState();
    _displayFrequencies = List.filled(widget.bandCount, 0.0);
    _smoothedFrequencies = List.filled(widget.bandCount, 0.0);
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
  void didUpdateWidget(AudioSpectrum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.frequencies != null && widget.frequencies!.isNotEmpty) {
      _updateFrequencies(widget.frequencies!);
    }
  }

  void _updateFrequencies(List<double> newFreqs) {
    // Resize if needed
    if (newFreqs.length != widget.bandCount) {
      newFreqs = _resizeFrequencies(newFreqs, widget.bandCount);
    }

    // Apply smoothing
    for (int i = 0; i < widget.bandCount; i++) {
      _smoothedFrequencies[i] = _smoothedFrequencies[i] * widget.smoothing +
          newFreqs[i] * (1 - widget.smoothing);
    }
    _displayFrequencies = List.from(_smoothedFrequencies);
  }

  List<double> _resizeFrequencies(List<double> source, int targetLength) {
    if (source.length == targetLength) return source;
    final result = List<double>.filled(targetLength, 0.0);
    for (int i = 0; i < targetLength; i++) {
      final sourceIndex = (i / targetLength * source.length).floor();
      result[i] = source[sourceIndex.clamp(0, source.length - 1)];
    }
    return result;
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
    final gradient = widget.gradientColors != null
        ? LinearGradient(
            colors: widget.gradientColors!,
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
          )
        : LinearGradient(
            colors: [
              color.withValues(alpha: 0.4),
              color,
            ],
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
          );

    if (widget.frequencies != null && widget.frequencies!.isNotEmpty) {
      return _buildSpectrum(_displayFrequencies, gradient);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (!widget.animated || _controller.isDismissed) {
          return _buildSpectrum(_displayFrequencies, gradient);
        }

        final progress = _controller.value;
        final frequencies = List.generate(widget.bandCount, (index) {
          // Create musical frequency-like pattern
          final baseFreq = index / widget.bandCount;
          final phase = progress * 4 * math.pi + baseFreq * 4 * math.pi;
          final envelope = math.exp(-baseFreq * 2);
          final noise = 0.3 * math.sin(phase * 7 + progress * 2 * math.pi).abs();
          final harmonic = 0.2 * math.sin(phase * 3).abs();
          return (envelope * (0.4 + 0.4 * math.sin(phase).abs() + noise + harmonic))
              .clamp(0.0, 1.0);
        });

        // Apply smoothing
        for (int i = 0; i < widget.bandCount; i++) {
          _smoothedFrequencies[i] = _smoothedFrequencies[i] * widget.smoothing +
              frequencies[i] * (1 - widget.smoothing);
        }

        return _buildSpectrum(_smoothedFrequencies, gradient);
      },
    );
  }

  Widget _buildSpectrum(List<double> frequencies, Gradient gradient) {
    final barWidgets = List.generate(widget.bandCount, (index) {
      final freq = index < frequencies.length ? frequencies[index] : 0.0;
      final barHeight = (freq * widget.height).clamp(2.0, widget.height);

      return Container(
        width: widget.barWidth,
        height: widget.mirror ? widget.height : barHeight,
        margin: EdgeInsets.symmetric(horizontal: widget.spacing / 2),
        child: widget.mirror
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      width: widget.barWidth,
                      decoration: BoxDecoration(
                        gradient: gradient,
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
                        gradient: gradient,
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
                    gradient: gradient,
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
        crossAxisAlignment: widget.mirror
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.end,
        children: barWidgets,
      ),
    );
  }
}

/// Circular audio spectrum (radial visualizer).
class CircularAudioSpectrum extends StatefulWidget {
  const CircularAudioSpectrum({
    super.key,
    this.frequencies,
    this.bandCount = 64,
    this.innerRadius = 40,
    this.maxOuterRadius = 80,
    this.barWidth = 2,
    this.color,
    this.gradientColors,
    this.animated = true,
    this.rotationSpeed = 0.1,
  });

  final List<double>? frequencies;
  final int bandCount;
  final double innerRadius;
  final double maxOuterRadius;
  final double barWidth;
  final Color? color;
  final List<Color>? gradientColors;
  final bool animated;
  final double rotationSpeed;

  @override
  State<CircularAudioSpectrum> createState() => _CircularAudioSpectrumState();
}

class _CircularAudioSpectrumState extends State<CircularAudioSpectrum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  bool _running = false;
  late List<double> _displayFrequencies;

  @override
  void initState() {
    super.initState();
    _displayFrequencies = List.filled(widget.bandCount, 0.0);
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
  void didUpdateWidget(CircularAudioSpectrum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.frequencies != null && widget.frequencies!.isNotEmpty) {
      _displayFrequencies = _resizeFrequencies(widget.frequencies!, widget.bandCount);
    }
  }

  List<double> _resizeFrequencies(List<double> source, int targetLength) {
    if (source.length == targetLength) return source;
    final result = List<double>.filled(targetLength, 0.0);
    for (int i = 0; i < targetLength; i++) {
      final sourceIndex = (i / targetLength * source.length).floor();
      result[i] = source[sourceIndex.clamp(0, source.length - 1)];
    }
    return result;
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
    final gradient = widget.gradientColors != null
        ? widget.gradientColors!
        : [
            color.withValues(alpha: 0.3),
            color,
          ];

    if (widget.frequencies != null && widget.frequencies!.isNotEmpty) {
      return SizedBox(
        width: widget.maxOuterRadius * 2,
        height: widget.maxOuterRadius * 2,
        child: CustomPaint(
          painter: _CircularSpectrumPainter(
            frequencies: _displayFrequencies,
            innerRadius: widget.innerRadius,
            maxOuterRadius: widget.maxOuterRadius,
            barWidth: widget.barWidth,
            gradient: gradient,
            rotation: 0,
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (!widget.animated || _controller.isDismissed) {
          return SizedBox(
            width: widget.maxOuterRadius * 2,
            height: widget.maxOuterRadius * 2,
            child: CustomPaint(
              painter: _CircularSpectrumPainter(
                frequencies: _displayFrequencies,
                innerRadius: widget.innerRadius,
                maxOuterRadius: widget.maxOuterRadius,
                barWidth: widget.barWidth,
                gradient: gradient,
                rotation: 0,
              ),
            ),
          );
        }

        final progress = _controller.value;
        final frequencies = List.generate(widget.bandCount, (index) {
          final baseFreq = index / widget.bandCount;
          final phase = progress * 8 * math.pi + baseFreq * 4 * math.pi;
          final envelope = math.exp(-baseFreq * 1.5);
          return (envelope * (0.3 + 0.5 * math.sin(phase).abs() + 0.2 * math.sin(phase * 5).abs()))
              .clamp(0.0, 1.0);
        });

        return SizedBox(
          width: widget.maxOuterRadius * 2,
          height: widget.maxOuterRadius * 2,
          child: CustomPaint(
            painter: _CircularSpectrumPainter(
              frequencies: frequencies,
              innerRadius: widget.innerRadius,
              maxOuterRadius: widget.maxOuterRadius,
              barWidth: widget.barWidth,
              gradient: gradient,
              rotation: progress * widget.rotationSpeed * 2 * math.pi,
            ),
          ),
        );
      },
    );
  }
}

class _CircularSpectrumPainter extends CustomPainter {
  _CircularSpectrumPainter({
    required this.frequencies,
    required this.innerRadius,
    required this.maxOuterRadius,
    required this.barWidth,
    required this.gradient,
    required this.rotation,
  });

  final List<double> frequencies;
  final double innerRadius;
  final double maxOuterRadius;
  final double barWidth;
  final List<Color> gradient;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final bandCount = frequencies.length;

    for (var i = 0; i < bandCount; i++) {
      final angle = (i / bandCount) * 2 * math.pi + rotation;
      final freq = frequencies[i].clamp(0.0, 1.0);
      final outerRadius = innerRadius + freq * (maxOuterRadius - innerRadius);

      final startOffset = Offset(
        center.dx + math.cos(angle) * innerRadius,
        center.dy + math.sin(angle) * innerRadius,
      );
      final endOffset = Offset(
        center.dx + math.cos(angle) * outerRadius,
        center.dy + math.sin(angle) * outerRadius,
      );

      final t = i / bandCount;
      final paint = Paint()
        ..color = Color.lerp(gradient[0], gradient[1], t)!
        ..strokeWidth = barWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(startOffset, endOffset, paint);
    }

    // Center circle
    final centerPaint = Paint()
      ..color = gradient[0].withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, innerRadius * 0.5, centerPaint);
  }

  @override
  bool shouldRepaint(_CircularSpectrumPainter old) =>
      old.frequencies != frequencies ||
      old.innerRadius != innerRadius ||
      old.maxOuterRadius != maxOuterRadius ||
      old.barWidth != barWidth ||
      old.gradient != gradient ||
      old.rotation != rotation;
}

/// Compact audio spectrum for list items or previews.
class CompactAudioSpectrum extends StatelessWidget {
  const CompactAudioSpectrum({
    super.key,
    this.frequencies,
    this.bandCount = 8,
    this.barWidth = 2,
    this.spacing = 1,
    this.height = 20,
    this.color,
    this.animated = false,
  });

  final List<double>? frequencies;
  final int bandCount;
  final double barWidth;
  final double spacing;
  final double height;
  final Color? color;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = this.color ?? palette.brand;
    final frequencies = this.frequencies ?? List.filled(bandCount, 0.3);

    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(bandCount, (index) {
          final freq = index < frequencies.length ? frequencies[index] : 0.0;
          final barHeight = (freq * height).clamp(1.0, height);

          return Container(
            width: barWidth,
            height: barHeight,
            margin: EdgeInsets.symmetric(horizontal: spacing / 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.4 + 0.6 * freq),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(barWidth / 2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
