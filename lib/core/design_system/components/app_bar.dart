import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/design_system/borders.dart';
import 'package:postgram/core/design_system/icons.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/theme/design_tokens.dart';


/// ============================================================================
/// POSTGRAM APP BAR COMPONENTS
/// ============================================================================
///
/// Custom app bars for different screen types using palette tokens.
/// Inspired by: Telegram, WhatsApp, Instagram
///
/// ============================================================================

/// Main App Bar - Used for most screens
class PostgramAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showBackButton;
  final bool centerTitle;
  final double? elevation;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final EdgeInsetsGeometry? titlePadding;
  final double? height;

  const PostgramAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.showBackButton = true,
    this.centerTitle = true,
    this.elevation,
    this.backgroundColor,
    this.foregroundColor,
    this.titlePadding,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effectiveBackground = backgroundColor ?? palette.bar;
    final effectiveForeground = foregroundColor ?? palette.textPrimary;

    return AppBar(
      backgroundColor: effectiveBackground,
      foregroundColor: effectiveForeground,
      elevation: elevation ?? 0,
      centerTitle: centerTitle,
      leading: leading ?? (showBackButton ? _buildBackButton(context) : null),
      title: titleWidget ?? (title != null ? _buildTitle(context, title!) : null),
      actions: actions,
      titleSpacing: PostgramSpacing.screenPaddingHorizontal,
      toolbarHeight: height ?? PostgramSpacing.appBarHeight,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      icon: const Icon(
        PostgramIcons.back,
        size: PostgramIcons.lg,
      ),
      onPressed: () => Navigator.maybePop(context),
      tooltip: 'Back',
    );
  }

  Widget _buildTitle(BuildContext context, String text) {
    final palette = context.palette;
    return Text(
      text,
      style: PostgramTypography.heading3Style(context).copyWith(
        color: foregroundColor ?? palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Size get preferredSize =>
      Size.fromHeight(height ?? PostgramSpacing.appBarHeight);
}

/// Search App Bar - For search screens
class PostgramSearchAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onBackPressed;
  final String? hintText;
  final bool autoFocus;

  const PostgramSearchAppBar({
    super.key,
    this.controller,
    this.onChanged,
    this.onSearchPressed,
    this.onBackPressed,
    this.hintText = 'Search...',
    this.autoFocus = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppBar(
      backgroundColor: palette.bar,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(PostgramIcons.back, size: PostgramIcons.lg),
        onPressed: onBackPressed ?? () => Navigator.maybePop(context),
        tooltip: 'Back',
      ),
      title: _buildSearchField(context),
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final palette = context.palette;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      autofocus: autoFocus,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: PostgramTypography.bodyStyle(context).copyWith(
          color: palette.textMuted,
        ),
        prefixIcon: Icon(
          PostgramIcons.search,
          size: PostgramIcons.sm,
          color: palette.textMuted,
        ),
        border: const OutlineInputBorder(
          borderRadius: PostgramBorders.pillRadius,
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: palette.elevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.space4,
          vertical: PostgramSpacing.space2,
        ),
      ),
      style: PostgramTypography.bodyStyle(context).copyWith(color: palette.textPrimary),
      cursorColor: palette.brand,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(PostgramSpacing.appBarHeight);
}

/// Profile App Bar - For profile screens
class PostgramProfileAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String username;
  final String? subtitle;
  final Widget? avatar;
  final List<Widget>? actions;
  final VoidCallback? onBackPressed;

  const PostgramProfileAppBar({
    super.key,
    required this.username,
    this.subtitle,
    this.avatar,
    this.actions,
    this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppBar(
      backgroundColor: palette.bar,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(PostgramIcons.back, size: PostgramIcons.lg),
        onPressed: onBackPressed ?? () => Navigator.maybePop(context),
        tooltip: 'Back',
      ),
      title: _buildProfileTitle(context),
      actions: actions,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    );
  }

  Widget _buildProfileTitle(BuildContext context) {
    final palette = context.palette;

    return Row(
      children: [
        if (avatar != null) ...[
          avatar!,
          const SizedBox(width: PostgramSpacing.space3),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              username,
              style: PostgramTypography.heading3Style(context).copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: PostgramTypography.captionStyle(context).copyWith(
                  color: palette.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(PostgramSpacing.appBarHeight);
}

/// Tab App Bar - For screens with tabs
class PostgramTabAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget> tabs;
  final List<Widget>? actions;
  final VoidCallback? onBackPressed;
  final bool centerTitle;

  const PostgramTabAppBar({
    super.key,
    required this.title,
    required this.tabs,
    this.actions,
    this.onBackPressed,
    this.centerTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppBar(
      backgroundColor: palette.bar,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      leading: onBackPressed != null
          ? IconButton(
              icon: const Icon(PostgramIcons.back, size: PostgramIcons.lg),
              onPressed: onBackPressed,
              tooltip: 'Back',
            )
          : null,
      title: AppBarTitleWithLogo(child: Text(
        title,
        style: PostgramTypography.heading3Style(context).copyWith(
          color: palette.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      )),
      actions: actions,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(40),
        child: TabBar(
          tabs: tabs,
          indicatorColor: palette.brand,
          indicatorWeight: 2,
          labelColor: palette.brand,
          unselectedLabelColor: palette.textMuted,
          isScrollable: tabs.length > 3,
        ),
      ),
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: centerTitle,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(
        PostgramSpacing.appBarHeight + 40,
      );
}

/// Brand App Bar - With gradient background
class PostgramBrandAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showBackButton;
  final bool centerTitle;

  const PostgramBrandAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.showBackButton = true,
    this.centerTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.onBrand,
      elevation: 0,
      leading: leading ?? (showBackButton ? _buildBackButton(context) : null),
      title: AppBarTitleWithLogo(child: Text(
        title,
        style: PostgramTypography.heading3Style(context).copyWith(
          color: palette.onBrand,
          fontWeight: FontWeight.w600,
        ),
      )),
      actions: actions
          ?.map((action) => Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: PostgramSpacing.space2),
                child: action,
              ))
          .toList(),
      centerTitle: centerTitle,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: palette.brandGradient,
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    final palette = context.palette;
    return IconButton(
      icon: const Icon(PostgramIcons.back, size: PostgramIcons.lg),
      onPressed: () => Navigator.maybePop(context),
      color: palette.onBrand,
      tooltip: 'Back',
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(PostgramSpacing.appBarHeight);
}
