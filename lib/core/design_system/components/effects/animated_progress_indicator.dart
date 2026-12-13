import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated progress indicator with smooth value transitions.
///
/// Supports linear, circular, and step progress indicators.
/// Features animated value changes, color transitions, and multiple styles.
class AnimatedProgressIndicator extends StatefulWidget {
  const AnimatedProgressIndicator({
    super.key,
    required this.value,
    this.maxValue = 1.0,
    this.type = ProgressType.linear,
    this.height = 6,
    this.width,
    this.radius = 20,
    this.strokeWidth = 4,
    this.backgroundColor,
    this.progressColor,
    this.gradientColors,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.standard,
    this.showValue = false,
    this.valueStyle,
    this.semanticsLabel,
    this.semanticsValue,
  });

  /// Current progress value (0.0 to maxValue).
  final double value;

  /// Maximum value (default 1.0).
  final double maxValue;

  /// Progress indicator type.
  final ProgressType type;

  /// Height for linear progress.
  final double height;

  /// Width for linear progress (null = full width).
  final double? width;

  /// Radius for circular progress.
  final double radius;

  /// Stroke width for circular progress.
  final double strokeWidth;

  /// Background track color.
  final Color? backgroundColor;

  /// Progress color.
  final Color? progressColor;

  /// Gradient colors for progress.
  final List<Color>? gradientColors;

  /// Animation duration for value changes.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  /// Whether to show value label.
  final bool showValue;

  /// Style for value label.
  final TextStyle? valueStyle;

  /// Semantics label.
  final String? semanticsLabel;

  /// Semantics value.
  final String? semanticsValue;

  @override
  State<AnimatedProgressIndicator> createState() => _AnimatedProgressIndicatorState();

  /// Create a step progress indicator.
  static Widget steps({
    required int currentStep,
    required int totalSteps,
    double height = 6,
    Color? activeColor,
    Color? inactiveColor,
    Duration animationDuration = Motion.medium,
  }) {
    return StepProgressIndicator(
      currentStep: currentStep,
      totalSteps: totalSteps,
      height: height,
      activeColor: activeColor,
      inactiveColor: inactiveColor,
      animationDuration: animationDuration,
    );
  }
}

class _AnimatedProgressIndicatorState extends State<AnimatedProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _valueAnimation;
  double _previousValue = 0.0;

  @override
  void initState() {
    super.initState();
    _previousValue = widget.value.clamp(0.0, widget.maxValue);
    _valueAnimation = Tween<double>(
      begin: 0.0,
      end: _previousValue / widget.maxValue,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: widget.animationCurve,
    ));
    _controller.forward();
  }

  @override
  void didUpdateWidget(AnimatedProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value || oldWidget.maxValue != widget.maxValue) {
      final newValue = (widget.value / widget.maxValue).clamp(0.0, 1.0);
      _valueAnimation = Tween<double>(
        begin: _valueAnimation.value,
        end: newValue,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: widget.animationCurve,
      ));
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
    final progressColor = widget.progressColor ?? palette.brand;
    final bgColor = widget.backgroundColor ?? palette.border;

    return AnimatedBuilder(
      animation: _valueAnimation,
      builder: (context, _) {
        final animatedValue = _valueAnimation.value.clamp(0.0, 1.0);
        final percentage = (animatedValue * 100).round();

        switch (widget.type) {
          case ProgressType.linear:
            return _buildLinear(animatedValue, percentage, progressColor, bgColor);
          case ProgressType.circular:
            return _buildCircular(animatedValue, percentage, progressColor, bgColor);
          case ProgressType.indeterminate:
            return _buildIndeterminate(progressColor, bgColor);
        }
      },
    );
  }

  Widget _buildLinear(double value, int percentage, Color progressColor, Color bgColor) {
    final gradient = widget.gradientColors != null
        ? LinearGradient(
            colors: widget.gradientColors!,
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          )
        : null;

    return Semantics(
      label: widget.semanticsLabel ?? 'Progress',
      value: widget.semanticsValue ?? '$percentage%',
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(widget.height / 2),
        ),
        child: Stack(
          children: [
            FractionallySizedBox(
              widthFactor: value,
              child: Container(
                decoration: BoxDecoration(
                  gradient: gradient,
                  color: gradient == null ? progressColor : null,
                  borderRadius: BorderRadius.circular(widget.height / 2),
                ),
              ),
            ),
            if (widget.showValue)
              Center(
                child: Text(
                  '$percentage%',
                  style: widget.valueStyle ??
                      TextStyle(
                        color: Colors.white,
                        fontSize: DesignTokens.fontMicro,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircular(double value, int percentage, Color progressColor, Color bgColor) {
    final palette = context.palette;
    final gradient = widget.gradientColors != null
        ? SweepGradient(
            colors: widget.gradientColors!,
            startAngle: -3.14159 / 2,
            endAngle: 3 * 3.14159 / 2,
          )
        : null;

    return Semantics(
      label: widget.semanticsLabel ?? 'Progress',
      value: widget.semanticsValue ?? '$percentage%',
      child: SizedBox(
        width: widget.radius * 2,
        height: widget.radius * 2,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Background track
            SizedBox(
              width: widget.radius * 2,
              height: widget.radius * 2,
              child: CircularProgressIndicator(
                value: 1.0,
                strokeWidth: widget.strokeWidth,
                backgroundColor: bgColor,
                valueColor: AlwaysStoppedAnimation<Color>(bgColor),
              ),
            ),
            // Progress
            SizedBox(
              width: widget.radius * 2,
              height: widget.radius * 2,
              child: Transform.rotate(
                angle: -3.14159 / 2,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: widget.strokeWidth,
                  backgroundColor: Colors.transparent,
                  valueColor: gradient != null
                      ? null
                      : AlwaysStoppedAnimation<Color>(progressColor),
                  strokeCap: StrokeCap.round,
                ),
              ),
            ),
            // Gradient overlay for circular
            if (gradient != null)
              SizedBox(
                width: widget.radius * 2,
                height: widget.radius * 2,
                child: Transform.rotate(
                  angle: -3.14159 / 2,
                  child: CircularProgressIndicator(
                    value: value,
                    strokeWidth: widget.strokeWidth,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.transparent),
                    strokeCap: StrokeCap.round,
                  ),
                ),
              ),
            // Center content
            if (widget.showValue)
              Center(
                child: Text(
                  '$percentage%',
                  style: widget.valueStyle ??
                      TextStyle(
                        color: palette.textPrimary,
                        fontSize: DesignTokens.fontCaption,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndeterminate(Color progressColor, Color bgColor) {
    return Semantics(
      label: widget.semanticsLabel ?? 'Loading',
      child: widget.type == ProgressType.circular
          ? SizedBox(
              width: widget.radius * 2,
              height: widget.radius * 2,
              child: CircularProgressIndicator(
                strokeWidth: widget.strokeWidth,
                backgroundColor: bgColor,
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            )
          : LinearProgressIndicator(
              minHeight: widget.height,
              backgroundColor: bgColor,
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
    );
  }
}

enum ProgressType {
  linear,
  circular,
  indeterminate,
}

/// Step progress indicator for multi-step flows.
class StepProgressIndicator extends StatefulWidget {
  const StepProgressIndicator({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.height = 6,
    this.activeColor,
    this.inactiveColor,
    this.stepRadius = 16,
    this.connectorWidth = 2,
    this.animationDuration = Motion.medium,
    this.showLabels = false,
    this.stepLabels,
    this.labelStyle,
  });

  final int currentStep;
  final int totalSteps;
  final double height;
  final Color? activeColor;
  final Color? inactiveColor;
  final double stepRadius;
  final double connectorWidth;
  final Duration animationDuration;
  final bool showLabels;
  final List<String>? stepLabels;
  final TextStyle? labelStyle;

  @override
  State<StepProgressIndicator> createState() => _StepProgressIndicatorState();
}

class _StepProgressIndicatorState extends State<StepProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: widget.currentStep / (widget.totalSteps - 1).clamp(1, double.infinity),
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Motion.emphasized,
    ));
    _controller.forward();
  }

  @override
  void didUpdateWidget(StepProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentStep != widget.currentStep) {
      _progressAnimation = Tween<double>(
        begin: _progressAnimation.value,
        end: widget.currentStep / (widget.totalSteps - 1).clamp(1, double.infinity),
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Motion.emphasized,
      ));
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
    final activeColor = widget.activeColor ?? palette.brand;
    final inactiveColor = widget.inactiveColor ?? palette.border;

    return AnimatedBuilder(
      animation: _progressAnimation,
      builder: (context, _) {
        return Row(
          children: List.generate(widget.totalSteps, (index) {
            final isActive = index <= widget.currentStep;
            final isCurrent = index == widget.currentStep;
            final isLast = index == widget.totalSteps - 1;

            return Expanded(
              child: Row(
                children: [
                  // Step circle
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      double scale = 1.0;
                      if (isCurrent) {
                        scale = 1.0 + 0.2 * (1 - _progressAnimation.value);
                      }
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: widget.stepRadius,
                          height: widget.stepRadius,
                          decoration: BoxDecoration(
                            color: isActive ? activeColor : inactiveColor,
                            shape: BoxShape.circle,
                            border: isCurrent && !isActive
                                ? Border.all(color: activeColor, width: 2)
                                : null,
                            boxShadow: isActive
                                ? [
                                    BoxShadow(
                                      color: activeColor.withValues(alpha: 0.4),
                                      blurRadius: 8,
                                      spreadRadius: 2,
                                    ),
                                  ]
                                : null,
                          ),
                          child: isActive && index < widget.currentStep
                              ? Icon(
                                  Icons.check_rounded,
                                  size: widget.stepRadius * 0.6,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                  // Connector line
                  if (!isLast)
                    Expanded(
                      child: AnimatedBuilder(
                        animation: _progressAnimation,
                        builder: (context, _) {
                          final nextActive = index + 1 <= widget.currentStep;
                          final connectorProgress = index < widget.currentStep
                              ? 1.0
                              : (index == widget.currentStep
                                  ? _progressAnimation.value
                                  : 0.0);

                          return FractionallySizedBox(
                            widthFactor: connectorProgress,
                            alignment: Alignment.centerLeft,
                            child: Container(
                              height: widget.connectorWidth,
                              decoration: BoxDecoration(
                                color: nextActive ? activeColor : inactiveColor,
                                borderRadius: BorderRadius.circular(
                                    widget.connectorWidth / 2),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          }),
        );
      },
    );
  }
}

/// Circular step progress indicator.
class CircularStepProgress extends StatelessWidget {
  const CircularStepProgress({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.radius = 50,
    this.strokeWidth = 6,
    this.activeColor,
    this.inactiveColor,
    this.gapAngle = 0.1,
    this.showCenterContent = true,
    this.centerContent,
  });

  final int currentStep;
  final int totalSteps;
  final double radius;
  final double strokeWidth;
  final Color? activeColor;
  final Color? inactiveColor;
  final double gapAngle;
  final bool showCenterContent;
  final Widget? centerContent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeColor = this.activeColor ?? palette.brand;
    final inactiveColor = this.inactiveColor ?? palette.border;

    return SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Inactive segments
          ...List.generate(totalSteps, (index) {
            final isActive = index < currentStep;
            return Transform.rotate(
              angle: (index / totalSteps) * 2 * 3.14159,
              child: CustomPaint(
                size: Size(radius * 2, radius * 2),
                painter: _ArcPainter(
                  radius: radius,
                  strokeWidth: strokeWidth,
                  startAngle: -gapAngle / 2,
                  sweepAngle: (2 * 3.14159 / totalSteps) - gapAngle,
                  color: isActive ? activeColor : inactiveColor,
                  strokeCap: StrokeCap.round,
                ),
              ),
            );
          }),

          // Center content
          if (showCenterContent)
            centerContent ??
                Text(
                  '$currentStep/$totalSteps',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: DesignTokens.fontTitle,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.radius,
    required this.strokeWidth,
    required this.startAngle,
    required this.sweepAngle,
    required this.color,
    required this.strokeCap,
  });

  final double radius;
  final double strokeWidth;
  final double startAngle;
  final double sweepAngle;
  final Color color;
  final StrokeCap strokeCap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = strokeCap;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.startAngle != startAngle ||
      old.sweepAngle != sweepAngle ||
      old.color != color ||
      old.strokeCap != strokeCap;
}

/// Upload progress indicator with speed and time remaining.
class UploadProgressIndicator extends StatefulWidget {
  const UploadProgressIndicator({
    super.key,
    required this.bytesSent,
    required this.totalBytes,
    this.bytesPerSecond,
    this.showSpeed = true,
    this.showTimeRemaining = true,
    this.height = 8,
    this.activeColor,
    this.inactiveColor,
    this.animationDuration = Motion.medium,
  });

  final int bytesSent;
  final int totalBytes;
  final double? bytesPerSecond;
  final bool showSpeed;
  final bool showTimeRemaining;
  final double height;
  final Color? activeColor;
  final Color? inactiveColor;
  final Duration animationDuration;

  @override
  State<UploadProgressIndicator> createState() => _UploadProgressIndicatorState();
}

class _UploadProgressIndicatorState extends State<UploadProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
  );

  late final Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: widget.totalBytes > 0 ? widget.bytesSent / widget.totalBytes : 0.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Motion.emphasized,
    ));
    _controller.forward();
  }

  @override
  void didUpdateWidget(UploadProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bytesSent != widget.bytesSent ||
        oldWidget.totalBytes != widget.totalBytes) {
      _progressAnimation = Tween<double>(
        begin: _progressAnimation.value,
        end: widget.totalBytes > 0 ? widget.bytesSent / widget.totalBytes : 0.0,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Motion.emphasized,
      ));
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
    final activeColor = widget.activeColor ?? palette.brand;
    final inactiveColor = widget.inactiveColor ?? palette.border;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = widget.totalBytes > 0
            ? (widget.bytesSent / widget.totalBytes).clamp(0.0, 1.0)
            : 0.0;
        final animatedProgress = _progressAnimation.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Progress bar
            Container(
              height: widget.height,
              decoration: BoxDecoration(
                color: inactiveColor,
                borderRadius: BorderRadius.circular(widget.height / 2),
              ),
              child: FractionallySizedBox(
                widthFactor: animatedProgress,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(widget.height / 2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Stats row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_formatBytes(widget.bytesSent)} / ${_formatBytes(widget.totalBytes)}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: DesignTokens.fontCaption,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (widget.showSpeed && widget.bytesPerSecond != null)
                  Text(
                    '${_formatBytes(widget.bytesPerSecond!.round())}/s',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: DesignTokens.fontCaption,
                    ),
                  ),
                if (widget.showTimeRemaining && widget.bytesPerSecond != null && widget.bytesPerSecond! > 0)
                  Text(
                    _formatDuration(
                        (widget.totalBytes - widget.bytesSent) / widget.bytesPerSecond!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: DesignTokens.fontCaption,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatDuration(double seconds) {
    if (seconds < 60) return '${seconds.round()}s';
    if (seconds < 3600) return '${(seconds / 60).round()}m';
    return '${(seconds / 3600).round()}h';
  }
}
