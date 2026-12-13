import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated typing indicator with bouncing dots.
///
/// Shows three dots that animate in a wave pattern.
/// Respects reduced motion setting.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({
    super.key,
    this.dotColor,
    this.dotSize = 8,
    this.spacing = 4,
    this.showLabel = true,
    this.label = 'typing...',
  });

  final Color? dotColor;
  final double dotSize;
  final double spacing;
  final bool showLabel;
  final String label;

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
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
    final color = widget.dotColor ?? palette.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (index) {
                final delay = index * 0.15;
                final progress = (_controller.value - delay) % 1.0;
                final bounce = math.sin(progress * math.pi * 2);
                final translateY = -6 * bounce.abs() * (1 - progress * 0.3);
                final opacity = 0.4 + 0.6 * (1 - progress).clamp(0.0, 1.0);

                return Padding(
                  padding: EdgeInsets.only(right: index < 2 ? widget.spacing : 0),
                  child: Transform.translate(
                    offset: Offset(0, translateY),
                    child: Opacity(
                      opacity: opacity,
                      child: Container(
                        width: widget.dotSize,
                        height: widget.dotSize,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
        if (widget.showLabel) ...[
          const SizedBox(width: 8),
          Text(
            widget.label,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: DesignTokens.fontCaption,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

/// Compact typing indicator for chat list previews.
class CompactTypingIndicator extends StatefulWidget {
  const CompactTypingIndicator({
    super.key,
    this.dotColor,
    this.dotSize = 6,
  });

  final Color? dotColor;
  final double dotSize;

  @override
  State<CompactTypingIndicator> createState() => _CompactTypingIndicatorState();
}

class _CompactTypingIndicatorState extends State<CompactTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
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
    final color = widget.dotColor ?? palette.textMuted;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final delay = index * 0.2;
            final progress = (_controller.value - delay) % 1.0;
            final scale = 0.6 + 0.4 * (1 - (progress - 0.5).abs() * 2).clamp(0.0, 1.0);
            final opacity = 0.4 + 0.6 * scale;

            return Padding(
              padding: EdgeInsets.only(right: index < 2 ? 2 : 0),
              child: Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: widget.dotSize,
                    height: widget.dotSize,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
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

/// Typing indicator with user avatar and name.
class UserTypingIndicator extends StatefulWidget {
  const UserTypingIndicator({
    super.key,
    required this.userName,
    this.userAvatar,
    this.dotColor,
  });

  final String userName;
  final String? userAvatar;
  final Color? dotColor;

  @override
  State<UserTypingIndicator> createState() => _UserTypingIndicatorState();
}

class _UserTypingIndicatorState extends State<UserTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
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
    final dotColor = widget.dotColor ?? palette.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.userAvatar != null)
          CircleAvatar(
            radius: 14,
            backgroundImage: CachedNetworkImageProvider(widget.userAvatar!),
          )
        else
          CircleAvatar(
            radius: 14,
            backgroundColor: palette.brandSoft,
            child: Text(
              widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : '?',
              style: TextStyle(
                color: palette.brand,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return RichText(
                text: TextSpan(
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: DesignTokens.fontBodySm,
                  ),
                  children: [
                    TextSpan(
                      text: widget.userName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const TextSpan(text: ' '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final delay = index * 0.15;
                          final progress = (_controller.value - delay) % 1.0;
                          final bounce = math.sin(progress * math.pi * 2);
                          final translateY = -4 * bounce.abs() * (1 - progress * 0.3);
                          final opacity = 0.4 + 0.6 * (1 - progress).clamp(0.0, 1.0);

                          return Padding(
                            padding: EdgeInsets.only(right: index < 2 ? 2 : 0),
                            child: Transform.translate(
                              offset: Offset(0, translateY),
                              child: Opacity(
                                opacity: opacity,
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: dotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
