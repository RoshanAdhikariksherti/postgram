import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Compact engagement number, TikTok style (`1.2K`, `3.4M`).
String formatReelCount(int value) {
  if (value >= 1000000) {
    final v = value / 1000000;
    return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}M';
  }
  if (value >= 1000) {
    final v = value / 1000;
    return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}K';
  }
  return '$value';
}

/// Single-line sound label that scrolls only while the text overflows and the
/// reel is actually playing — the "original sound - @user" marquee.
class SoundMarquee extends StatefulWidget {
  const SoundMarquee({
    super.key,
    required this.text,
    this.playing = true,
    this.style = const TextStyle(fontSize: 12.5, color: Colors.white),
    this.onTap,
    this.iconSize = 13,
    this.iconColor = Colors.white,
  });

  final String text;
  final bool playing;
  final TextStyle style;
  final VoidCallback? onTap;
  final double iconSize;
  final Color iconColor;

  @override
  State<SoundMarquee> createState() => _SoundMarqueeState();
}

class _SoundMarqueeState extends State<SoundMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  static const double _gap = 48;

  /// Whether the current text is wider than the viewport.
  bool _shouldScroll = false;

  @override
  void initState() {
    super.initState();
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant SoundMarquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.playing != widget.playing) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    if (widget.playing && _shouldScroll) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.music_note_rounded,
            size: widget.iconSize,
            color: widget.iconColor,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _buildText(constraints.maxWidth),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildText(double maxWidth) {
    if (maxWidth <= 0) return const SizedBox.shrink();

    final style = widget.style;
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
    )..layout();
    final textWidth = painter.width;
    final height = math.max(painter.height, (style.fontSize ?? 13) * 1.5);

    final shouldScroll = textWidth > maxWidth + 1;
    if (_shouldScroll != shouldScroll) {
      _shouldScroll = shouldScroll;
      // Duration scales with distance travelled so the speed stays stable.
      _controller.duration = Duration(
        milliseconds: ((textWidth + _gap) / 34 * 1000).round().clamp(
          5200,
          16000,
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncPlayback();
      });
    }

    if (!shouldScroll) {
      return SizedBox(
        height: height,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final offset = -(_controller.value * (textWidth + _gap));
            return OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: double.infinity,
              child: Transform.translate(
                offset: Offset(offset, 0),
                child: child,
              ),
            );
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.text, maxLines: 1, style: style),
              const SizedBox(width: _gap),
              Text(widget.text, maxLines: 1, style: style),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular spinning album art used at the bottom of the reel action rail.
class SpinningSoundDisc extends StatefulWidget {
  const SpinningSoundDisc({
    super.key,
    this.imageUrl,
    this.spinning = true,
    this.size = 44,
    this.onTap,
  });

  final String? imageUrl;
  final bool spinning;
  final double size;
  final VoidCallback? onTap;

  @override
  State<SpinningSoundDisc> createState() => _SpinningSoundDiscState();
}

class _SpinningSoundDiscState extends State<SpinningSoundDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant SpinningSoundDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.imageUrl;
    final art = url != null && url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, __) => _fallbackArt(),
            errorWidget: (_, __, ___) => _fallbackArt(),
          )
        : _fallbackArt();

    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: RotationTransition(
          turns: _controller,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Vinyl body
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFF3A3050), Color(0xFF120E1E)],
                    stops: [0.62, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
              // Label / album art
              Padding(
                padding: EdgeInsets.all(widget.size * 0.11),
                child: ClipOval(child: SizedBox.expand(child: art)),
              ),
              // Spindle hole
              Container(
                width: widget.size * 0.15,
                height: widget.size * 0.15,
                decoration: BoxDecoration(
                  color: const Color(0xFF17121F),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackArt() => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF7C4DFF), Color(0xFFDB2777)],
      ),
    ),
    child: Icon(
      Icons.music_note_rounded,
      size: widget.size * 0.34,
      color: Colors.white,
    ),
  );
}
