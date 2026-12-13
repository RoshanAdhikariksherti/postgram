import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Contextual action menu (long-press menu) with smooth animations.
///
/// Appears on long press with scale and fade animation.
/// Supports sections, icons, destructive actions, and custom positioning.
class ContextualActionMenu extends StatefulWidget {
  const ContextualActionMenu({
    super.key,
    required this.child,
    required this.actions,
    this.sections = const [],
    this.onShow,
    this.onHide,
    this.animationDuration = Motion.short,
    this.animationCurve = Motion.emphasized,
    this.hapticFeedback = true,
    this.barrierDismissible = true,
    this.barrierColor = Colors.black54,
  });

  /// Child widget that triggers the menu on long press.
  final Widget child;

  /// List of menu actions.
  final List<ContextualAction> actions;

  /// Optional sections for grouping actions.
  final List<ContextualActionSection> sections;

  /// Callback when menu shows.
  final VoidCallback? onShow;

  /// Callback when menu hides.
  final VoidCallback? onHide;

  /// Animation duration.
  final Duration animationDuration;

  /// Animation curve.
  final Curve animationCurve;

  /// Whether to provide haptic feedback.
  final bool hapticFeedback;

  /// Whether tapping barrier dismisses menu.
  final bool barrierDismissible;

  /// Barrier color.
  final Color barrierColor;

  @override
  State<ContextualActionMenu> createState() => _ContextualActionMenuState();

  /// Show menu programmatically at given position.
  static void show(
    BuildContext context, {
    required List<ContextualAction> actions,
    required Offset position,
    List<ContextualActionSection> sections = const [],
    VoidCallback? onHide,
    Duration animationDuration = Motion.short,
    Curve animationCurve = Motion.emphasized,
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => _MenuOverlay(
        entry: entry,
        actions: actions,
        sections: sections,
        position: position,
        onHide: () {
          entry.remove();
          onHide?.call();
        },
        animationDuration: animationDuration,
      ),
    );

    overlay.insert(entry);
  }
}

class _ContextualActionMenuState extends State<ContextualActionMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  bool _visible = false;
  Offset? _menuPosition;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMenu(LongPressStartDetails details) {
    if (Motion.reduced(context)) {
      _showMenuAt(details.globalPosition);
      return;
    }

    _menuPosition = details.globalPosition;
    setState(() => _visible = true);
    _controller.forward();
    widget.onShow?.call();

    if (widget.hapticFeedback) {
      // Haptic feedback would go here
    }
  }

  void _showMenuAt(Offset position) {
    _menuPosition = position;
    setState(() => _visible = true);
    _controller.forward();
    widget.onShow?.call();
  }

  void _hideMenu() {
    if (!_visible) return;

    _controller.reverse().then((_) {
      if (mounted) {
        setState(() => _visible = false);
        widget.onHide?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: _showMenu,
      child: Stack(
        children: [
          widget.child,
          if (_visible && _menuPosition != null)
            _MenuOverlay(
              entry: null,
              actions: widget.actions,
              sections: widget.sections,
              position: _menuPosition!,
              onHide: _hideMenu,
              animationDuration: widget.animationDuration,
              animationController: _controller,
            ),
        ],
      ),
    );
  }
}

class _MenuOverlay extends StatefulWidget {
  const _MenuOverlay({
    this.entry,
    required this.actions,
    required this.sections,
    required this.position,
    required this.onHide,
    required this.animationDuration,
    this.animationController,
  });

  final OverlayEntry? entry;
  final List<ContextualAction> actions;
  final List<ContextualActionSection> sections;
  final Offset position;
  final VoidCallback onHide;
  final Duration animationDuration;
  final AnimationController? animationController;

  @override
  State<_MenuOverlay> createState() => _MenuOverlayState();
}

class _MenuOverlayState extends State<_MenuOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = widget.animationController ??
      AnimationController(
        vsync: this,
        duration: widget.animationDuration,
      );

  late final Animation<double> _scaleAnimation = Tween<double>(
    begin: 0.8,
    end: 1.0,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
  ));

  late final Animation<double> _fadeAnimation = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  ));

  @override
  void initState() {
    super.initState();
    if (widget.animationController == null) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    if (widget.animationController == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenSize = MediaQuery.of(context).size;

    // Calculate menu position
    double left = widget.position.dx;
    double top = widget.position.dy;

    // Ensure menu stays on screen
    const menuWidth = 280.0;
    if (left + menuWidth > screenSize.width - 16) {
      left = screenSize.width - menuWidth - 16;
    }
    if (left < 16) left = 16;

    const estimatedItemHeight = 48.0;
    final menuHeight = (widget.actions.length * estimatedItemHeight + widget.sections.length * 32 + 16).clamp(0.0, screenSize.height * 0.6);

    if (top + menuHeight > screenSize.height - 16) {
      top = screenSize.height - menuHeight - 16;
    }
    if (top < 16) top = 16;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Stack(
          children: [
            // Barrier
            if (widget.entry != null || true)
              Positioned.fill(
                child: GestureDetector(
                  onTap: widget.onHide,
                  child: AnimatedContainer(
                    duration: widget.animationDuration,
                    color: Colors.black.withValues(alpha: 0.3 * _fadeAnimation.value),
                  ),
                ),
              ),

            // Menu
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: Transform.scale(
                scale: _scaleAnimation.value,
                alignment: Alignment.topLeft,
                child: Opacity(
                  opacity: _fadeAnimation.value,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      constraints: BoxConstraints(maxHeight: menuHeight),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
                        border: Border.all(color: palette.border, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _buildMenuItems(),
                      ),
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

  List<Widget> _buildMenuItems() {
    final items = <Widget>[];

    if (widget.sections.isNotEmpty) {
      for (final section in widget.sections) {
        if (section.actions.isEmpty) continue;

        if (items.isNotEmpty) {
          items.add(Divider(
            height: 1,
            thickness: 1,
            color: context.palette.border,
            indent: 12,
            endIndent: 12,
          ));
        }

        if (section.title != null) {
          items.add(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                section.title!,
                style: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: DesignTokens.fontCaption,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          );
        }

        for (final action in section.actions) {
          items.add(_buildActionItem(action));
        }
      }
    } else {
      for (final action in widget.actions) {
        items.add(_buildActionItem(action));
      }
    }

    return items;
  }

  Widget _buildActionItem(ContextualAction action) {
    final isDestructive = action.isDestructive;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          action.onPressed();
          widget.onHide();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              if (action.icon != null) ...[
                Icon(
                  action.icon,
                  size: 20,
                  color: isDestructive
                      ? Theme.of(context).colorScheme.error
                      : context.palette.textPrimary,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  action.label,
                  style: TextStyle(
                    color: isDestructive
                        ? Theme.of(context).colorScheme.error
                        : context.palette.textPrimary,
                    fontSize: DesignTokens.fontBody,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (action.shortcut != null) ...[
                Text(
                  action.shortcut!,
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: DesignTokens.fontCaption,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ContextualAction {
  const ContextualAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isDestructive = false,
    this.shortcut,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool isDestructive;
  final String? shortcut;
  final bool enabled;
}

class ContextualActionSection {
  const ContextualActionSection({
    this.title,
    required this.actions,
  });

  final String? title;
  final List<ContextualAction> actions;
}

/// Floating contextual menu for text selection and similar use cases.
class FloatingContextMenu extends StatelessWidget {
  const FloatingContextMenu({
    super.key,
    required this.actions,
    required this.position,
    this.onDismiss,
    this.animationDuration = Motion.short,
  });

  final List<ContextualAction> actions;
  final Offset position;
  final VoidCallback? onDismiss;
  final Duration animationDuration;

  @override
  Widget build(BuildContext context) {
    return _MenuOverlay(
      entry: null,
      actions: actions,
      sections: const [],
      position: position,
      onHide: onDismiss ?? () {},
      animationDuration: animationDuration,
    );
  }
}

/// Selection toolbar for text editing.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    super.key,
    required this.onCopy,
    required this.onCut,
    required this.onPaste,
    required this.onSelectAll,
    this.onBold,
    this.onItalic,
    this.onUnderline,
    this.onStrikethrough,
    this.onLink,
    this.canCut = true,
    this.canPaste = true,
    this.position = Offset.zero,
  });

  final VoidCallback onCopy;
  final VoidCallback onCut;
  final VoidCallback onPaste;
  final VoidCallback onSelectAll;
  final VoidCallback? onBold;
  final VoidCallback? onItalic;
  final VoidCallback? onUnderline;
  final VoidCallback? onStrikethrough;
  final VoidCallback? onLink;
  final bool canCut;
  final bool canPaste;
  final Offset position;

  @override
  Widget build(BuildContext context) {
    final actions = <ContextualAction>[
      ContextualAction(
        label: 'Copy',
        icon: Icons.copy_rounded,
        onPressed: onCopy,
        shortcut: 'Ctrl+C',
      ),
      if (canCut)
        ContextualAction(
          label: 'Cut',
          icon: Icons.content_cut_rounded,
          onPressed: onCut,
          shortcut: 'Ctrl+X',
        ),
      if (canPaste)
        ContextualAction(
          label: 'Paste',
          icon: Icons.content_paste_rounded,
          onPressed: onPaste,
          shortcut: 'Ctrl+V',
        ),
      ContextualAction(
        label: 'Select All',
        icon: Icons.select_all_rounded,
        onPressed: onSelectAll,
        shortcut: 'Ctrl+A',
      ),
      if (onBold != null)
        ContextualAction(
          label: 'Bold',
          icon: Icons.format_bold_rounded,
          onPressed: onBold!,
          shortcut: 'Ctrl+B',
        ),
      if (onItalic != null)
        ContextualAction(
          label: 'Italic',
          icon: Icons.format_italic_rounded,
          onPressed: onItalic!,
          shortcut: 'Ctrl+I',
        ),
      if (onUnderline != null)
        ContextualAction(
          label: 'Underline',
          icon: Icons.format_underline_rounded,
          onPressed: onUnderline!,
          shortcut: 'Ctrl+U',
        ),
      if (onStrikethrough != null)
        ContextualAction(
          label: 'Strikethrough',
          icon: Icons.format_strikethrough_rounded,
          onPressed: onStrikethrough!,
        ),
      if (onLink != null)
        ContextualAction(
          label: 'Link',
          icon: Icons.link_rounded,
          onPressed: onLink!,
          shortcut: 'Ctrl+K',
        ),
    ];

    return FloatingContextMenu(
      actions: actions,
      position: position,
    );
  }
}
