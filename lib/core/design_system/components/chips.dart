import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/typography.dart';

/// ============================================================================
/// POSTGRAM CHIP COMPONENTS
/// ============================================================================
///
/// Chip components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Chip variant types
enum PostgramChipVariant {
  filled,
  outlined,
  ghost,
}

/// Chip size variants
enum PostgramChipSize {
  small,
  medium,
  large,
}

/// Base chip widget
class PostgramChip extends StatelessWidget {
  final String? text;
  final Widget? icon;
  final Widget? avatar;
  final VoidCallback? onPressed;
  final VoidCallback? onClosePressed;
  final PostgramChipVariant variant;
  final PostgramChipSize size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool closable;
  final bool selected;

  const PostgramChip({
    super.key,
    this.text,
    this.icon,
    this.avatar,
    this.onPressed,
    this.onClosePressed,
    this.variant = PostgramChipVariant.filled,
    this.size = PostgramChipSize.medium,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.closable = false,
    this.selected = false,
  }) : assert(text != null || icon != null || avatar != null,
            'Chip must have text, icon, or avatar');

  @override
  Widget build(BuildContext context) {
    final effectiveBackground =
        backgroundColor ?? _getBackgroundColor(context, variant, selected);
    final effectiveForeground =
        foregroundColor ?? _getForegroundColor(context, variant, selected);
    final effectiveBorderColor =
        borderColor ?? _getBorderColor(context, variant, selected);
    final effectivePadding = _getPadding(size);
    final effectiveBorderRadius = _getBorderRadius(size);

    Widget content = Container(
      padding: effectivePadding,
      decoration: BoxDecoration(
        color: effectiveBackground,
        borderRadius: effectiveBorderRadius,
        border: Border.all(
          color: effectiveBorderColor,
          width: variant == PostgramChipVariant.outlined
              ? PostgramBorders.hairline
              : 0,
        ),
      ),
      child: _buildContent(context, effectiveForeground),
    );

    if (onPressed != null) {
      content = InkWell(
        onTap: onPressed,
        borderRadius: effectiveBorderRadius,
        child: content,
      );
    }

    return content;
  }

  Color _getBackgroundColor(
      BuildContext context, PostgramChipVariant variant, bool selected) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (selected) {
      return PostgramColors.primaryViolet;
    }

    switch (variant) {
      case PostgramChipVariant.filled:
        return isDark
            ? PostgramColors.darkSurface
            : PostgramColors.lightSurface;
      case PostgramChipVariant.outlined:
      case PostgramChipVariant.ghost:
        return Colors.transparent;
    }
  }

  Color _getForegroundColor(
      BuildContext context, PostgramChipVariant variant, bool selected) {
    if (selected) {
      return Colors.white;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (variant) {
      case PostgramChipVariant.filled:
        return isDark
            ? PostgramColors.textPrimaryDark
            : PostgramColors.textPrimaryLight;
      case PostgramChipVariant.outlined:
        return PostgramColors.primaryViolet;
      case PostgramChipVariant.ghost:
        return isDark
            ? PostgramColors.textMutedDark
            : PostgramColors.textMutedLight;
    }
  }

  Color _getBorderColor(
      BuildContext context, PostgramChipVariant variant, bool selected) {
    if (selected) {
      return PostgramColors.primaryViolet;
    }

    switch (variant) {
      case PostgramChipVariant.outlined:
        return PostgramColors.primaryViolet;
      case PostgramChipVariant.filled:
      case PostgramChipVariant.ghost:
        return Colors.transparent;
    }
  }

  EdgeInsetsGeometry _getPadding(PostgramChipSize size) {
    switch (size) {
      case PostgramChipSize.small:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space2,
          vertical: PostgramSpacing.space1,
        );
      case PostgramChipSize.medium:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space3,
          vertical: PostgramSpacing.space2,
        );
      case PostgramChipSize.large:
        return const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        );
    }
  }

  BorderRadius _getBorderRadius(PostgramChipSize size) {
    switch (size) {
      case PostgramChipSize.small:
        return PostgramBorders.pillRadius;
      case PostgramChipSize.medium:
        return PostgramBorders.pillRadius;
      case PostgramChipSize.large:
        return PostgramBorders.pillRadius;
    }
  }

  Widget _buildContent(BuildContext context, Color effectiveForeground) {
    final children = <Widget>[];

    if (avatar != null) {
      children.add(avatar!);
    }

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
      if (avatar != null || icon != null) {
        children.add(const SizedBox(width: PostgramSpacing.space1));
      }
      children.add(
        Text(
          text!,
          style:
              _getTextStyle(context, size).copyWith(color: effectiveForeground),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    if (closable && onClosePressed != null) {
      children.add(const SizedBox(width: PostgramSpacing.space1));
      children.add(
        GestureDetector(
          onTap: onClosePressed,
          child: Container(
            padding: const EdgeInsets.all(2),
            child: Icon(
              Icons.close,
              size: _getIconSize(size) * 0.75,
              color: effectiveForeground,
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }

  double _getIconSize(PostgramChipSize size) {
    switch (size) {
      case PostgramChipSize.small:
        return PostgramIcons.xs;
      case PostgramChipSize.medium:
        return PostgramIcons.sm;
      case PostgramChipSize.large:
        return PostgramIcons.md;
    }
  }

  TextStyle _getTextStyle(BuildContext context, PostgramChipSize size) {
    switch (size) {
      case PostgramChipSize.small:
        return PostgramTypography.captionSmallStyle(context);
      case PostgramChipSize.medium:
        return PostgramTypography.captionStyle(context);
      case PostgramChipSize.large:
        return PostgramTypography.bodySmallStyle(context);
    }
  }
}

/// Filter chip
class PostgramFilterChip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback? onSelected;

  const PostgramFilterChip({
    super.key,
    required this.text,
    this.selected = false,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramChip(
      text: text,
      variant: PostgramChipVariant.outlined,
      selected: selected,
      onPressed: onSelected,
    );
  }
}

/// Choice chip
class PostgramChoiceChip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback? onSelected;

  const PostgramChoiceChip({
    super.key,
    required this.text,
    this.selected = false,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramChip(
      text: text,
      variant: PostgramChipVariant.filled,
      selected: selected,
      onPressed: onSelected,
    );
  }
}

/// Action chip
class PostgramActionChip extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;

  const PostgramActionChip({
    super.key,
    required this.text,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramChip(
      text: text,
      variant: PostgramChipVariant.filled,
      onPressed: onPressed,
    );
  }
}

/// Tag chip (for hashtags, mentions)
class PostgramTagChip extends StatelessWidget {
  final String text;
  final PostgramTagType type;

  const PostgramTagChip({
    super.key,
    required this.text,
    this.type = PostgramTagType.hashtag,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getColor(type);

    return PostgramChip(
      text: text,
      variant: PostgramChipVariant.filled,
      backgroundColor: color,
    );
  }

  Color _getColor(PostgramTagType type) {
    switch (type) {
      case PostgramTagType.hashtag:
        return PostgramColors.primaryViolet;
      case PostgramTagType.mention:
        return PostgramColors.secondaryViolet;
      case PostgramTagType.url:
        return PostgramColors.info;
    }
  }
}

/// Input chip (with close button)
class PostgramInputChip extends StatelessWidget {
  final String text;
  final VoidCallback? onClose;

  const PostgramInputChip({
    super.key,
    required this.text,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramChip(
      text: text,
      variant: PostgramChipVariant.filled,
      closable: true,
      onClosePressed: onClose,
    );
  }
}

/// Tag type enum
enum PostgramTagType {
  hashtag,
  mention,
  url,
}

/// Legacy compatibility
abstract final class PChip {
  static Widget text(String text) => PostgramChip(text: text);
  static Widget filter(String text,
          {bool selected = false, VoidCallback? onSelected}) =>
      PostgramFilterChip(
        text: text,
        selected: selected,
        onSelected: onSelected,
      );
  static Widget choice(String text,
          {bool selected = false, VoidCallback? onSelected}) =>
      PostgramChoiceChip(
        text: text,
        selected: selected,
        onSelected: onSelected,
      );
  static Widget action(String text, VoidCallback? onPressed) =>
      PostgramActionChip(
        text: text,
        onPressed: onPressed,
      );
  static Widget tag(String text, PostgramTagType type) => PostgramTagChip(
        text: text,
        type: type,
      );
}
