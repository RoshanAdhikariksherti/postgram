import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Morphing Floating Action Button that expands into a menu or sheet.
///
/// Transforms between FAB and expanded states with smooth animation.
/// Supports multiple expansion modes: menu, bottom sheet, full screen.
class MorphingFAB extends StatefulWidget {
  const MorphingFAB({
    super.key,
    required this.child,
    this.expandedChild,
    this.initialIcon = Icons.add_rounded,
    this.expandedIcon = Icons.close_rounded,
    this.backgroundColor,
    this.foregroundColor,
    this.expandedBackgroundColor,
    this.onPressed,
    this.onLongPress,
    this.shape = const CircleBorder(),
    this.expandedShape,
    this.elevation = 6,
    this.expandedElevation = 0,
    this.mini = false,
    this.tooltip,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.emphasized,
  });

  /// Child widget for collapsed state.
  final Widget child;

  /// Child widget for expanded state (optional).
  final Widget? expandedChild;

  /// Icon for collapsed state.
  final IconData initialIcon;

  /// Icon for expanded state.
  final IconData expandedIcon;

  /// Background color for collapsed state.
  final Color? backgroundColor;

  /// Foreground color for collapsed state.
  final Color? foregroundColor;

  /// Background color for expanded state.
  final Color? expandedBackgroundColor;

  /// Tap handler.
  final VoidCallback? onPressed;

  /// Long press handler.
  final VoidCallback? onLongPress;

  /// Shape for collapsed state.
  final ShapeBorder shape;

  /// Shape for expanded state.
  final ShapeBorder? expandedShape;

  /// Elevation for collapsed state.
  final double elevation;

  /// Elevation for expanded state.
  final double expandedElevation;

  /// Whether to use mini FAB size.
  final bool mini;

  /// Tooltip text.
  final String? tooltip;

  /// Animation duration.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  @override
  State<MorphingFAB> createState() => _MorphingFABState();
}

class _MorphingFABState extends State<MorphingFAB>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _scaleAnimation =
      Tween<double>(begin: 1.0, end: 0.8).animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.0, 0.5, curve: Curves.easeInOut),
        ),
      );

  late final Animation<double> _rotationAnimation = Tween<double>(
    begin: 0.0,
    end: 0.5,
  ).animate(CurvedAnimation(parent: _controller, curve: widget.animationCurve));

  late final Animation<double> _fadeAnimation =
      Tween<double>(begin: 1.0, end: 0.0).animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.0, 0.3, curve: Curves.easeOut),
        ),
      );

  bool _expanded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (Motion.reduced(context)) {
      setState(() => _expanded = !_expanded);
      widget.onPressed?.call();
      return;
    }

    if (_expanded) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
    setState(() => _expanded = !_expanded);
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bgColor = widget.backgroundColor ?? palette.brand;
    final fgColor = widget.foregroundColor ?? palette.onBrand;
    final expandedBgColor = widget.expandedBackgroundColor ?? palette.surface;
    final expandedFgColor = palette.textPrimary;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final isAnimating = _controller.isAnimating;

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Expanded content
            if (_expanded || isAnimating)
              FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                  CurvedAnimation(
                    parent: _controller,
                    curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
                  ),
                ),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.8, end: 1.0).animate(
                    CurvedAnimation(
                      parent: _controller,
                      curve: const Interval(
                        0.3,
                        1.0,
                        curve: Curves.easeOutBack,
                      ),
                    ),
                  ),
                  child:
                      widget.expandedChild ??
                      _DefaultExpandedContent(
                        onClose: _toggle,
                        foregroundColor: expandedFgColor,
                      ),
                ),
              ),
            // FAB button
            Transform.scale(
              scale: _scaleAnimation.value,
              child: Transform.rotate(
                angle: _rotationAnimation.value * 2 * 3.14159,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: FloatingActionButton(
                    onPressed: _toggle,
                    mini: widget.mini,
                    elevation: _expanded
                        ? widget.expandedElevation
                        : widget.elevation,
                    backgroundColor: _expanded ? expandedBgColor : bgColor,
                    foregroundColor: _expanded ? expandedFgColor : fgColor,
                    shape: _expanded && widget.expandedShape != null
                        ? widget.expandedShape!
                        : widget.shape,
                    tooltip: widget.tooltip,
                    child: Icon(
                      _expanded ? widget.expandedIcon : widget.initialIcon,
                    ),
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

class _DefaultExpandedContent extends StatelessWidget {
  const _DefaultExpandedContent({
    required this.onClose,
    required this.foregroundColor,
  });

  final VoidCallback onClose;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onClose,
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Icon(Icons.close_rounded, color: foregroundColor, size: 28),
        ),
      ),
    );
  }
}

/// Morphing FAB with action menu.
class MorphingFABMenu extends StatefulWidget {
  const MorphingFABMenu({
    super.key,
    required this.actions,
    this.initialIcon = Icons.add_rounded,
    this.expandedIcon = Icons.close_rounded,
    this.backgroundColor,
    this.foregroundColor,
    this.direction = AxisDirection.up,
    this.spacing = 12,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.emphasized,
    this.onPressed,
  });

  /// List of menu actions.
  final List<FABMenuAction> actions;

  /// Icon for collapsed state.
  final IconData initialIcon;

  /// Icon for expanded state.
  final IconData expandedIcon;

  /// Background color.
  final Color? backgroundColor;

  /// Foreground color.
  final Color? foregroundColor;

  /// Direction in which menu expands.
  final AxisDirection direction;

  /// Spacing between action buttons.
  final double spacing;

  /// Animation duration.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  /// Tap handler for main FAB.
  final VoidCallback? onPressed;

  @override
  State<MorphingFABMenu> createState() => _MorphingFABMenuState();
}

class FABMenuAction {
  const FABMenuAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.heroTag,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? heroTag;
}

class _MorphingFABMenuState extends State<MorphingFABMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _rotationAnimation = Tween<double>(
    begin: 0.0,
    end: 0.5,
  ).animate(CurvedAnimation(parent: _controller, curve: widget.animationCurve));

  bool _expanded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (Motion.reduced(context)) {
      setState(() => _expanded = !_expanded);
      return;
    }

    if (_expanded) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bgColor = widget.backgroundColor ?? palette.brand;
    final fgColor = widget.foregroundColor ?? palette.onBrand;

    final actionWidgets = widget.actions.asMap().entries.map((entry) {
      final index = entry.key;
      final action = entry.value;
      return _FABMenuActionItem(
        action: action,
        index: index,
        total: widget.actions.length,
        direction: widget.direction,
        spacing: widget.spacing,
        animation: CurvedAnimation(
          parent: _controller,
          curve: Interval(
            (index / widget.actions.length) * 0.5,
            0.5 + (index / widget.actions.length) * 0.5,
            curve: widget.animationCurve,
          ),
        ),
        backgroundColor: action.backgroundColor,
        foregroundColor: action.foregroundColor,
      );
    }).toList();

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomRight,
      children: [
        // Action buttons
        ...actionWidgets,
        // Main FAB
        Positioned(
          bottom: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Transform.rotate(
                angle: _rotationAnimation.value * 2 * 3.14159,
                child: FloatingActionButton(
                  onPressed: _toggle,
                  backgroundColor: bgColor,
                  foregroundColor: fgColor,
                  heroTag: 'main_fab',
                  child: Icon(
                    _expanded ? widget.expandedIcon : widget.initialIcon,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FABMenuActionItem extends StatelessWidget {
  const _FABMenuActionItem({
    required this.action,
    required this.index,
    required this.total,
    required this.direction,
    required this.spacing,
    required this.animation,
    this.backgroundColor,
    this.foregroundColor,
  });

  final FABMenuAction action;
  final int index;
  final int total;
  final AxisDirection direction;
  final double spacing;
  final Animation<double> animation;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bgColor = backgroundColor ?? palette.card;
    final fgColor = foregroundColor ?? palette.textPrimary;

    // Calculate position based on direction
    double dx = 0, dy = 0;
    switch (direction) {
      case AxisDirection.up:
        dy = -(index + 1) * (56 + spacing);
        break;
      case AxisDirection.down:
        dy = (index + 1) * (56 + spacing);
        break;
      case AxisDirection.left:
        dx = -(index + 1) * (56 + spacing);
        break;
      case AxisDirection.right:
        dx = (index + 1) * (56 + spacing);
        break;
    }

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        if (animation.value == 0) return const SizedBox.shrink();

        final scale = Curves.easeOutBack.transform(animation.value);
        final opacity = animation.value;

        return Transform.translate(
          offset: Offset(dx * (1 - scale), dy * (1 - scale)),
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton.small(
                    onPressed: () {
                      action.onPressed();
                    },
                    heroTag: action.heroTag ?? 'fab_action_$index',
                    backgroundColor: bgColor,
                    foregroundColor: fgColor,
                    elevation: 4,
                    child: Icon(action.icon),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusFull,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      action.label,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: DesignTokens.fontCaption,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
