import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POSTGRAM BUTTON COMPONENTS
/// ============================================================================
///
/// Button variants for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Button size variants
enum PostgramButtonSize { small, medium, large }

/// Button variant types
enum PostgramButtonVariant { primary, secondary, outlined, ghost, icon, text }

/// Base button widget
class PostgramButton extends StatelessWidget {
  final String? text;
  final Widget? icon;
  final Widget? child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final PostgramButtonVariant variant;
  final PostgramButtonSize size;
  final bool isLoading;
  final bool isDisabled;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final TextStyle? textStyle;
  final bool fullWidth;

  const PostgramButton({
    super.key,
    this.text,
    this.icon,
    this.child,
    this.onPressed,
    this.onLongPress,
    this.variant = PostgramButtonVariant.primary,
    this.size = PostgramButtonSize.medium,
    this.isLoading = false,
    this.isDisabled = false,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.width,
    this.height,
    this.padding,
    this.borderRadius,
    this.textStyle,
    this.fullWidth = false,
  }) : assert(
         text != null || icon != null || child != null,
         'Button must have text, icon, or child',
       );

  @override
  Widget build(BuildContext context) {
    // Determine colors based on variant
    final effectiveBackground =
        backgroundColor ?? _getBackgroundColor(context, variant);
    final effectiveForeground =
        foregroundColor ?? _getForegroundColor(context, variant);
    final effectiveBorderColor =
        borderColor ?? _getBorderColor(context, variant);

    // Determine padding based on size
    final effectivePadding = padding ?? _getPadding(size);

    // Determine border radius
    final effectiveBorderRadius = borderRadius ?? PostgramBorders.pillRadius;

    // Determine text style
    final effectiveTextStyle = textStyle ?? _getTextStyle(context, size);

    // Determine if button is disabled
    final isActuallyDisabled = isDisabled || onPressed == null || isLoading;

    return SizedBox(
      width: fullWidth ? double.infinity : width,
      height: height,
      child: PressScale(
        enabled: !isActuallyDisabled,
        child: TextButton(
          onPressed: isActuallyDisabled ? null : onPressed,
          onLongPress: isActuallyDisabled ? null : onLongPress,
          style: TextButton.styleFrom(
            backgroundColor: isActuallyDisabled
                ? effectiveBackground.withValues(alpha: 0.5)
                : effectiveBackground,
            foregroundColor: isActuallyDisabled
                ? effectiveForeground.withValues(alpha: 0.5)
                : effectiveForeground,
            padding: effectivePadding,
            shape: RoundedRectangleBorder(
              borderRadius: effectiveBorderRadius,
              side: BorderSide(
                color: effectiveBorderColor,
                width: variant == PostgramButtonVariant.outlined
                    ? PostgramBorders.thin
                    : 0,
              ),
            ),
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            disabledBackgroundColor: effectiveBackground.withValues(alpha: 0.5),
            disabledForegroundColor: effectiveForeground.withValues(alpha: 0.5),
          ),
          // The button typography styles default to white (dark-first). The
          // Text widget's own style wins over the button's foregroundColor,
          // so pin the resolved foreground here — otherwise outlined buttons
          // on light cards render white-on-white (e.g. "Following").
          child: isLoading
              ? _buildLoadingIndicator(context, effectiveForeground)
              : _buildContent(
                  context,
                  effectiveTextStyle.copyWith(color: effectiveForeground),
                ),
        ),
      ),
    );
  }

  Color _getBackgroundColor(
    BuildContext context,
    PostgramButtonVariant variant,
  ) {
    final palette = context.palette;
    switch (variant) {
      case PostgramButtonVariant.primary:
        return palette.brand;
      case PostgramButtonVariant.secondary:
        return palette.brand;
      case PostgramButtonVariant.outlined:
        return Colors.transparent;
      case PostgramButtonVariant.ghost:
        return Colors.transparent;
      case PostgramButtonVariant.icon:
        return palette.surface;
      case PostgramButtonVariant.text:
        return Colors.transparent;
    }
  }

  Color _getForegroundColor(
    BuildContext context,
    PostgramButtonVariant variant,
  ) {
    final palette = context.palette;

    switch (variant) {
      case PostgramButtonVariant.primary:
      case PostgramButtonVariant.secondary:
        return palette.onBrand;
      case PostgramButtonVariant.outlined:
        return palette.brand;
      case PostgramButtonVariant.ghost:
        return palette.textPrimary;
      case PostgramButtonVariant.icon:
        return palette.textSecondary;
      case PostgramButtonVariant.text:
        return palette.brand;
    }
  }

  Color _getBorderColor(BuildContext context, PostgramButtonVariant variant) {
    final palette = context.palette;
    switch (variant) {
      case PostgramButtonVariant.outlined:
        return palette.brand;
      default:
        return Colors.transparent;
    }
  }

  EdgeInsetsGeometry _getPadding(PostgramButtonSize size) {
    switch (size) {
      case PostgramButtonSize.small:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        );
      case PostgramButtonSize.medium:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space6,
          vertical: PostgramSpacing.space3,
        );
      case PostgramButtonSize.large:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space8,
          vertical: PostgramSpacing.space4,
        );
    }
  }

  TextStyle _getTextStyle(BuildContext context, PostgramButtonSize size) {
    switch (size) {
      case PostgramButtonSize.small:
        return PostgramTypography.buttonSmallStyle(context);
      case PostgramButtonSize.medium:
        return PostgramTypography.buttonStyle(context);
      case PostgramButtonSize.large:
        return PostgramTypography.buttonLargeStyle(context);
    }
  }

  Widget _buildLoadingIndicator(BuildContext context, Color color) {
    return SizedBox(
      width: PostgramSpacing.space5,
      height: PostgramSpacing.space5,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  Widget _buildContent(BuildContext context, TextStyle effectiveTextStyle) {
    if (child != null) {
      return child!;
    }

    final children = <Widget>[];

    if (icon != null) {
      children.add(icon!);
    }

    if (text != null) {
      if (icon != null) {
        children.add(const SizedBox(width: PostgramSpacing.space2));
      }
      children.add(
        Text(
          text!,
          style: effectiveTextStyle,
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
}

/// Primary button - Filled with brand color
class PostgramPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final PostgramButtonSize size;
  final Widget? leadingIcon;
  final Widget? trailingIcon;
  final double? width;
  final bool fullWidth;

  const PostgramPrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.size = PostgramButtonSize.medium,
    this.leadingIcon,
    this.trailingIcon,
    this.width,
    this.fullWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramButton(
      text: text,
      icon: leadingIcon,
      onPressed: onPressed,
      variant: PostgramButtonVariant.primary,
      size: size,
      isLoading: isLoading,
      isDisabled: isDisabled,
      width: width,
      fullWidth: fullWidth,
      child: trailingIcon != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leadingIcon != null) leadingIcon!,
                if (leadingIcon != null)
                  const SizedBox(width: PostgramSpacing.space2),
                Text(text),
                if (trailingIcon != null)
                  const SizedBox(width: PostgramSpacing.space2),
                if (trailingIcon != null) trailingIcon!,
              ],
            )
          : null,
    );
  }
}

/// Secondary button - Filled with secondary brand color
class PostgramSecondaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final PostgramButtonSize size;
  final Widget? icon;
  final bool fullWidth;

  const PostgramSecondaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.size = PostgramButtonSize.medium,
    this.icon,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramButton(
      text: text,
      icon: icon,
      onPressed: onPressed,
      variant: PostgramButtonVariant.secondary,
      size: size,
      isLoading: isLoading,
      isDisabled: isDisabled,
      fullWidth: fullWidth,
    );
  }
}

/// Outlined button - Transparent with border
class PostgramOutlinedButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final PostgramButtonSize size;
  final Widget? icon;
  final bool fullWidth;

  const PostgramOutlinedButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.size = PostgramButtonSize.medium,
    this.icon,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramButton(
      text: text,
      icon: icon,
      onPressed: onPressed,
      variant: PostgramButtonVariant.outlined,
      size: size,
      isLoading: isLoading,
      isDisabled: isDisabled,
      fullWidth: fullWidth,
    );
  }
}

/// Ghost button - Minimal styling
class PostgramGhostButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final PostgramButtonSize size;
  final Widget? icon;
  final Color? color;

  const PostgramGhostButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.size = PostgramButtonSize.medium,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramButton(
      text: text,
      icon: icon,
      onPressed: onPressed,
      variant: PostgramButtonVariant.ghost,
      size: size,
      isLoading: isLoading,
      isDisabled: isDisabled,
      foregroundColor: color,
    );
  }
}

/// Icon button - Square button with icon
class PostgramIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final PostgramIconSize size;
  final Color? color;
  final Color? backgroundColor;
  final double? customSize;

  const PostgramIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.size = PostgramIconSize.md,
    this.color,
    this.backgroundColor,
    this.customSize,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor =
        color ??
        (isDark
            ? PostgramColors.textSecondaryDark
            : PostgramColors.textMutedLight);
    final effectiveBackground =
        backgroundColor ??
        (isDark ? PostgramColors.darkSurface : PostgramColors.lightSurface);

    final iconSize = customSize ?? _getIconSize(size);

    return IconButton(
      icon: isLoading
          ? SizedBox(
              width: iconSize,
              height: iconSize,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(effectiveColor),
              ),
            )
          : Icon(icon, size: iconSize, color: effectiveColor),
      onPressed: isDisabled || isLoading || onPressed == null
          ? null
          : onPressed,
      style: IconButton.styleFrom(
        backgroundColor: effectiveBackground,
        foregroundColor: effectiveColor,
        padding: EdgeInsets.all(_getPadding(size)),
        shape: const RoundedRectangleBorder(
          borderRadius: PostgramBorders.standardRadius,
        ),
      ),
    );
  }

  double _getIconSize(PostgramIconSize size) {
    switch (size) {
      case PostgramIconSize.xs:
        return PostgramIcons.xs;
      case PostgramIconSize.sm:
        return PostgramIcons.sm;
      case PostgramIconSize.md:
        return PostgramIcons.md;
      case PostgramIconSize.lg:
        return PostgramIcons.lg;
      case PostgramIconSize.xl:
        return PostgramIcons.xl;
      case PostgramIconSize.xxl:
        return PostgramIcons.xxl;
    }
  }

  double _getPadding(PostgramIconSize size) {
    switch (size) {
      case PostgramIconSize.xs:
        return PostgramSpacing.space1;
      case PostgramIconSize.sm:
        return PostgramSpacing.space2;
      case PostgramIconSize.md:
      case PostgramIconSize.lg:
        return PostgramSpacing.space3;
      case PostgramIconSize.xl:
      case PostgramIconSize.xxl:
        return PostgramSpacing.space4;
    }
  }
}

/// Text button - Just text with no background
class PostgramTextButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final TextStyle? style;
  final Color? color;

  const PostgramTextButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.style,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? PostgramColors.primaryViolet;
    final effectiveStyle =
        style ??
        PostgramTypography.buttonStyle(context).copyWith(color: effectiveColor);

    if (isLoading) {
      return SizedBox(
        width: PostgramSpacing.space5,
        height: PostgramSpacing.space5,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(effectiveColor),
        ),
      );
    }

    return TextButton(
      onPressed: isDisabled || onPressed == null ? null : onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space2,
          vertical: PostgramSpacing.space2,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        text,
        style: effectiveStyle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Floating Action Button
class PostgramFAB extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const PostgramFAB({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      onPressed: onPressed,
      backgroundColor: backgroundColor ?? PostgramColors.primaryViolet,
      foregroundColor: foregroundColor ?? Colors.white,
      shape: const CircleBorder(),
      elevation: 0,
      tooltip: tooltip,
      child: Icon(icon, size: PostgramIcons.lg),
    );
  }
}

/// Icon with label button (for bottom navigation, etc.)
class PostgramIconLabelButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isSelected;
  final Color? selectedColor;
  final Color? unselectedColor;
  final double? iconSize;
  final TextStyle? labelStyle;

  const PostgramIconLabelButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.isSelected = false,
    this.selectedColor,
    this.unselectedColor,
    this.iconSize,
    this.labelStyle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveSelectedColor =
        selectedColor ?? PostgramColors.primaryViolet;
    final effectiveUnselectedColor =
        unselectedColor ??
        (isDark
            ? PostgramColors.textSecondaryDark
            : PostgramColors.textMutedLight);

    final color = isSelected
        ? effectiveSelectedColor
        : effectiveUnselectedColor;
    final effectiveIconSize = iconSize ?? PostgramIcons.md;

    return InkWell(
      onTap: onPressed,
      borderRadius: PostgramBorders.standardRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space3,
          vertical: PostgramSpacing.space2,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: effectiveIconSize, color: color),
            const SizedBox(height: PostgramSpacing.space1),
            Text(
              label,
              style:
                  labelStyle ??
                  PostgramTypography.captionSmallStyle(
                    context,
                  ).copyWith(color: color, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Legacy compatibility
abstract final class PBtn {
  static Widget primary(String text, VoidCallback? onPressed) =>
      PostgramPrimaryButton(text: text, onPressed: onPressed);

  static Widget secondary(String text, VoidCallback? onPressed) =>
      PostgramSecondaryButton(text: text, onPressed: onPressed);

  static Widget outlined(String text, VoidCallback? onPressed) =>
      PostgramOutlinedButton(text: text, onPressed: onPressed);

  static Widget icon(IconData icon, VoidCallback? onPressed) =>
      PostgramIconButton(icon: icon, onPressed: onPressed);
}
