import 'package:flutter/widgets.dart';
import 'package:postgram/core/motion/motion.dart';

/// Scales its child down while a pointer is pressed on it.
///
/// Uses a [Listener], so it observes pointers without entering the gesture
/// arena: taps, long presses and ink splashes of the child keep working.
/// Disabled controls (`enabled: false`) never scale.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = Motion.pressScale,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && _pressed;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: active ? widget.scale : 1.0,
        duration: Motion.of(context, Motion.instant),
        curve: Motion.standard,
        child: widget.child,
      ),
    );
  }
}
