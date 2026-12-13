import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Smoothly expands/collapses long captions, bios, or descriptions.
class ExpandableText extends StatefulWidget {
  const ExpandableText({
    super.key,
    required this.text,
    this.maxLines = 3,
    this.style,
    this.moreLabel = 'See more',
    this.lessLabel = 'See less',
  });

  final String text;
  final int maxLines;
  final TextStyle? style;
  final String moreLabel;
  final String lessLabel;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textStyle = widget.style ?? Theme.of(context).textTheme.bodyMedium;

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: textStyle),
          maxLines: widget.maxLines,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);

        final overflows = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: Motion.of(context, Motion.medium),
              curve: Motion.standard,
              alignment: Alignment.topLeft,
              child: Text(
                widget.text,
                style: textStyle,
                maxLines: _expanded ? null : widget.maxLines,
                overflow:
                    _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ),
            if (overflows)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _expanded ? widget.lessLabel : widget.moreLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: palette.brand,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Elastic tactile button wrapper combining [PressScale] with optional
/// [HapticFeedback].
class ElasticButton extends StatelessWidget {
  const ElasticButton({
    super.key,
    required this.onTap,
    required this.child,
    this.enableHaptic = false,
    this.scale = Motion.pressScale,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool enableHaptic;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      enabled: onTap != null,
      scale: scale,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                if (enableHaptic) {
                  HapticFeedback.lightImpact();
                }
                onTap!();
              },
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }
}

/// Swipe-to-reply / swipe-to-dismiss wrapper with threshold haptic feedback.
class SwipeActionContainer extends StatefulWidget {
  const SwipeActionContainer({
    super.key,
    required this.child,
    this.onSwipeRight,
    this.onSwipeLeft,
    this.rightIcon = Icons.reply_rounded,
    this.leftIcon = Icons.delete_outline_rounded,
    this.triggerThreshold = 56,
  });

  final Widget child;
  final VoidCallback? onSwipeRight;
  final VoidCallback? onSwipeLeft;
  final IconData rightIcon;
  final IconData leftIcon;
  final double triggerThreshold;

  @override
  State<SwipeActionContainer> createState() => _SwipeActionContainerState();
}

class _SwipeActionContainerState extends State<SwipeActionContainer> {
  double _offset = 0;
  bool _triggered = false;

  void _onDragUpdate(DragUpdateDetails details) {
    final next = (_offset + details.delta.dx).clamp(
      widget.onSwipeLeft != null ? -84.0 : 0.0,
      widget.onSwipeRight != null ? 84.0 : 0.0,
    );
    if (!_triggered && next.abs() >= widget.triggerThreshold) {
      _triggered = true;
      HapticFeedback.selectionClick();
    } else if (_triggered && next.abs() < widget.triggerThreshold) {
      _triggered = false;
    }
    setState(() => _offset = next);
  }

  void _onDragEnd(DragEndDetails details) {
    if (_offset >= widget.triggerThreshold && widget.onSwipeRight != null) {
      widget.onSwipeRight!();
    } else if (_offset <= -widget.triggerThreshold &&
        widget.onSwipeLeft != null) {
      widget.onSwipeLeft!();
    }
    setState(() {
      _offset = 0;
      _triggered = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onHorizontalDragUpdate:
          (widget.onSwipeLeft != null || widget.onSwipeRight != null)
              ? _onDragUpdate
              : null,
      onHorizontalDragEnd: _onDragEnd,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_offset > 8)
            Positioned(
              left: 12,
              child: Opacity(
                opacity: (_offset / widget.triggerThreshold).clamp(0.0, 1.0),
                child: Icon(widget.rightIcon, color: palette.brand, size: 20),
              ),
            ),
          if (_offset < -8)
            Positioned(
              right: 12,
              child: Opacity(
                opacity:
                    (_offset.abs() / widget.triggerThreshold).clamp(0.0, 1.0),
                child: Icon(widget.leftIcon, color: palette.negative, size: 20),
              ),
            ),
          AnimatedContainer(
            duration: _offset == 0
                ? Motion.of(context, Motion.short)
                : Duration.zero,
            curve: Motion.standard,
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
