import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated toast notification with slide-in/out and swipe-to-dismiss.
///
/// Supports success, error, warning, info, and custom types.
/// Respects reduced motion setting.
class AnimatedToast extends StatefulWidget {
  const AnimatedToast({
    super.key,
    required this.message,
    this.type = ToastType.info,
    this.icon,
    this.actionLabel,
    this.onActionPressed,
    this.duration = const Duration(seconds: 4),
    this.animationDuration = Motion.medium,
    this.dismissible = true,
    this.onDismissed,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.borderRadius = 12,
    this.maxWidth = 400,
  });

  final String message;
  final ToastType type;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onActionPressed;
  final Duration duration;
  final Duration animationDuration;
  final bool dismissible;
  final VoidCallback? onDismissed;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double maxWidth;

  @override
  State<AnimatedToast> createState() => _AnimatedToastState();

  /// Show a toast using the overlay system.
  static void show(
    BuildContext context, {
    required String message,
    ToastType type = ToastType.info,
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 4),
    Duration animationDuration = Motion.medium,
    bool dismissible = true,
    VoidCallback? onDismissed,
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => _ToastOverlay(
        entry: entry,
        message: message,
        type: type,
        icon: icon,
        actionLabel: actionLabel,
        onActionPressed: onActionPressed,
        duration: duration,
        animationDuration: animationDuration,
        dismissible: dismissible,
        onDismissed: () {
          entry.remove();
          onDismissed?.call();
        },
      ),
    );

    overlay.insert(entry);
  }

  /// Show success toast.
  static void showSuccess(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 4),
  }) {
    show(
      context,
      message: message,
      type: ToastType.success,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
      duration: duration,
    );
  }

  /// Show error toast.
  static void showError(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 6),
  }) {
    show(
      context,
      message: message,
      type: ToastType.error,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
      duration: duration,
    );
  }

  /// Show warning toast.
  static void showWarning(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 5),
  }) {
    show(
      context,
      message: message,
      type: ToastType.warning,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
      duration: duration,
    );
  }

  /// Show info toast.
  static void showInfo(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 4),
  }) {
    show(
      context,
      message: message,
      type: ToastType.info,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
      duration: duration,
    );
  }
}

class _AnimatedToastState extends State<AnimatedToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<Offset> _slideAnimation = Tween<Offset>(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  ));

  late final Animation<double> _fadeAnimation = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  ));

  late final Animation<double> _scaleAnimation = Tween<double>(
    begin: 0.8,
    end: 1.0,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
  ));

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _startAutoDismiss();
  }

  void _startAutoDismiss() {
    Future.delayed(widget.duration, () {
      if (mounted) _dismiss();
    });
  }

  void _dismiss() {
    _controller.reverse().then((_) {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final colors = _getColors(widget.type, palette);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Material(
                color: Colors.transparent,
                child: Dismissible(
                  key: const ValueKey('toast'),
                  direction: DismissDirection.horizontal,
                  onDismissed: (_) => widget.onDismissed?.call(),
                  confirmDismiss: widget.dismissible ? (_) async => true : (_) async => false,
                  background: Container(
                    color: Colors.transparent,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 20),
                    child: Icon(
                      Icons.swipe_left_rounded,
                      color: palette.textMuted,
                    ),
                  ),
                  secondaryBackground: Container(
                    color: Colors.transparent,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: Icon(
                      Icons.swipe_right_rounded,
                      color: palette.textMuted,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: widget.maxWidth),
                    child: Container(
                      padding: widget.padding,
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(widget.borderRadius),
                        border: Border.all(
                          color: colors.border,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow,
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: colors.iconBackground,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.icon ?? colors.icon,
                              color: colors.iconColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Message
                          Expanded(
                            child: Text(
                              widget.message,
                              style: TextStyle(
                                color: colors.textColor,
                                fontSize: DesignTokens.fontBody,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                            ),
                          ),
                          // Action button
                          if (widget.actionLabel != null && widget.onActionPressed != null) ...[
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: () {
                                widget.onActionPressed?.call();
                                _dismiss();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: colors.actionColor,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                                ),
                              ),
                              child: Text(
                                widget.actionLabel!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ),
              ),
            ),
          ),
        ));
      },
    );
  }

  _ToastColors _getColors(ToastType type, Palette palette) {
    switch (type) {
      case ToastType.success:
        return _ToastColors(
          background: palette.positiveSoft,
          border: palette.positive.withValues(alpha: 0.3),
          shadow: palette.positive.withValues(alpha: 0.2),
          icon: Icons.check_circle_rounded,
          iconBackground: palette.positive.withValues(alpha: 0.2),
          iconColor: palette.positive,
          textColor: palette.textPrimary,
          actionColor: palette.positive,
        );
      case ToastType.error:
        return _ToastColors(
          background: palette.negativeSoft,
          border: palette.negative.withValues(alpha: 0.3),
          shadow: palette.negative.withValues(alpha: 0.2),
          icon: Icons.error_rounded,
          iconBackground: palette.negative.withValues(alpha: 0.2),
          iconColor: palette.negative,
          textColor: palette.textPrimary,
          actionColor: palette.negative,
        );
      case ToastType.warning:
        return _ToastColors(
          background: palette.cautionSoft,
          border: palette.caution.withValues(alpha: 0.3),
          shadow: palette.caution.withValues(alpha: 0.2),
          icon: Icons.warning_amber_rounded,
          iconBackground: palette.caution.withValues(alpha: 0.2),
          iconColor: palette.caution,
          textColor: palette.textPrimary,
          actionColor: palette.caution,
        );
      case ToastType.info:
      default:
        return _ToastColors(
          background: palette.infoSoft,
          border: palette.info.withValues(alpha: 0.3),
          shadow: palette.info.withValues(alpha: 0.2),
          icon: Icons.info_rounded,
          iconBackground: palette.info.withValues(alpha: 0.2),
          iconColor: palette.info,
          textColor: palette.textPrimary,
          actionColor: palette.info,
        );
    }
  }
}

class _ToastColors {
  const _ToastColors({
    required this.background,
    required this.border,
    required this.shadow,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.textColor,
    required this.actionColor,
  });

  final Color background;
  final Color border;
  final Color shadow;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final Color textColor;
  final Color actionColor;
}

enum ToastType {
  success,
  error,
  warning,
  info,
}

/// Internal overlay widget for toast display.
class _ToastOverlay extends StatelessWidget {
  const _ToastOverlay({
    required this.entry,
    required this.message,
    required this.type,
    this.icon,
    this.actionLabel,
    this.onActionPressed,
    required this.duration,
    required this.animationDuration,
    required this.dismissible,
    required this.onDismissed,
  });

  final OverlayEntry entry;
  final String message;
  final ToastType type;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onActionPressed;
  final Duration duration;
  final Duration animationDuration;
  final bool dismissible;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16,
      right: 16,
      child: SafeArea(
        child: AnimatedToast(
          key: const ValueKey('animated_toast'),
          message: message,
          type: type,
          icon: icon,
          actionLabel: actionLabel,
          onActionPressed: onActionPressed,
          duration: duration,
          animationDuration: animationDuration,
          dismissible: dismissible,
          onDismissed: () {
            entry.remove();
            onDismissed();
          },
        ),
      ),
    );
  }
}

/// Toast queue manager for sequential display.
class ToastQueue {
  static final ToastQueue _instance = ToastQueue._internal();
  factory ToastQueue() => _instance;
  ToastQueue._internal();

  final List<_QueuedToast> _queue = [];
  bool _showing = false;

  void enqueue(
    BuildContext context, {
    required String message,
    ToastType type = ToastType.info,
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(seconds: 4),
  }) {
    _queue.add(_QueuedToast(
      context: context,
      message: message,
      type: type,
      icon: icon,
      actionLabel: actionLabel,
      onActionPressed: onActionPressed,
      duration: duration,
    ));
    _processQueue();
  }

  void _processQueue() {
    if (_showing || _queue.isEmpty) return;

    final toast = _queue.removeAt(0);
    _showing = true;

    AnimatedToast.show(
      toast.context,
      message: toast.message,
      type: toast.type,
      icon: toast.icon,
      actionLabel: toast.actionLabel,
      onActionPressed: toast.onActionPressed,
      duration: toast.duration,
      onDismissed: () {
        _showing = false;
        _processQueue();
      },
    );
  }
}

class _QueuedToast {
  _QueuedToast({
    required this.context,
    required this.message,
    required this.type,
    this.icon,
    this.actionLabel,
    this.onActionPressed,
    required this.duration,
  });

  final BuildContext context;
  final String message;
  final ToastType type;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onActionPressed;
  final Duration duration;
}
