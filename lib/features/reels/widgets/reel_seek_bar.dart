import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// TikTok-style scrubber: a hairline progress track along the bottom edge that
/// grows a thumb and a time bubble while the viewer drags it.
class ReelSeekBar extends StatefulWidget {
  const ReelSeekBar({
    super.key,
    required this.controller,
    this.active = true,
    this.onScrubChanged,
    this.color = Colors.white,
    this.horizontalPadding = 12,
  });

  final VideoPlayerController controller;

  /// Only the page that owns [controller] accepts gestures.
  final bool active;

  /// Called with `true` when a drag starts and `false` when it ends so the
  /// host can suspend auto-advance while the user is scrubbing.
  final ValueChanged<bool>? onScrubChanged;

  final Color color;
  final double horizontalPadding;

  @override
  State<ReelSeekBar> createState() => _ReelSeekBarState();
}

class _ReelSeekBarState extends State<ReelSeekBar> {
  bool _dragging = false;
  Duration _dragPosition = Duration.zero;

  bool get _ready =>
      widget.controller.value.isInitialized &&
      widget.controller.value.duration > Duration.zero;

  Duration get _duration => widget.controller.value.duration;

  Duration get _position => _dragging
      ? _dragPosition
      : widget.controller.value.position;

  void _seekTo(double dx, double width) {
    if (!_ready || width <= 0) return;
    final fraction = (dx / width).clamp(0.0, 1.0);
    final target = _duration * fraction;
    setState(() => _dragPosition = target);
    widget.controller.seekTo(target);
  }

  void _beginDrag() {
    if (_dragging) return;
    widget.onScrubChanged?.call(true);
    setState(() {
      _dragging = true;
      _dragPosition = widget.controller.value.position;
    });
  }

  void _endDrag() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    widget.onScrubChanged?.call(false);
  }

  String _fmt(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) =>
            _buildBar(constraints.maxWidth - widget.horizontalPadding * 2),
      ),
    );
  }

  Widget _buildBar(double width) {
    if (width <= 0) return const SizedBox.shrink();
    final duration = _duration;
    final position = _position;
    final fraction = duration.inMilliseconds == 0
        ? 0.0
        : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    final trackHeight = _dragging ? 5.0 : 2.5;
    final playedWidth = width * fraction;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.active ? (details) => _seekTo(details.localPosition.dx, width) : null,
      onHorizontalDragStart: widget.active
          ? (details) {
              _beginDrag();
              _seekTo(details.localPosition.dx, width);
            }
          : null,
      onHorizontalDragUpdate: widget.active
          ? (details) => _seekTo(details.localPosition.dx, width)
          : null,
      onHorizontalDragEnd: widget.active ? (_) => _endDrag() : null,
      onHorizontalDragCancel: widget.active ? _endDrag : null,
      child: SizedBox(
        height: 32,
        width: width,
        child: Stack(
          alignment: Alignment.bottomLeft,
          children: [
            // Track
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: trackHeight,
              width: width,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(trackHeight),
              ),
            ),
            // Played portion
            AnimatedContainer(
              duration: _dragging
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              height: trackHeight,
              width: playedWidth.clamp(0.0, width),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(trackHeight),
              ),
            ),
            // Thumb + time bubble while dragging
            if (_dragging)
              Positioned(
                left: playedWidth.clamp(0.0, width),
                bottom: -1,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_fmt(position)} / ${_fmt(duration)}',
                          style: TextStyle(
                            color: widget.color,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: widget.color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
