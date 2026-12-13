import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Elastic button with spring-like press animation.
///
/// Scales down on press with elastic bounce back. Supports various
/// button types and customization options.
class ElasticButton extends StatefulWidget {
  const ElasticButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.minScale = 0.92,
    this.maxScale = 1.05,
    this.animationDuration = Motion.instant,
    this.animationCurve = Motion.emphasized,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
  });

  /// Callback when button is pressed.
  final VoidCallback? onPressed;

  /// Callback for long press.
  final VoidCallback? onLongPress;

  /// Callback for hover state changes.
  final ValueChanged<bool>? onHover;

  /// Callback for focus state changes.
  final ValueChanged<bool>? onFocusChange;

  /// Button style configuration.
  final ButtonStyle? style;

  /// Minimum scale on press.
  final double minScale;

  /// Maximum scale on hover (desktop).
  final double maxScale;

  /// Animation duration.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  /// Whether to enable haptic/audio feedback.
  final bool enableFeedback;

  /// Focus node for keyboard navigation.
  final FocusNode? focusNode;

  /// Whether to autofocus.
  final bool autofocus;

  /// Clip behavior.
  final Clip clipBehavior;

  /// Button content.
  final Widget child;

  @override
  State<ElasticButton> createState() => _ElasticButtonState();
}

class _ElasticButtonState extends State<ElasticButton> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = widget.style ?? ElevatedButton.styleFrom(
      backgroundColor: theme.colorScheme.primary,
      foregroundColor: theme.colorScheme.onPrimary,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      ),
      textStyle: TextStyle(
        fontSize: DesignTokens.fontBody,
        fontWeight: FontWeight.w600,
      ),
    );

    final effectiveScale = _pressed
        ? widget.minScale
        : (_hovered && !_pressed ? widget.maxScale : 1.0);

    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        widget.onFocusChange?.call(focused);
      },
      child: MouseRegion(
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onHover?.call(true);
        },
        onExit: (_) {
          setState(() => _hovered = false);
          widget.onHover?.call(false);
        },
        child: AnimatedScale(
          scale: effectiveScale,
          duration: widget.animationDuration,
          curve: widget.animationCurve,
          child: AnimatedContainer(
            duration: widget.animationDuration,
            curve: widget.animationCurve,
            transform: Matrix4.identity()..translateByVector3(Vector3(0.0, _pressed ? 2.0 : 0.0, 0.0)),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onPressed,
                onLongPress: widget.onLongPress,
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                onHover: (hovered) {
                  setState(() => _hovered = hovered);
                  widget.onHover?.call(hovered);
                },
                borderRadius: style.shape?.resolve({}) as BorderRadius? ??
                    BorderRadius.circular(DesignTokens.radiusFull),
                enableFeedback: widget.enableFeedback,
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                    gradient: style.backgroundColor?.resolve({}) != null
                        ? null
                        : LinearGradient(
                            colors: [
                              Theme.of(context).colorScheme.primary,
                              Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    boxShadow: _pressed
                        ? [
                            BoxShadow(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : _hovered
                            ? [
                                BoxShadow(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                  ),
                  child: Container(
                    padding: style.padding?.resolve({}) ??
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    alignment: Alignment.center,
                    child: DefaultTextStyle.merge(
                      style: style.textStyle?.resolve({}) ??
                          TextStyle(
                            fontSize: DesignTokens.fontBody,
                            fontWeight: FontWeight.w600,
                          ),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Elastic icon button with spring animation.
class ElasticIconButton extends StatefulWidget {
  const ElasticIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.onLongPress,
    this.onHover,
    this.tooltip,
    this.iconSize = 24,
    this.padding = const EdgeInsets.all(12),
    this.backgroundColor,
    this.foregroundColor,
    this.hoverColor,
    this.focusColor,
    this.splashColor,
    this.highlightColor,
    this.minScale = 0.85,
    this.maxScale = 1.1,
    this.animationDuration = Motion.instant,
    this.animationCurve = Motion.emphasized,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.none,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final String? tooltip;
  final IconData icon;
  final double iconSize;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? hoverColor;
  final Color? focusColor;
  final Color? splashColor;
  final Color? highlightColor;
  final double minScale;
  final double maxScale;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool enableFeedback;
  final FocusNode? focusNode;
  final bool autofocus;
  final AlignmentGeometry alignment;
  final Clip clipBehavior;

  @override
  State<ElasticIconButton> createState() => _ElasticIconButtonState();
}

class _ElasticIconButtonState extends State<ElasticIconButton> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveScale = _pressed
        ? widget.minScale
        : (_hovered && !_pressed ? widget.maxScale : 1.0);

    final bgColor = widget.backgroundColor ?? Colors.transparent;
    final fgColor = widget.foregroundColor ?? theme.colorScheme.onSurface;
    final hoverBg = widget.hoverColor ?? theme.colorScheme.primary.withValues(alpha: 0.1);
    final focusBg = widget.focusColor ?? theme.colorScheme.primary.withValues(alpha: 0.15);

    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: effectiveScale,
          duration: widget.animationDuration,
          curve: widget.animationCurve,
          child: AnimatedContainer(
            duration: widget.animationDuration,
            curve: widget.animationCurve,
            transform: Matrix4.identity()..translateByVector3(Vector3(0.0, _pressed ? 1.0 : 0.0, 0.0)),
            child: Material(
              color: _pressed
                  ? focusBg
                  : (_hovered ? hoverBg : bgColor),
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
              child: InkWell(
                onTap: widget.onPressed,
                onLongPress: widget.onLongPress,
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                onHover: (hovered) => setState(() => _hovered = hovered),
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                enableFeedback: widget.enableFeedback,
                splashColor: widget.splashColor,
                highlightColor: widget.highlightColor,
                child: Padding(
                  padding: widget.padding,
                  child: Icon(
                    widget.icon,
                    size: widget.iconSize,
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Elastic text button with spring animation.
class ElasticTextButton extends StatefulWidget {
  const ElasticTextButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.style,
    this.minScale = 0.95,
    this.maxScale = 1.02,
    this.animationDuration = Motion.instant,
    this.animationCurve = Motion.emphasized,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final ButtonStyle? style;
  final double minScale;
  final double maxScale;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool enableFeedback;
  final FocusNode? focusNode;
  final bool autofocus;
  final Widget child;

  @override
  State<ElasticTextButton> createState() => _ElasticTextButtonState();
}

class _ElasticTextButtonState extends State<ElasticTextButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = widget.style ?? TextButton.styleFrom(
      foregroundColor: theme.colorScheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      ),
      textStyle: TextStyle(
        fontSize: DesignTokens.fontBody,
        fontWeight: FontWeight.w600,
      ),
    );

    final effectiveScale = _pressed
        ? widget.minScale
        : (_hovered && !_pressed ? widget.maxScale : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: effectiveScale,
        duration: widget.animationDuration,
        curve: widget.animationCurve,
        child: TextButton(
          onPressed: widget.onPressed,
          onLongPress: widget.onLongPress,
          onHover: (hovered) {
            setState(() => _hovered = hovered);
            widget.onHover?.call(hovered);
          },
          style: style.copyWith(
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.pressed)) {
                return theme.colorScheme.primary.withValues(alpha: 0.1);
              }
              if (states.contains(WidgetState.hovered)) {
                return theme.colorScheme.primary.withValues(alpha: 0.05);
              }
              return null;
            }),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Elastic outlined button with spring animation.
class ElasticOutlinedButton extends StatefulWidget {
  const ElasticOutlinedButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.style,
    this.minScale = 0.95,
    this.maxScale = 1.02,
    this.animationDuration = Motion.instant,
    this.animationCurve = Motion.emphasized,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final ButtonStyle? style;
  final double minScale;
  final double maxScale;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool enableFeedback;
  final FocusNode? focusNode;
  final bool autofocus;
  final Widget child;

  @override
  State<ElasticOutlinedButton> createState() => _ElasticOutlinedButtonState();
}

class _ElasticOutlinedButtonState extends State<ElasticOutlinedButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = widget.style ?? OutlinedButton.styleFrom(
      foregroundColor: theme.colorScheme.primary,
      side: BorderSide(
        color: theme.colorScheme.primary,
        width: 1.5,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      ),
      textStyle: TextStyle(
        fontSize: DesignTokens.fontBody,
        fontWeight: FontWeight.w600,
      ),
    );

    final effectiveScale = _pressed
        ? widget.minScale
        : (_hovered && !_pressed ? widget.maxScale : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: effectiveScale,
        duration: widget.animationDuration,
        curve: widget.animationCurve,
        child: OutlinedButton(
          onPressed: widget.onPressed,
          onLongPress: widget.onLongPress,
          onHover: (hovered) {
            setState(() => _hovered = hovered);
            widget.onHover?.call(hovered);
          },
          style: style,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Elastic FAB with spring animation.
class ElasticFAB extends StatefulWidget {
  const ElasticFAB({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation = 6,
    this.focusElevation = 8,
    this.hoverElevation = 8,
    this.highlightElevation = 12,
    this.minScale = 0.9,
    this.maxScale = 1.05,
    this.animationDuration = Motion.instant,
    this.animationCurve = Motion.emphasized,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.shape = const CircleBorder(),
    this.tooltip,
    this.mini = false,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double elevation;
  final double focusElevation;
  final double hoverElevation;
  final double highlightElevation;
  final double minScale;
  final double maxScale;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool enableFeedback;
  final FocusNode? focusNode;
  final bool autofocus;
  final ShapeBorder shape;
  final String? tooltip;
  final bool mini;
  final Widget child;

  @override
  State<ElasticFAB> createState() => _ElasticFABState();
}

class _ElasticFABState extends State<ElasticFAB> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveScale = _pressed
        ? widget.minScale
        : (_hovered && !_pressed ? widget.maxScale : 1.0);
    final effectiveElevation = _pressed
        ? widget.highlightElevation
        : (_hovered || _focused ? widget.hoverElevation : widget.elevation);

    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: effectiveScale,
          duration: widget.animationDuration,
          curve: widget.animationCurve,
          child: AnimatedContainer(
            duration: widget.animationDuration,
            curve: widget.animationCurve,
            transform: Matrix4.identity()..translateByVector3(Vector3(0.0, _pressed ? 2.0 : 0.0, 0.0)),
            child: FloatingActionButton(
              onPressed: widget.onPressed,
              backgroundColor: widget.backgroundColor ?? theme.colorScheme.primary,
              foregroundColor: widget.foregroundColor ?? theme.colorScheme.onPrimary,
              elevation: effectiveElevation,
              focusElevation: widget.focusElevation,
              hoverElevation: widget.hoverElevation,
              highlightElevation: widget.highlightElevation,
              mini: widget.mini,
              shape: widget.shape,
              tooltip: widget.tooltip,
              enableFeedback: widget.enableFeedback,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Elastic toggle button (switch-like) with spring animation.
class ElasticToggle extends StatefulWidget {
  const ElasticToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.inactiveColor,
    this.activeIcon = Icons.check_rounded,
    this.inactiveIcon = Icons.close_rounded,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.emphasized,
    this.size = 48,
    this.enableFeedback = true,
    this.tooltip,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeColor;
  final Color? inactiveColor;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final Duration animationDuration;
  final Curve animationCurve;
  final double size;
  final bool enableFeedback;
  final String? tooltip;
  final String? semanticLabel;

  @override
  State<ElasticToggle> createState() => _ElasticToggleState();
}

class _ElasticToggleState extends State<ElasticToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _rotationAnimation = Tween<double>(
    begin: 0.0,
    end: 0.5,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: widget.animationCurve,
  ));

  late final Animation<double> _scaleAnimation = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.8), weight: 50),
    TweenSequenceItem(tween: Tween(begin: 0.8, end: 1.1), weight: 50),
  ]).animate(CurvedAnimation(
    parent: _controller,
    curve: widget.animationCurve,
  ));

  @override
  void initState() {
    super.initState();
    if (widget.value) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(ElasticToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.forward(from: 0).then((_) {
        if (widget.value) {
          _controller.value = 1.0;
        } else {
          _controller.value = 0.0;
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = widget.activeColor ?? theme.colorScheme.primary;
    final inactiveColor = widget.inactiveColor ?? theme.colorScheme.outline;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = _controller.value;
        final color = Color.lerp(inactiveColor, activeColor, progress)!;
        final icon = progress > 0.5 ? widget.activeIcon : widget.inactiveIcon;

        return Tooltip(
          message: widget.tooltip,
          child: Semantics(
            label: widget.semanticLabel ?? (widget.value ? 'On' : 'Off'),
            button: true,
            toggled: widget.value,
            child: GestureDetector(
              onTap: () {
                if (Motion.reduced(context)) {
                  widget.onChanged(!widget.value);
                  return;
                }
                _controller.forward(from: 0).then((_) {
                  widget.onChanged(!widget.value);
                });
              },
              child: AnimatedScale(
                scale: _scaleAnimation.value,
                duration: widget.animationDuration,
                curve: widget.animationCurve,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: Color.lerp(inactiveColor.withValues(alpha: 0.1),
                        activeColor.withValues(alpha: 0.1), progress),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.3),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Transform.rotate(
                    angle: _rotationAnimation.value * 2 * 3.14159,
                    child: Icon(
                      icon,
                      color: color,
                      size: widget.size * 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ));
      },
    );
  }
}
