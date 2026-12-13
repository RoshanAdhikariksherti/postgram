import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/typography.dart';

/// ============================================================================
/// POSTGRAM BADGE COMPONENTS
/// ============================================================================
///
/// Badge components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Badge variant types
enum PostgramBadgeVariant {
  filled,
  outlined,
  dotted,
  gradient,
}

/// Badge size variants
enum PostgramBadgeSize {
  xs,
  sm,
  md,
  lg,
}

/// Badge position for stacked badges
enum PostgramBadgePosition {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  center,
}

/// Base badge widget
class PostgramBadge extends StatelessWidget {
  final String? text;
  final Widget? icon;
  final Widget? child;
  final PostgramBadgeVariant variant;
  final PostgramBadgeSize size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final TextStyle? textStyle;
  final bool showDot;
  final Color? dotColor;

  const PostgramBadge({
    super.key,
    this.text,
    this.icon,
    this.child,
    this.variant = PostgramBadgeVariant.filled,
    this.size = PostgramBadgeSize.sm,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.padding,
    this.textStyle,
    this.showDot = false,
    this.dotColor,
  }) : assert(text != null || icon != null || child != null,
            'Badge must have text, icon, or child');

  @override
  Widget build(BuildContext context) {
    final effectiveBackground =
        backgroundColor ?? _getBackgroundColor(context, variant);
    final effectiveForeground =
        foregroundColor ?? _getForegroundColor(context, variant);
    final effectiveBorderColor =
        borderColor ?? _getBorderColor(context, variant);
    final effectiveBorderWidth = borderWidth ?? _getBorderWidth(variant);
    final effectiveBorderRadius = borderRadius ?? _getBorderRadius(size);
    final effectivePadding = padding ?? _getPadding(size);
    final effectiveTextStyle = textStyle ?? _getTextStyle(context, size);
    final effectiveDotColor = dotColor ?? effectiveBackground;

    Widget content = Container(
      padding: effectivePadding,
      decoration: BoxDecoration(
        color: effectiveBackground,
        borderRadius: effectiveBorderRadius,
        border: effectiveBorderWidth > 0
            ? Border.all(
                color: effectiveBorderColor, width: effectiveBorderWidth)
            : null,
      ),
      child: _buildContent(context, effectiveTextStyle, effectiveForeground),
    );

    // Add dot if needed
    if (showDot) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _getDotSize(size),
            height: _getDotSize(size),
            margin: const EdgeInsets.only(right: PostgramSpacing.space1),
            decoration: BoxDecoration(
              color: effectiveDotColor,
              shape: BoxShape.circle,
            ),
          ),
          content,
        ],
      );
    }

    return content;
  }

  Color _getBackgroundColor(
      BuildContext context, PostgramBadgeVariant variant) {
    switch (variant) {
      case PostgramBadgeVariant.filled:
        return PostgramColors.primaryViolet;
      case PostgramBadgeVariant.outlined:
        return Colors.transparent;
      case PostgramBadgeVariant.dotted:
        return Colors.transparent;
      case PostgramBadgeVariant.gradient:
        return Colors.transparent;
    }
  }

  Color _getForegroundColor(
      BuildContext context, PostgramBadgeVariant variant) {
    switch (variant) {
      case PostgramBadgeVariant.filled:
        return Colors.white;
      case PostgramBadgeVariant.outlined:
      case PostgramBadgeVariant.dotted:
        return PostgramColors.primaryViolet;
      case PostgramBadgeVariant.gradient:
        return Colors.white;
    }
  }

  Color _getBorderColor(BuildContext context, PostgramBadgeVariant variant) {
    switch (variant) {
      case PostgramBadgeVariant.outlined:
        return PostgramColors.primaryViolet;
      default:
        return Colors.transparent;
    }
  }

  double _getBorderWidth(PostgramBadgeVariant variant) {
    switch (variant) {
      case PostgramBadgeVariant.outlined:
        return PostgramBorders.hairline;
      default:
        return 0;
    }
  }

  BorderRadius _getBorderRadius(PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return PostgramBorders.pillRadius;
      case PostgramBadgeSize.sm:
        return PostgramBorders.pillRadius;
      case PostgramBadgeSize.md:
        return PostgramBorders.pillRadius;
      case PostgramBadgeSize.lg:
        return PostgramBorders.pillRadius;
    }
  }

  EdgeInsetsGeometry _getPadding(PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space1,
          vertical: PostgramSpacing.space0,
        );
      case PostgramBadgeSize.sm:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space2,
          vertical: PostgramSpacing.space1,
        );
      case PostgramBadgeSize.md:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space3,
          vertical: PostgramSpacing.space1,
        );
      case PostgramBadgeSize.lg:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        );
    }
  }

  TextStyle _getTextStyle(BuildContext context, PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return PostgramTypography.captionSmallStyle(context).copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        );
      case PostgramBadgeSize.sm:
        return PostgramTypography.captionStyle(context).copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        );
      case PostgramBadgeSize.md:
        return PostgramTypography.bodySmallStyle(context).copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        );
      case PostgramBadgeSize.lg:
        return PostgramTypography.labelStyle(context).copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        );
    }
  }

  double _getDotSize(PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return 6.0;
      case PostgramBadgeSize.sm:
        return 8.0;
      case PostgramBadgeSize.md:
        return 8.0;
      case PostgramBadgeSize.lg:
        return 10.0;
    }
  }

  Widget _buildContent(BuildContext context, TextStyle effectiveTextStyle,
      Color effectiveForeground) {
    if (child != null) {
      return child!;
    }

    final children = <Widget>[];

    if (icon != null) {
      children.add(
        IconTheme(
          data: IconThemeData(
            size: _getIconSize(size),
            color: effectiveForeground,
          ),
          child: icon!,
        ),
      );
    }

    if (text != null) {
      if (icon != null) {
        children.add(const SizedBox(width: PostgramSpacing.space1));
      }
      children.add(
        Text(
          text!,
          style: effectiveTextStyle.copyWith(color: effectiveForeground),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }

  double _getIconSize(PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return 12.0;
      case PostgramBadgeSize.sm:
        return 14.0;
      case PostgramBadgeSize.md:
        return 16.0;
      case PostgramBadgeSize.lg:
        return 18.0;
    }
  }
}

/// Notification badge (for icons)
class PostgramNotificationBadge extends StatelessWidget {
  final Widget child;
  final int? count;
  final bool showDot;
  final Color? backgroundColor;
  final Color? textColor;
  final PostgramBadgePosition position;
  final double offsetX;
  final double offsetY;

  const PostgramNotificationBadge({
    super.key,
    required this.child,
    this.count,
    this.showDot = true,
    this.backgroundColor,
    this.textColor,
    this.position = PostgramBadgePosition.topRight,
    this.offsetX = 0,
    this.offsetY = 0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBackground = backgroundColor ?? PostgramColors.error;
    final effectiveTextColor = textColor ?? Colors.white;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (count != null && count! > 0)
          Positioned(
            left: _getLeftPosition(position, offsetX),
            top: _getTopPosition(position, offsetY),
            right: _getRightPosition(position, offsetX),
            bottom: _getBottomPosition(position, offsetY),
            child: Container(
              constraints: const BoxConstraints(
                minWidth: 16,
                maxWidth: 24,
                minHeight: 16,
                maxHeight: 24,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: effectiveBackground,
                borderRadius: PostgramBorders.pillRadius,
              ),
              child: Text(
                count! > 99 ? '99+' : count.toString(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: effectiveTextColor,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        if (showDot && (count == null || count! == 0))
          Positioned(
            left: _getLeftPosition(position, offsetX + 2),
            top: _getTopPosition(position, offsetY + 2),
            right: _getRightPosition(position, offsetX + 2),
            bottom: _getBottomPosition(position, offsetY + 2),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: effectiveBackground,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  double? _getLeftPosition(PostgramBadgePosition position, double offset) {
    switch (position) {
      case PostgramBadgePosition.topLeft:
      case PostgramBadgePosition.bottomLeft:
        return offset;
      case PostgramBadgePosition.center:
        return null;
      default:
        return null;
    }
  }

  double? _getTopPosition(PostgramBadgePosition position, double offset) {
    switch (position) {
      case PostgramBadgePosition.topLeft:
      case PostgramBadgePosition.topRight:
      case PostgramBadgePosition.center:
        return offset;
      default:
        return null;
    }
  }

  double? _getRightPosition(PostgramBadgePosition position, double offset) {
    switch (position) {
      case PostgramBadgePosition.topRight:
      case PostgramBadgePosition.bottomRight:
        return offset;
      case PostgramBadgePosition.center:
        return null;
      default:
        return null;
    }
  }

  double? _getBottomPosition(PostgramBadgePosition position, double offset) {
    switch (position) {
      case PostgramBadgePosition.bottomLeft:
      case PostgramBadgePosition.bottomRight:
        return offset;
      case PostgramBadgePosition.center:
        return null;
      default:
        return null;
    }
  }
}

/// Status badge (online, offline, etc.)
class PostgramStatusBadge extends StatelessWidget {
  final PostgramStatus status;
  final bool showText;
  final PostgramBadgeSize size;

  const PostgramStatusBadge({
    super.key,
    required this.status,
    this.showText = false,
    this.size = PostgramBadgeSize.sm,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramBadge(
      text: showText ? _getStatusText() : null,
      backgroundColor: _getStatusColor(),
      size: size,
    );
  }

  String _getStatusText() {
    switch (status) {
      case PostgramStatus.online:
        return 'Online';
      case PostgramStatus.offline:
        return 'Offline';
      case PostgramStatus.away:
        return 'Away';
      case PostgramStatus.busy:
        return 'Busy';
      case PostgramStatus.typing:
        return 'Typing...';
      case PostgramStatus.read:
        return 'Read';
      case PostgramStatus.delivered:
        return 'Delivered';
      case PostgramStatus.sent:
        return 'Sent';
    }
  }

  Color _getStatusColor() {
    switch (status) {
      case PostgramStatus.online:
        return PostgramColors.success;
      case PostgramStatus.offline:
      case PostgramStatus.away:
        return PostgramColors.textMutedLight;
      case PostgramStatus.busy:
        return PostgramColors.error;
      case PostgramStatus.typing:
        return PostgramColors.info;
      case PostgramStatus.read:
      case PostgramStatus.delivered:
      case PostgramStatus.sent:
        return PostgramColors.success;
    }
  }
}

/// Verified badge
class PostgramVerifiedBadge extends StatelessWidget {
  final PostgramBadgeSize size;
  final Color? color;

  const PostgramVerifiedBadge({
    super.key,
    this.size = PostgramBadgeSize.sm,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramBadge(
      icon: Icon(Icons.verified, size: _getIconSize(size)),
      backgroundColor: color ?? PostgramColors.primaryViolet,
      size: size,
    );
  }

  double _getIconSize(PostgramBadgeSize size) {
    switch (size) {
      case PostgramBadgeSize.xs:
        return 10.0;
      case PostgramBadgeSize.sm:
        return 12.0;
      case PostgramBadgeSize.md:
        return 14.0;
      case PostgramBadgeSize.lg:
        return 16.0;
    }
  }
}

/// Count badge (for unread messages, etc.)
class PostgramCountBadge extends StatelessWidget {
  final int count;
  final PostgramBadgeSize size;
  final Color? backgroundColor;
  final Color? textColor;

  const PostgramCountBadge({
    super.key,
    required this.count,
    this.size = PostgramBadgeSize.sm,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramBadge(
      text: count > 99 ? '99+' : count.toString(),
      backgroundColor: backgroundColor ?? PostgramColors.error,
      foregroundColor: textColor ?? Colors.white,
      size: size,
    );
  }
}

/// Story ring badge (for stories)
class PostgramStoryRing extends StatelessWidget {
  final Widget child;
  final bool hasStory;
  final Color? ringColor;
  final double ringWidth;

  const PostgramStoryRing({
    super.key,
    required this.child,
    this.hasStory = true,
    this.ringColor,
    this.ringWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasStory) {
      return child;
    }

    final effectiveRingColor = ringColor ?? PostgramColors.primaryViolet;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Ring
        Container(
          width: _getSize(child) + ringWidth * 2,
          height: _getSize(child) + ringWidth * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                effectiveRingColor,
                PostgramColors.accentPurple,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        // Background fill for the ring
        Container(
          width: _getSize(child) + ringWidth,
          height: _getSize(child) + ringWidth,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).brightness == Brightness.dark
                ? PostgramColors.darkSurface
                : PostgramColors.whiteSurface,
          ),
        ),
        // Child
        child,
      ],
    );
  }

  double _getSize(Widget child) {
    // This is a simplified approach; in practice, you'd need to measure the child
    // or pass the size explicitly
    return 40.0;
  }
}

/// Status enum
enum PostgramStatus {
  online,
  offline,
  away,
  busy,
  typing,
  read,
  delivered,
  sent,
}

/// Legacy compatibility
abstract final class PBadge {
  static Widget text(String text) => PostgramBadge(text: text);
  static Widget count(int count) => PostgramCountBadge(count: count);
  static Widget verified() => const PostgramVerifiedBadge();
  static Widget notification(Widget child, {int? count}) =>
      PostgramNotificationBadge(
        child: child,
        count: count,
      );
}
