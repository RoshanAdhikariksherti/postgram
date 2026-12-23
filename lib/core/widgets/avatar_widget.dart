import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Avatar widget that uses palette tokens.
class AvatarWidget extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double radius;
  final bool isOnline;
  final VoidCallback? onTap;

  const AvatarWidget({
    super.key,
    this.photoUrl,
    required this.name,
    this.radius = 20,
    this.isOnline = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final initials = name.isNotEmpty
        ? name
            .trim()
            .split(' ')
            .map((e) => e.isNotEmpty ? e[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    Widget avatarContent;
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      avatarContent = ClipOval(
        child: CachedNetworkImage(
          imageUrl: photoUrl!,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          // Avatars render tiny; decoding full-res photos is wasted work.
          memCacheWidth: (radius * 2 * 3).round(),
          placeholder: (context, url) => _buildFallback(context, initials),
          errorWidget: (context, url, error) => _buildFallback(context, initials),
        ),
      );
    } else {
      avatarContent = _buildFallback(context, initials);
    }

    if (onTap != null) {
      avatarContent = GestureDetector(onTap: onTap, child: avatarContent);
    }

    if (!isOnline) return avatarContent;

    return Stack(
      children: [
        avatarContent,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: radius * 0.55,
            height: radius * 0.55,
            decoration: BoxDecoration(
              color: palette.positive,
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.background,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallback(BuildContext context, String initials) {
    final palette = context.palette;
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette.brand,
      child: Text(
        initials,
        style: TextStyle(
          color: palette.onBrand,
          fontSize: radius * 0.75,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
