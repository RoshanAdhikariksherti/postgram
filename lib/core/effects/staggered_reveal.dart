import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';

/// Fades and lifts [child] into place once, after [index] * [step].
///
/// Use only for the first few items of a list or the first sections of a
/// screen. It plays on mount and never replays, so scrolling recycled rows
/// does not re-animate them. Under reduced motion the child is shown at once.
class StaggeredReveal extends StatefulWidget {
  const StaggeredReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 45),
    this.maxDelayIndex = 6,
  });

  final Widget child;

  /// Position of this item in its group. Items past [maxDelayIndex] share
  /// the same delay, so long lists do not wait.
  final int index;
  final Duration step;
  final int maxDelayIndex;

  @override
  State<StaggeredReveal> createState() => _StaggeredRevealState();
}

class _StaggeredRevealState extends State<StaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _controller,
    curve: Motion.standard,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    final delayIndex = widget.index.clamp(0, widget.maxDelayIndex);
    Future<void>.delayed(widget.step * delayIndex, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(_curved),
        child: widget.child,
      ),
    );
  }
}
