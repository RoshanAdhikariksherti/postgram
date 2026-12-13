import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Progressive network image with automatic Cloudinary CDN resizing,
/// skeleton shimmer placeholder, smooth fade-in, and clean error fallback.
class ProgressiveImage extends StatelessWidget {
  const ProgressiveImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = 0,
    this.cdnWidth = 1080,
    this.heroTag,
    this.semanticLabel,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double borderRadius;
  final int cdnWidth;
  final Object? heroTag;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final optimized = MediaStorageService.optimizedImageUrl(
      url,
      width: cdnWidth,
    );
    final palette = context.palette;

    Widget image = CachedNetworkImage(
      imageUrl: optimized,
      width: width,
      height: height,
      fit: fit,
      fadeInDuration: Motion.of(context, Motion.short),
      fadeOutDuration: Motion.of(context, Motion.instant),
      placeholder: (context, _) => SkeletonShimmer(
        width: width ?? double.infinity,
        height: height ?? 180,
        borderRadius: borderRadius,
      ),
      errorWidget: (context, _, __) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: palette.elevated,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.broken_image_outlined,
          color: palette.textMuted,
          size: 28,
        ),
      ),
    );

    if (borderRadius > 0) {
      image = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: image,
      );
    }

    if (heroTag != null && !Motion.reduced(context)) {
      image = Hero(tag: heroTag!, child: image);
    }

    if (semanticLabel != null && semanticLabel!.isNotEmpty) {
      image = Semantics(image: true, label: semanticLabel, child: image);
    }

    return image;
  }
}

/// Wraps any media widget in a [Hero] transition when reduced motion is off.
class HeroMedia extends StatelessWidget {
  const HeroMedia({
    super.key,
    required this.tag,
    required this.child,
  });

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return child;
    return Hero(tag: tag, child: child);
  }
}
