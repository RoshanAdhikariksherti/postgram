import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/spacing.dart';


/// ============================================================================
/// POSTGRAM LIST COMPONENTS
/// ============================================================================
///
/// List components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Base list widget with consistent styling
class PostgramList extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final double? spacing;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  const PostgramList({
    super.key,
    required this.children,
    this.padding,
    this.spacing,
    this.physics,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding:
          padding ?? const EdgeInsets.symmetric(vertical: PostgramSpacing.space1),
      physics: physics,
      shrinkWrap: shrinkWrap,
      children: [
        for (int i = 0; i < children.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i < children.length - 1
                  ? (spacing ?? PostgramSpacing.space2)
                  : 0,
            ),
            child: children[i],
          ),
      ],
    );
  }
}

/// List tile with consistent styling
class PostgramListTile extends StatelessWidget {
  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool disabled;
  final EdgeInsetsGeometry? padding;
  final double? height;

  const PostgramListTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.disabled = false,
    this.padding,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final effectivePadding = padding ??
        const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space3,
        );

    return InkWell(
      onTap: disabled ? null : onTap,
      onLongPress: disabled ? null : onLongPress,
      borderRadius: PostgramBorders.standardRadius,
      child: Container(
        height: height,
        padding: effectivePadding,
        child: Row(
          children: [
            if (leading != null)
              Padding(
                padding: const EdgeInsets.only(right: PostgramSpacing.space3),
                child: leading!,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null) title!,
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: PostgramSpacing.space1),
                      child: subtitle!,
                    ),
                ],
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: PostgramSpacing.space3),
                child: trailing!,
              ),
          ],
        ),
      ),
    );
  }
}

/// Section header for lists
class PostgramListSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  const PostgramListSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ??
          const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space2,
          ),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Theme.of(context).brightness == Brightness.dark
                  ? PostgramColors.textPrimaryDark
                  : PostgramColors.textPrimaryLight,
            ),
          ),
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(left: PostgramSpacing.space2),
              child: trailing!,
            ),
        ],
      ),
    );
  }
}

/// Divider for list sections
class PostgramListDivider extends StatelessWidget {
  final double? height;
  final double? thickness;
  final EdgeInsetsGeometry? indent;
  final EdgeInsetsGeometry? endIndent;

  const PostgramListDivider({
    super.key,
    this.height,
    this.thickness,
    this.indent,
    this.endIndent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color =
        isDark ? PostgramColors.borderDark : PostgramColors.borderLight;

    return Divider(
      height: height,
      thickness: thickness ?? PostgramBorders.hairline,
      indent: indent?.horizontal,
      endIndent: endIndent?.horizontal,
      color: color,
    );
  }
}

/// Swipeable list item (for actions like delete, archive)
class PostgramSwipeableListItem extends StatelessWidget {
  final Widget child;
  final Widget? background;
  final Widget? secondaryBackground;
  final double? dismissThresholds;
  final VoidCallback? onDismissed;
  final String? dismissDirection;

  const PostgramSwipeableListItem({
    super.key,
    required this.child,
    this.background,
    this.secondaryBackground,
    this.dismissThresholds,
    this.onDismissed,
    this.dismissDirection,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(child),
      background: background,
      secondaryBackground: secondaryBackground,
      dismissThresholds: dismissThresholds != null
          ? {DismissDirection.startToEnd: dismissThresholds!}
          : {},
      onDismissed: (direction) => onDismissed?.call(),
      direction: dismissDirection != null
          ? DismissDirection.startToEnd
          : DismissDirection.horizontal,
      child: child,
    );
  }
}

/// Pull to refresh list
class PostgramRefreshList extends StatelessWidget {
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;

  const PostgramRefreshList({
    super.key,
    required this.children,
    this.onRefresh,
    this.padding,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh ?? () async {},
      color: PostgramColors.primaryViolet,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? PostgramColors.darkSurface
          : PostgramColors.whiteSurface,
      child: PostgramList(
        children: children,
        padding: padding,
        physics: physics ?? const AlwaysScrollableScrollPhysics(),
      ),
    );
  }
}

/// Infinite scroll list
class PostgramInfiniteList extends StatelessWidget {
  final List<Widget> children;
  final bool hasMore;
  final Future<void> Function()? onLoadMore;
  final Widget? loadingIndicator;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;

  const PostgramInfiniteList({
    super.key,
    required this.children,
    this.hasMore = true,
    this.onLoadMore,
    this.loadingIndicator,
    this.padding,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramRefreshList(
      children: [
        ...children,
        if (hasMore && onLoadMore != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(PostgramSpacing.space4),
              child: loadingIndicator ??
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                        PostgramColors.primaryViolet),
                  ),
            ),
          ),
      ],
      padding: padding,
      physics: physics,
    );
  }
}

/// Grid list
class PostgramGridList extends StatelessWidget {
  final List<Widget> children;
  final int crossAxisCount;
  final double? childAspectRatio;
  final double? crossAxisSpacing;
  final double? mainAxisSpacing;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;

  const PostgramGridList({
    super.key,
    required this.children,
    this.crossAxisCount = 2,
    this.childAspectRatio,
    this.crossAxisSpacing,
    this.mainAxisSpacing,
    this.padding,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: crossAxisCount,
      childAspectRatio: childAspectRatio ?? 1.0,
      crossAxisSpacing: crossAxisSpacing ?? PostgramSpacing.space2,
      mainAxisSpacing: mainAxisSpacing ?? PostgramSpacing.space2,
      padding: padding ?? const EdgeInsets.all(PostgramSpacing.space2),
      physics: physics,
      shrinkWrap: true,
      children: children,
    );
  }
}

/// Staggered grid list
class PostgramStaggeredGridList extends StatelessWidget {
  final List<Widget> children;
  final int crossAxisCount;
  final double? mainAxisSpacing;
  final double? crossAxisSpacing;
  final EdgeInsetsGeometry? padding;

  const PostgramStaggeredGridList({
    super.key,
    required this.children,
    this.crossAxisCount = 2,
    this.mainAxisSpacing,
    this.crossAxisSpacing,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: mainAxisSpacing ?? PostgramSpacing.space2,
      crossAxisSpacing: crossAxisSpacing ?? PostgramSpacing.space2,
      padding: padding ?? const EdgeInsets.all(PostgramSpacing.space2),
      shrinkWrap: true,
      children: children,
    );
  }
}

/// Legacy compatibility
abstract final class PList {
  static Widget list(List<Widget> children) => PostgramList(children: children);
  static Widget tile(
          {Widget? leading,
          Widget? title,
          Widget? trailing,
          VoidCallback? onTap}) =>
      PostgramListTile(
        leading: leading,
        title: title,
        trailing: trailing,
        onTap: onTap,
      );
}
