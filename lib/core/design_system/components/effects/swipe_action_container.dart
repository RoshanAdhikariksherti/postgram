import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Swipe action container with revealable actions.
///
/// Supports left and right swipe actions with customizable thresholds,
/// haptic feedback, and smooth animations. Respects reduced motion.
class SwipeActionContainer extends StatefulWidget {
  const SwipeActionContainer({
    super.key,
    required this.child,
    this.leftActions = const [],
    this.rightActions = const [],
    this.swipeThreshold = 0.3,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.standard,
    this.hapticFeedback = true,
    this.onSwipeStart,
    this.onSwipeEnd,
    this.backgroundColor,
    this.borderRadius,
    this.clipBehavior = Clip.antiAlias,
  });

  /// Main content widget.
  final Widget child;

  /// Actions revealed on left swipe (trailing edge).
  final List<SwipeAction> leftActions;

  /// Actions revealed on right swipe (leading edge).
  final List<SwipeAction> rightActions;

  /// Swipe threshold as fraction of action width to trigger.
  final double swipeThreshold;

  /// Animation duration.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  /// Whether to provide haptic feedback on action trigger.
  final bool hapticFeedback;

  /// Callback when swipe starts.
  final VoidCallback? onSwipeStart;

  /// Callback when swipe ends.
  final VoidCallback? onSwipeEnd;

  /// Background color of the container.
  final Color? backgroundColor;

  /// Border radius.
  final BorderRadius? borderRadius;

  /// Clip behavior.
  final Clip clipBehavior;

  @override
  State<SwipeActionContainer> createState() => _SwipeActionContainerState();
}

class SwipeAction {
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.iconSize = 24,
    this.fontSize = 12,
    this.autoDismiss = true,
    this.spacing = 4,
    this.minWidth = 80,
    this.flex = 1,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double iconSize;
  final double fontSize;
  final bool autoDismiss;
  final double spacing;
  final double minWidth;
  final int flex;
}

class _SwipeActionContainerState extends State<SwipeActionContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  double _dragOffset = 0.0;
  double _maxLeftDrag = 0.0;
  double _maxRightDrag = 0.0;
  SwipeDirection? _activeDirection;
  bool _actionTriggered = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _actionTriggered = false;
    widget.onSwipeStart?.call();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (Motion.reduced(context)) return;

    setState(() {
      _dragOffset += details.primaryDelta ?? 0;

      // Clamp drag offset
      if (_dragOffset > 0) {
        // Dragging right (revealing left actions)
        if (widget.leftActions.isNotEmpty) {
          _maxLeftDrag = _calculateMaxDrag(widget.leftActions);
          _dragOffset = _dragOffset.clamp(0.0, _maxLeftDrag);
          _activeDirection = SwipeDirection.right;
        } else {
          _dragOffset = 0.0;
        }
      } else {
        // Dragging left (revealing right actions)
        if (widget.rightActions.isNotEmpty) {
          _maxRightDrag = _calculateMaxDrag(widget.rightActions);
          _dragOffset = _dragOffset.clamp(-_maxRightDrag, 0.0);
          _activeDirection = SwipeDirection.left;
        } else {
          _dragOffset = 0.0;
        }
      }
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (Motion.reduced(context)) {
      _resetDrag();
      return;
    }

    final velocity = details.primaryVelocity ?? 0;
    final threshold = _getThreshold();

    bool shouldTrigger = false;
    if (_dragOffset > threshold && widget.leftActions.isNotEmpty) {
      shouldTrigger = true;
    } else if (_dragOffset < -threshold && widget.rightActions.isNotEmpty) {
      shouldTrigger = true;
    }

    if (shouldTrigger && velocity.abs() > 200) {
      // Fast swipe always triggers
      _triggerAction();
    } else if (shouldTrigger) {
      // Slow swipe triggers if past threshold
      _triggerAction();
    } else {
      _resetDrag();
    }

    widget.onSwipeEnd?.call();
  }

  double _getThreshold() {
    if (_activeDirection == SwipeDirection.right) {
      return _maxLeftDrag * widget.swipeThreshold;
    } else if (_activeDirection == SwipeDirection.left) {
      return _maxRightDrag * widget.swipeThreshold;
    }
    return 0;
  }

  double _calculateMaxDrag(List<SwipeAction> actions) {
    // Calculate total width of actions
    double width = 0;
    for (final action in actions) {
      width += action.minWidth;
    }
    return width + actions.length * 8; // spacing
  }

  void _triggerAction() {
    if (_actionTriggered) return;

    final actions = _activeDirection == SwipeDirection.right
        ? widget.leftActions
        : widget.rightActions;

    if (actions.isNotEmpty) {
      _actionTriggered = true;
      final action = actions.first; // Trigger first action
      action.onPressed();

      if (action.autoDismiss) {
        _resetDrag();
      }
    }
  }

  void _resetDrag() {
    _controller.forward(from: 0).then((_) {
      if (mounted) {
        setState(() {
          _dragOffset = 0.0;
          _activeDirection = null;
          _actionTriggered = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bgColor = widget.backgroundColor ?? palette.card;

    return GestureDetector(
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onHorizontalDragCancel: _resetDrag,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Left actions (revealed when dragging right)
              if (widget.leftActions.isNotEmpty && _dragOffset > 0)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: _dragOffset.clamp(0.0, _maxLeftDrag),
                  child: _buildActions(
                    widget.leftActions,
                    SwipeDirection.right,
                    Alignment.centerLeft,
                  ),
                ),

              // Right actions (revealed when dragging left)
              if (widget.rightActions.isNotEmpty && _dragOffset < 0)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: (-_dragOffset).clamp(0.0, _maxRightDrag),
                  child: _buildActions(
                    widget.rightActions,
                    SwipeDirection.left,
                    Alignment.centerRight,
                  ),
                ),

              // Main content
              Transform.translate(
                offset: Offset(_dragOffset, 0),
                child: Container(
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: widget.borderRadius,
                  ),
                  clipBehavior: widget.clipBehavior,
                  child: widget.child,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildActions(
    List<SwipeAction> actions,
    SwipeDirection direction,
    Alignment alignment,
  ) {
    return Row(
      mainAxisAlignment: direction == SwipeDirection.right
          ? MainAxisAlignment.start
          : MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: actions.map((action) {
        return Expanded(
          flex: action.flex,
          child: Material(
            color: action.backgroundColor ??
                (direction == SwipeDirection.right
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error),
            child: InkWell(
              onTap: () {
                action.onPressed();
                if (action.autoDismiss) _resetDrag();
              },
              child: Container(
                constraints: BoxConstraints(minWidth: action.minWidth),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      action.icon,
                      size: action.iconSize,
                      color: action.foregroundColor ?? Colors.white,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action.label,
                      style: TextStyle(
                        color: action.foregroundColor ?? Colors.white,
                        fontSize: action.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

enum SwipeDirection {
  left,
  right,
}

/// Swipeable list item with actions.
class SwipeableListItem extends StatelessWidget {
  const SwipeableListItem({
    super.key,
    required this.child,
    this.leadingActions = const [],
    this.trailingActions = const [],
    this.swipeThreshold = 0.3,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final List<SwipeAction> leadingActions;
  final List<SwipeAction> trailingActions;
  final double swipeThreshold;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return SwipeActionContainer(
      leftActions: leadingActions,
      rightActions: trailingActions,
      swipeThreshold: swipeThreshold,
      backgroundColor: Theme.of(context).colorScheme.surface,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: child,
        ),
      ),
    );
  }
}

/// Predefined swipe actions.
class SwipeActions {
  static SwipeAction delete({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.delete_rounded,
        label: 'Delete',
        backgroundColor: backgroundColor ?? Colors.red,
        onPressed: onPressed,
      );

  static SwipeAction archive({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.archive_rounded,
        label: 'Archive',
        backgroundColor: backgroundColor ?? Colors.blue,
        onPressed: onPressed,
      );

  static SwipeAction share({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.share_rounded,
        label: 'Share',
        backgroundColor: backgroundColor ?? Colors.green,
        onPressed: onPressed,
      );

  static SwipeAction mute({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.volume_off_rounded,
        label: 'Mute',
        backgroundColor: backgroundColor ?? Colors.orange,
        onPressed: onPressed,
      );

  static SwipeAction pin({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.push_pin_rounded,
        label: 'Pin',
        backgroundColor: backgroundColor ?? Colors.purple,
        onPressed: onPressed,
      );

  static SwipeAction markRead({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.mark_email_read_rounded,
        label: 'Read',
        backgroundColor: backgroundColor ?? Colors.teal,
        onPressed: onPressed,
      );

  static SwipeAction markUnread({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.mark_email_unread_rounded,
        label: 'Unread',
        backgroundColor: backgroundColor ?? Colors.indigo,
        onPressed: onPressed,
      );

  static SwipeAction reply({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.reply_rounded,
        label: 'Reply',
        backgroundColor: backgroundColor ?? Colors.cyan,
        onPressed: onPressed,
      );

  static SwipeAction more({
    required VoidCallback onPressed,
    Color? backgroundColor,
  }) =>
      SwipeAction(
        icon: Icons.more_horiz_rounded,
        label: 'More',
        backgroundColor: backgroundColor ?? Colors.grey,
        onPressed: onPressed,
      );
}
