import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/shadows.dart';
import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POSTGRAM AVATAR COMPONENTS
/// ============================================================================
///
/// Avatar components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Avatar size variants
enum PostgramAvatarSize {
  xs,
  sm,
  md,
  lg,
  xl,
  xxl,
}

/// Avatar type variants
enum PostgramAvatarType {
  user,
  group,
  story,
  verified,
  placeholder,
}

/// Base avatar widget
class PostgramAvatar extends StatelessWidget {
  final String? imageUrl;
  final Widget? image;
  final String? name;
  final String? username;
  final PostgramAvatarSize size;
  final PostgramAvatarType type;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final double? borderWidth;
  final bool showOnlineStatus;
  final bool isOnline;
  final bool hasStory;
  final bool isVerified;
  final Widget? badge;
  final bool showName;
  final TextStyle? nameStyle;
  final BoxFit? fit;

  const PostgramAvatar({
    super.key,
    this.imageUrl,
    this.image,
    this.name,
    this.username,
    this.size = PostgramAvatarSize.md,
    this.type = PostgramAvatarType.user,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.borderWidth,
    this.showOnlineStatus = false,
    this.isOnline = false,
    this.hasStory = false,
    this.isVerified = false,
    this.badge,
    this.showName = false,
    this.nameStyle,
    this.fit,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveSize = _getSize(size);
    final badgeSize = effectiveSize * 0.3;
    final borderSize = effectiveSize * 0.08;

    Widget avatar = Container(
      width: effectiveSize,
      height: effectiveSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? _getBackgroundColor(context, type),
        border: borderColor != null
            ? Border.all(
                color: borderColor!,
                width: borderWidth ?? borderSize,
              )
            : null,
        boxShadow: hasStory ? PostgramShadows.storyGlow : null,
      ),
      child: ClipOval(
        child: _buildContent(context, effectiveSize),
      ),
    );

    // Add story ring
    if (hasStory) {
      final palette = context.palette;
      avatar = Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: effectiveSize + 4,
            height: effectiveSize + 4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: palette.brandGradient,
            ),
            child: Container(
              width: effectiveSize + 2,
              height: effectiveSize + 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.card,
              ),
            ),
          ),
          avatar,
        ],
      );
    }

    // Add online status
    if (showOnlineStatus) {
      final palette = context.palette;
      avatar = Stack(
        children: [
          avatar,
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline ? palette.positive : palette.textMuted,
                border: Border.all(
                  color: palette.card,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Add verified badge
    if (isVerified && badge == null) {
      final palette = context.palette;
      avatar = Stack(
        children: [
          avatar,
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: palette.card,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.verified,
                size: badgeSize * 0.6,
                color: palette.brand,
              ),
            ),
          ),
        ],
      );
    }

    // Add custom badge
    if (badge != null) {
      avatar = Stack(
        children: [
          avatar,
          Positioned(
            bottom: 0,
            right: 0,
            child: badge!,
          ),
        ],
      );
    }

    // Add name below avatar
    if (showName && (name != null || username != null)) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          avatar,
          const SizedBox(height: PostgramSpacing.space1),
          Text(
            name ?? username!,
            style: nameStyle ?? PostgramTypography.captionSmallStyle(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }

    return avatar;
  }

  double _getSize(PostgramAvatarSize size) {
    switch (size) {
      case PostgramAvatarSize.xs:
        return 24.0;
      case PostgramAvatarSize.sm:
        return 32.0;
      case PostgramAvatarSize.md:
        return 40.0;
      case PostgramAvatarSize.lg:
        return 48.0;
      case PostgramAvatarSize.xl:
        return 64.0;
      case PostgramAvatarSize.xxl:
        return 96.0;
    }
  }

  Color _getBackgroundColor(BuildContext context, PostgramAvatarType type) {
    final palette = context.palette;

    switch (type) {
      case PostgramAvatarType.group:
        return palette.brand;
      case PostgramAvatarType.story:
        return Colors.transparent;
      case PostgramAvatarType.placeholder:
        return palette.surface;
      default:
        return palette.surface;
    }
  }

  Widget _buildContent(BuildContext context, double size) {
    final palette = context.palette;
    final effectiveTextColor = textColor ?? palette.textPrimary;

    // If image is provided
    if (image != null) {
      return SizedBox.expand(child: image!);
    }

    // If image URL is provided
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: imageUrl!,
        fit: fit ?? BoxFit.cover,
        memCacheWidth: (size * 3).round(),
        errorWidget: (context, url, error) =>
            _buildPlaceholder(size, effectiveTextColor),
        placeholder: (context, url) => Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(palette.brand),
          ),
        ),
      );
    }

    // Build placeholder with initials
    return _buildPlaceholder(size, effectiveTextColor);
  }

  Widget _buildPlaceholder(double size, Color textColor) {
    final initials = _getInitials();

    return Center(
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: PostgramTypography.fontFamily,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  String _getInitials() {
    if (name != null && name!.isNotEmpty) {
      final words = name!.split(' ');
      if (words.length > 1) {
        return '${words[0][0]}${words[1][0]}'.toUpperCase();
      }
      return name![0].toUpperCase();
    }
    if (username != null && username!.isNotEmpty) {
      return username![0].toUpperCase();
    }
    return '?';
  }
}

/// User avatar
class PostgramUserAvatar extends StatelessWidget {
  final String? imageUrl;
  final Widget? image;
  final String? name;
  final String? username;
  final PostgramAvatarSize size;
  final bool showOnlineStatus;
  final bool isOnline;
  final bool hasStory;
  final bool isVerified;
  final bool showName;

  const PostgramUserAvatar({
    super.key,
    this.imageUrl,
    this.image,
    this.name,
    this.username,
    this.size = PostgramAvatarSize.md,
    this.showOnlineStatus = false,
    this.isOnline = false,
    this.hasStory = false,
    this.isVerified = false,
    this.showName = false,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramAvatar(
      imageUrl: imageUrl,
      image: image,
      name: name,
      username: username,
      size: size,
      type: PostgramAvatarType.user,
      showOnlineStatus: showOnlineStatus,
      isOnline: isOnline,
      hasStory: hasStory,
      isVerified: isVerified,
      showName: showName,
    );
  }
}

/// Group avatar
class PostgramGroupAvatar extends StatelessWidget {
  final String? imageUrl;
  final Widget? image;
  final String name;
  final PostgramAvatarSize size;

  const PostgramGroupAvatar({
    super.key,
    this.imageUrl,
    this.image,
    required this.name,
    this.size = PostgramAvatarSize.md,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramAvatar(
      imageUrl: imageUrl,
      image: image,
      name: name,
      size: size,
      type: PostgramAvatarType.group,
    );
  }
}

/// Story avatar
class PostgramStoryAvatar extends StatelessWidget {
  final String? imageUrl;
  final Widget? image;
  final String? name;
  final String? username;
  final PostgramAvatarSize size;
  final bool hasStory;
  final bool isVerified;

  const PostgramStoryAvatar({
    super.key,
    this.imageUrl,
    this.image,
    this.name,
    this.username,
    this.size = PostgramAvatarSize.md,
    this.hasStory = true,
    this.isVerified = false,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramAvatar(
      imageUrl: imageUrl,
      image: image,
      name: name,
      username: username,
      size: size,
      type: PostgramAvatarType.story,
      hasStory: hasStory,
      isVerified: isVerified,
    );
  }
}

/// Placeholder avatar
class PostgramPlaceholderAvatar extends StatelessWidget {
  final PostgramAvatarSize size;
  final IconData? icon;
  final Color? color;

  const PostgramPlaceholderAvatar({
    super.key,
    this.size = PostgramAvatarSize.md,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramAvatar(
      size: size,
      type: PostgramAvatarType.placeholder,
      backgroundColor: color,
      image: icon != null
          ? Icon(icon, size: _getIconSize(size), color: Colors.white)
          : null,
    );
  }

  double _getIconSize(PostgramAvatarSize size) {
    switch (size) {
      case PostgramAvatarSize.xs:
        return 12.0;
      case PostgramAvatarSize.sm:
        return 16.0;
      case PostgramAvatarSize.md:
        return 20.0;
      case PostgramAvatarSize.lg:
        return 24.0;
      case PostgramAvatarSize.xl:
        return 32.0;
      case PostgramAvatarSize.xxl:
        return 48.0;
    }
  }
}

/// Avatar group (stacked avatars)
class PostgramAvatarGroup extends StatelessWidget {
  final List<Widget> avatars;
  final int maxAvatars;
  final double spacing;
  final PostgramAvatarSize size;

  const PostgramAvatarGroup({
    super.key,
    required this.avatars,
    this.maxAvatars = 5,
    this.spacing = -4.0,
    this.size = PostgramAvatarSize.sm,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAvatars = avatars.take(maxAvatars).toList();
    final remainingCount = avatars.length - maxAvatars;

    return Stack(
      children: [
        // Avatars
        for (int i = 0; i < effectiveAvatars.length; i++)
          Positioned(
            left: i * (spacing.abs()),
            child: effectiveAvatars[i],
          ),
        // More count
        if (remainingCount > 0)
          Positioned(
            left: effectiveAvatars.length * (spacing.abs()),
            child: Container(
              width: _getSize(size),
              height: _getSize(size),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.palette.surface,
                border: Border.all(
                  color: context.palette.card,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  '+$remainingCount',
                  style: PostgramTypography.captionSmallStyle(context).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  double _getSize(PostgramAvatarSize size) {
    switch (size) {
      case PostgramAvatarSize.xs:
        return 24.0;
      case PostgramAvatarSize.sm:
        return 32.0;
      case PostgramAvatarSize.md:
        return 40.0;
      case PostgramAvatarSize.lg:
        return 48.0;
      case PostgramAvatarSize.xl:
        return 64.0;
      case PostgramAvatarSize.xxl:
        return 96.0;
    }
  }
}

/// Legacy compatibility
abstract final class PAvatar {
  static Widget user({String? imageUrl, String? name, double size = 40}) =>
      PostgramUserAvatar(
        imageUrl: imageUrl,
        name: name,
        size: _getSize(size),
      );

  static Widget group(
          {String? imageUrl, required String name, double size = 40}) =>
      PostgramGroupAvatar(
        imageUrl: imageUrl,
        name: name,
        size: _getSize(size),
      );

  static Widget placeholder({double size = 40}) => PostgramPlaceholderAvatar(
        size: _getSize(size),
      );

  static PostgramAvatarSize _getSize(double value) {
    if (value <= 24) return PostgramAvatarSize.xs;
    if (value <= 32) return PostgramAvatarSize.sm;
    if (value <= 40) return PostgramAvatarSize.md;
    if (value <= 48) return PostgramAvatarSize.lg;
    if (value <= 64) return PostgramAvatarSize.xl;
    return PostgramAvatarSize.xxl;
  }
}
