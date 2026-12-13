import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/icons.dart';
import 'package:postgram/core/design_system/shadows.dart';
import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POSTGRAM CARD COMPONENTS
/// ============================================================================
///
/// Card components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Card variant types
enum PostgramCardVariant {
  elevated,
  filled,
  outlined,
  ghost,
}

/// Card size types
enum PostgramCardSize {
  small,
  medium,
  large,
}

/// Base card widget
class PostgramCard extends StatelessWidget {
  final Widget? child;
  final List<Widget>? children;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? shadow;
  final PostgramCardVariant variant;
  final PostgramCardSize size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool clickable;
  final double? elevation;

  const PostgramCard({
    super.key,
    this.child,
    this.children,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.shadow,
    this.variant = PostgramCardVariant.filled,
    this.size = PostgramCardSize.medium,
    this.onTap,
    this.onLongPress,
    this.clickable = false,
    this.elevation,
  }) : assert(child != null || children != null,
            'Card must have child or children');

  @override
  Widget build(BuildContext context) {
    // Determine colors and styles
    final effectiveBackground =
        backgroundColor ?? _getBackgroundColor(context, variant);
    final effectiveBorderColor =
        borderColor ?? _getBorderColor(context, variant);
    final effectiveBorderWidth = borderWidth ?? _getBorderWidth(variant);
    final effectiveBorderRadius = borderRadius ?? _getBorderRadius(size);
    final effectiveShadow = shadow ?? _getShadow(context, variant, elevation);
    final effectivePadding = padding ?? _getPadding(size);
    final effectiveMargin = margin ?? _getMargin(size);

    // Build the card content
    Widget content = Container(
      padding: effectivePadding,
      margin: effectiveMargin,
      decoration: BoxDecoration(
        color: effectiveBackground,
        borderRadius: effectiveBorderRadius,
        border: effectiveBorderWidth > 0
            ? Border.all(
                color: effectiveBorderColor, width: effectiveBorderWidth)
            : null,
        boxShadow: effectiveShadow,
      ),
      child: child ?? Column(children: children!),
    );

    // Wrap with gesture detector if clickable
    if (clickable || onTap != null) {
      content = InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: effectiveBorderRadius,
        child: content,
      );
    }

    return content;
  }

  Color _getBackgroundColor(BuildContext context, PostgramCardVariant variant) {
    final palette = context.palette;

    switch (variant) {
      case PostgramCardVariant.elevated:
        return palette.elevated;
      case PostgramCardVariant.filled:
        return palette.card;
      case PostgramCardVariant.outlined:
      case PostgramCardVariant.ghost:
        return Colors.transparent;
    }
  }

  Color _getBorderColor(BuildContext context, PostgramCardVariant variant) {
    final palette = context.palette;

    switch (variant) {
      case PostgramCardVariant.outlined:
        return palette.border;
      default:
        return Colors.transparent;
    }
  }

  double _getBorderWidth(PostgramCardVariant variant) {
    switch (variant) {
      case PostgramCardVariant.outlined:
        return PostgramBorders.hairline;
      default:
        return 0;
    }
  }

  BorderRadius _getBorderRadius(PostgramCardSize size) {
    switch (size) {
      case PostgramCardSize.small:
        return PostgramBorders.standardRadius;
      case PostgramCardSize.medium:
        return PostgramBorders.standardRadius;
      case PostgramCardSize.large:
        return PostgramBorders.mediumRadius;
    }
  }

  List<BoxShadow>? _getShadow(
      BuildContext context, PostgramCardVariant variant, double? elevation) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (elevation != null) {
      return PostgramShadows.fromElevation(context, elevation.toInt());
    }

    switch (variant) {
      case PostgramCardVariant.elevated:
        return isDark ? PostgramShadows.darkSmall : PostgramShadows.small;
      default:
        return PostgramShadows.none;
    }
  }

  EdgeInsetsGeometry _getPadding(PostgramCardSize size) {
    switch (size) {
      case PostgramCardSize.small:
        return const EdgeInsets.all(PostgramSpacing.space3);
      case PostgramCardSize.medium:
        return const EdgeInsets.all(PostgramSpacing.space4);
      case PostgramCardSize.large:
        return const EdgeInsets.all(PostgramSpacing.space6);
    }
  }

  EdgeInsetsGeometry _getMargin(PostgramCardSize size) {
    return EdgeInsets.zero;
  }
}

/// Elevated card with shadow
class PostgramElevatedCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double elevation;
  final bool clickable;
  final VoidCallback? onTap;

  const PostgramElevatedCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.elevation = 2,
    this.clickable = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramCard(
      child: child,
      padding: padding,
      margin: margin,
      variant: PostgramCardVariant.elevated,
      elevation: elevation,
      clickable: clickable,
      onTap: onTap,
    );
  }
}

/// Filled card without shadow
class PostgramFilledCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final bool clickable;
  final VoidCallback? onTap;

  const PostgramFilledCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.clickable = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramCard(
      child: child,
      padding: padding,
      margin: margin,
      backgroundColor: backgroundColor,
      variant: PostgramCardVariant.filled,
      clickable: clickable,
      onTap: onTap,
    );
  }
}

/// Outlined card with border
class PostgramOutlinedCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final bool clickable;
  final VoidCallback? onTap;

  const PostgramOutlinedCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderColor,
    this.clickable = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramCard(
      child: child,
      padding: padding,
      margin: margin,
      borderColor: borderColor,
      variant: PostgramCardVariant.outlined,
      clickable: clickable,
      onTap: onTap,
    );
  }
}

/// Link preview card
class PostgramLinkPreviewCard extends StatelessWidget {
  final String url;
  final String? title;
  final String? description;
  final String? domain;
  final String? imageUrl;
  final Widget? image;
  final Widget? icon;
  final String? timestamp;
  final bool isVerified;
  final bool showActions;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;
  final Color? backgroundColor;

  const PostgramLinkPreviewCard({
    super.key,
    required this.url,
    this.title,
    this.description,
    this.domain,
    this.imageUrl,
    this.image,
    this.icon,
    this.timestamp,
    this.isVerified = false,
    this.showActions = true,
    this.onEdit,
    this.onRemove,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveBackground = backgroundColor ??
        (isDark ? PostgramColors.darkSurface : PostgramColors.whiteSurface);

    return Container(
      decoration: BoxDecoration(
        color: effectiveBackground,
        borderRadius: PostgramBorders.standardRadius,
        border: Border.all(
          color:
              isDark ? PostgramColors.borderDark : PostgramColors.borderLight,
          width: PostgramBorders.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Link preview image/header
          if (image != null)
            ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: PostgramBorders.standardRadius.topLeft,
              ),
              child: image!,
            ),
          if (image != null)
            Divider(
                height: 0,
                color: isDark
                    ? PostgramColors.borderDark
                    : PostgramColors.borderLight),

          // Content
          Padding(
            padding: const EdgeInsets.all(PostgramSpacing.space3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: PostgramSpacing.space2,
              children: [
                // Icon and title row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: PostgramSpacing.space2,
                  children: [
                    // Icon or avatar
                    if (icon != null) icon!,
                    if (icon != null && (title != null || domain != null))
                      Expanded(
                        child: _buildTitleSection(context, isDark),
                      ),
                    if (icon == null && (title != null || domain != null))
                      Expanded(
                        child: _buildTitleSection(context, isDark),
                      ),
                    // Verified badge
                    if (isVerified)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PostgramSpacing.space1,
                          vertical: PostgramSpacing.space1,
                        ),
                        decoration: const BoxDecoration(
                          color: PostgramColors.primaryViolet,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          size: PostgramIcons.xs,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),

                // Title (if not in row)
                if (icon == null && title != null)
                  Text(
                    title!,
                    style: PostgramTypography.heading3Style(context).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                // Description
                if (description != null && description!.isNotEmpty)
                  Text(
                    description!,
                    style: PostgramTypography.bodySmallStyle(context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                // Domain and timestamp
                if (domain != null || timestamp != null)
                  Row(
                    children: [
                      if (domain != null)
                        Row(
                          children: [
                            Icon(
                              Icons.language,
                              size: PostgramIcons.xs,
                              color: isDark
                                  ? PostgramColors.textMutedDark
                                  : PostgramColors.textMutedLight,
                            ),
                            const SizedBox(width: PostgramSpacing.space1),
                            Text(
                              domain!,
                              style:
                                  PostgramTypography.captionSmallStyle(context),
                            ),
                          ],
                        ),
                      if (domain != null && timestamp != null)
                        Container(
                          width: 4,
                          height: 4,
                          margin: const EdgeInsets.symmetric(
                              horizontal: PostgramSpacing.space2),
                          decoration: BoxDecoration(
                            color: isDark
                                ? PostgramColors.textMutedDark
                                : PostgramColors.textMutedLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                      if (timestamp != null)
                        Text(
                          timestamp!,
                          style: PostgramTypography.captionSmallStyle(context),
                        ),
                    ],
                  ),
              ],
            ),
          ),

          // Actions
          if (showActions) _buildActionsRow(context, isDark),
        ],
      ),
    );
  }

  Widget _buildTitleSection(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PostgramSpacing.space1,
      children: [
        if (title != null)
          Text(
            title!,
            style: PostgramTypography.heading4Style(context).copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (domain != null)
          Text(
            domain!,
            style: PostgramTypography.captionSmallStyle(context).copyWith(
              color: isDark
                  ? PostgramColors.textMutedDark
                  : PostgramColors.textMutedLight,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }

  Widget _buildActionsRow(BuildContext context, bool isDark) {
    final dividerColor =
        isDark ? PostgramColors.borderDark : PostgramColors.borderLight;

    return Column(
      children: [
        Divider(height: 0, color: dividerColor),
        Padding(
          padding: const EdgeInsets.all(PostgramSpacing.space3),
          child: Row(
            children: [
              // Edit button
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: PostgramIcons.sm,
                    color: PostgramColors.primaryViolet,
                  ),
                  label: Text(
                    'Edit',
                    style:
                        PostgramTypography.buttonSmallStyle(context).copyWith(
                      color: PostgramColors.primaryViolet,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: PostgramColors.primaryViolet,
                    padding: const EdgeInsets.symmetric(
                      horizontal: PostgramSpacing.space3,
                      vertical: PostgramSpacing.space2,
                    ),
                    side: const BorderSide(
                      color: PostgramColors.primaryViolet,
                      width: PostgramBorders.hairline,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: PostgramBorders.standardRadius,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: PostgramSpacing.space3),
              // Remove button
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRemove,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: PostgramIcons.sm,
                    color: PostgramColors.error,
                  ),
                  label: Text(
                    'Remove',
                    style:
                        PostgramTypography.buttonSmallStyle(context).copyWith(
                      color: PostgramColors.error,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: PostgramColors.error,
                    padding: const EdgeInsets.symmetric(
                      horizontal: PostgramSpacing.space3,
                      vertical: PostgramSpacing.space2,
                    ),
                    side: const BorderSide(
                      color: PostgramColors.error,
                      width: PostgramBorders.hairline,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: PostgramBorders.standardRadius,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Media card (for images, videos)
class PostgramMediaCard extends StatelessWidget {
  final Widget media;
  final String? title;
  final String? subtitle;
  final Widget? overlay;
  final bool clickable;
  final VoidCallback? onTap;
  final double aspectRatio;

  const PostgramMediaCard({
    super.key,
    required this.media,
    this.title,
    this.subtitle,
    this.overlay,
    this.clickable = false,
    this.onTap,
    this.aspectRatio = 16 / 9,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Media
          AspectRatio(
            aspectRatio: aspectRatio,
            child: ClipRRect(
              borderRadius: PostgramBorders.standardRadius,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  media,
                  if (overlay != null) Positioned.fill(child: overlay!),
                ],
              ),
            ),
          ),

          // Content
          if (title != null || subtitle != null)
            Padding(
              padding: const EdgeInsets.all(PostgramSpacing.space3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: PostgramSpacing.space1,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: PostgramTypography.heading4Style(context).copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: PostgramTypography.bodySmallStyle(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
        ],
      ),
      variant: PostgramCardVariant.filled,
      clickable: clickable,
      onTap: onTap,
    );
  }
}

/// User card (for profiles, etc.)
class PostgramUserCard extends StatelessWidget {
  final Widget avatar;
  final String username;
  final String? displayName;
  final String? bio;
  final Widget? trailing;
  final bool clickable;
  final VoidCallback? onTap;

  const PostgramUserCard({
    super.key,
    required this.avatar,
    required this.username,
    this.displayName,
    this.bio,
    this.trailing,
    this.clickable = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramCard(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space3),
        child: Row(
          children: [
            // Avatar
            avatar,
            const SizedBox(width: PostgramSpacing.space3),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: PostgramSpacing.space1,
                children: [
                  Row(
                    children: [
                      Text(
                        displayName ?? username,
                        style:
                            PostgramTypography.heading4Style(context).copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (displayName != null)
                        Padding(
                          padding:
                              const EdgeInsets.only(left: PostgramSpacing.space1),
                          child: Text(
                            '@$username',
                            style: PostgramTypography.captionStyle(context)
                                .copyWith(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? PostgramColors.textMutedDark
                                  : PostgramColors.textMutedLight,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (bio != null)
                    Text(
                      bio!,
                      style: PostgramTypography.bodySmallStyle(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

            // Trailing
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: PostgramSpacing.space2),
                child: trailing!,
              ),
          ],
        ),
      ),
      variant: PostgramCardVariant.filled,
      clickable: clickable,
      onTap: onTap,
    );
  }
}

/// Stat card (for showing counts)
class PostgramStatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? valueColor;

  const PostgramStatCard({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveIconColor = iconColor ??
        (isDark ? PostgramColors.textMutedDark : PostgramColors.textMutedLight);

    return PostgramCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(
              icon,
              size: PostgramIcons.md,
              color: effectiveIconColor,
            ),
          if (icon != null) const SizedBox(height: PostgramSpacing.space1),
          Text(
            value,
            style: PostgramTypography.heading2Style(context).copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          Text(
            label,
            style: PostgramTypography.captionSmallStyle(context),
          ),
        ],
      ),
      variant: PostgramCardVariant.filled,
      padding: const EdgeInsets.all(PostgramSpacing.space3),
    );
  }
}

/// Empty state card
class PostgramEmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const PostgramEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PostgramCard(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: PostgramIcons.xl,
              color: isDark
                  ? PostgramColors.textMutedDark
                  : PostgramColors.textMutedLight,
            ),
            const SizedBox(height: PostgramSpacing.space4),
            Text(
              title,
              style: PostgramTypography.heading3Style(context),
              textAlign: TextAlign.center,
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space2),
                child: Text(
                  message!,
                  style: PostgramTypography.bodySmallStyle(context),
                  textAlign: TextAlign.center,
                ),
              ),
            if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: PostgramSpacing.space6),
                child: action!,
              ),
          ],
        ),
      ),
      variant: PostgramCardVariant.filled,
    );
  }
}

/// Legacy compatibility
abstract final class PCard {
  static Widget elevated(Widget child) => PostgramElevatedCard(child: child);
  static Widget filled(Widget child) => PostgramFilledCard(child: child);
  static Widget outlined(Widget child) => PostgramOutlinedCard(child: child);
}
