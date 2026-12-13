import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Shimmer loading container with customizable shape and animation.
///
/// Animated placeholder that sweeps a highlight across the container.
/// Used for skeleton loading states. Respects reduced motion.
class ShimmerContainer extends StatefulWidget {
  const ShimmerContainer({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 0,
    this.shape = BoxShape.rectangle,
    this.baseColor,
    this.highlightColor,
    this.duration = Motion.shimmerSweep,
    this.direction = Axis.horizontal,
    this.child,
  });

  final double? width;
  final double? height;
  final double borderRadius;
  final BoxShape shape;
  final Color? baseColor;
  final Color? highlightColor;
  final Duration duration;
  final Axis direction;
  final Widget? child;

  @override
  State<ShimmerContainer> createState() => _ShimmerContainerState();
}

class _ShimmerContainerState extends State<ShimmerContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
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
    final base = widget.baseColor ?? palette.skeleton;
    final highlight = widget.highlightColor ??
        Color.lerp(base, palette.surface, 0.55) ??
        base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _running ? _controller.value : 0.0;

        Widget shimmer;
        if (widget.direction == Axis.horizontal) {
          final center = -1.5 + 3.0 * t;
          shimmer = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment(center - 0.6, 0),
                end: Alignment(center + 0.6, 0),
                colors: [base, highlight, base],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          );
        } else {
          final center = -1.5 + 3.0 * t;
          shimmer = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment(0, center - 0.6),
                end: Alignment(0, center + 0.6),
                colors: [base, highlight, base],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          );
        }

        return Container(
          width: widget.width,
          height: widget.height,
          child: widget.shape == BoxShape.circle
              ? ClipOval(child: shimmer)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  child: shimmer,
                ),
        );
      },
    );
  }
}

/// Shimmer text placeholder for multiline text.
class ShimmerText extends StatefulWidget {
  const ShimmerText({
    super.key,
    this.lines = 3,
    this.lineHeight = 1.4,
    this.fontSize,
    this.lineWidths,
    this.borderRadius = 4,
    this.spacing = 8,
    this.baseColor,
    this.highlightColor,
  });

  final int lines;
  final double lineHeight;
  final double? fontSize;
  final List<double>? lineWidths;
  final double borderRadius;
  final double spacing;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerText> createState() => _ShimmerTextState();
}

class _ShimmerTextState extends State<ShimmerText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.shimmerSweep,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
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
    final base = widget.baseColor ?? palette.skeleton;
    final highlight = widget.highlightColor ??
        Color.lerp(base, palette.surface, 0.55) ??
        base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _running ? _controller.value : 0.0;
        final center = -1.5 + 3.0 * t;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(widget.lines, (index) {
            final width = widget.lineWidths != null && index < widget.lineWidths!.length
                ? widget.lineWidths![index]
                : (index == widget.lines - 1 ? 0.6 : 1.0);

            return Padding(
              padding: EdgeInsets.only(bottom: index < widget.lines - 1 ? widget.spacing : 0),
              child: FractionallySizedBox(
                widthFactor: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    gradient: LinearGradient(
                      begin: Alignment(center - 0.6, 0),
                      end: Alignment(center + 0.6, 0),
                      colors: [base, highlight, base],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                  child: SizedBox(
                    height: widget.fontSize ?? DesignTokens.fontBody * widget.lineHeight,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Shimmer avatar placeholder.
class ShimmerAvatar extends StatefulWidget {
  const ShimmerAvatar({
    super.key,
    this.radius = 24,
    this.baseColor,
    this.highlightColor,
  });

  final double radius;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerAvatar> createState() => _ShimmerAvatarState();
}

class _ShimmerAvatarState extends State<ShimmerAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.shimmerSweep,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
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
    final base = widget.baseColor ?? palette.skeleton;
    final highlight = widget.highlightColor ??
        Color.lerp(base, palette.surface, 0.55) ??
        base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _running ? _controller.value : 0.0;
        final center = -1.5 + 3.0 * t;

        return Container(
          width: widget.radius * 2,
          height: widget.radius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment(center - 0.6, center - 0.6),
              end: Alignment(center + 0.6, center + 0.6),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Shimmer list item placeholder.
class ShimmerListItem extends StatefulWidget {
  const ShimmerListItem({
    super.key,
    this.height = 72,
    this.showAvatar = true,
    this.avatarRadius = 24,
    this.titleLines = 1,
    this.subtitleLines = 1,
    this.showTrailing = false,
    this.baseColor,
    this.highlightColor,
  });

  final double height;
  final bool showAvatar;
  final double avatarRadius;
  final int titleLines;
  final int subtitleLines;
  final bool showTrailing;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerListItem> createState() => _ShimmerListItemState();
}

class _ShimmerListItemState extends State<ShimmerListItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.shimmerSweep,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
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
    final base = widget.baseColor ?? palette.skeleton;
    final highlight = widget.highlightColor ??
        Color.lerp(base, palette.surface, 0.55) ??
        base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _running ? _controller.value : 0.0;
        final center = -1.5 + 3.0 * t;

        Widget shimmerLine(double height, {double? width}) {
          return FractionallySizedBox(
            widthFactor: width,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: LinearGradient(
                  begin: Alignment(center - 0.6, 0),
                  end: Alignment(center + 0.6, 0),
                  colors: [base, highlight, base],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
              child: SizedBox(height: height),
            ),
          );
          }

        return Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (widget.showAvatar) ...[
                Container(
                  width: widget.avatarRadius * 2,
                  height: widget.avatarRadius * 2,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment(center - 0.6, center - 0.6),
                      end: Alignment(center + 0.6, center + 0.6),
                      colors: [base, highlight, base],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < widget.titleLines; i++)
                      Padding(
                        padding: EdgeInsets.only(bottom: i < widget.titleLines - 1 ? 4 : 8),
                        child: shimmerLine(14, width: i == widget.titleLines - 1 ? 0.7 : 1.0),
                      ),
                    for (int i = 0; i < widget.subtitleLines; i++)
                      Padding(
                        padding: EdgeInsets.only(bottom: i < widget.subtitleLines - 1 ? 4 : 0),
                        child: shimmerLine(12, width: i == widget.subtitleLines - 1 ? 0.5 : 1.0),
                      ),
                  ],
                ),
              ),
              if (widget.showTrailing) ...[
                const SizedBox(width: 12),
                shimmerLine(20, width: 0.3),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Shimmer grid item placeholder.
class ShimmerGridItem extends StatefulWidget {
  const ShimmerGridItem({
    super.key,
    this.aspectRatio = 1.0,
    this.showImage = true,
    this.imageHeight,
    this.titleLines = 1,
    this.showAction = false,
    this.baseColor,
    this.highlightColor,
  });

  final double aspectRatio;
  final bool showImage;
  final double? imageHeight;
  final int titleLines;
  final bool showAction;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerGridItem> createState() => _ShimmerGridItemState();
}

class _ShimmerGridItemState extends State<ShimmerGridItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.shimmerSweep,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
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
    final base = widget.baseColor ?? palette.skeleton;
    final highlight = widget.highlightColor ??
        Color.lerp(base, palette.surface, 0.55) ??
        base;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _running ? _controller.value : 0.0;
        final center = -1.5 + 3.0 * t;

        Widget shimmerBlock(double height, {double? width}) {
          return FractionallySizedBox(
            widthFactor: width,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(
                  begin: Alignment(center - 0.6, 0),
                  end: Alignment(center + 0.6, 0),
                  colors: [base, highlight, base],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
              child: SizedBox(height: height),
            ),
          );
          }

        return AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showImage)
                Expanded(
                  flex: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      gradient: LinearGradient(
                        begin: Alignment(center - 0.6, center - 0.6),
                        end: Alignment(center + 0.6, center + 0.6),
                        colors: [base, highlight, base],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < widget.titleLines; i++)
                        Padding(
                          padding: EdgeInsets.only(bottom: i < widget.titleLines - 1 ? 4 : 0),
                          child: shimmerBlock(14, width: i == widget.titleLines - 1 ? 0.6 : 1.0),
                        ),
                      if (widget.showAction) ...[
                        const SizedBox(height: 8),
                        shimmerBlock(32, width: 0.4),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
