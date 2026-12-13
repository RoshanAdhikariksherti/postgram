import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Hero media widget for shared element transitions.
///
/// Wraps media content (image, video) with hero animation support
/// for seamless transitions between screens.
class HeroMedia extends StatelessWidget {
  const HeroMedia({
    super.key,
    required this.tag,
    required this.child,
    this.placeholder,
    this.onTap,
    this.transitionOnUserGestures = true,
    this.flightShuttleBuilder,
    this.placeholderBuilder,
  });

  /// Hero tag for shared element transition.
  final String tag;

  /// Media content widget.
  final Widget child;

  /// Placeholder while hero animates.
  final Widget? placeholder;

  /// Tap handler.
  final VoidCallback? onTap;

  /// Whether to transition on user gestures.
  final bool transitionOnUserGestures;

  /// Custom flight shuttle builder.
  final HeroFlightShuttleBuilder? flightShuttleBuilder;

  /// Placeholder builder.
  final Widget Function(BuildContext, Size, Widget?)? placeholderBuilder;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Hero(
      tag: tag,
      transitionOnUserGestures: transitionOnUserGestures,
      flightShuttleBuilder: flightShuttleBuilder,
      placeholderBuilder:
          placeholderBuilder ??
          (context, size, widget) =>
              placeholder ??
              Container(
                width: size.width,
                height: size.height,
                color: palette.skeleton,
                child: const Center(child: CircularProgressIndicator()),
              ),
      child: GestureDetector(onTap: onTap, child: child),
    );
  }
}

/// Hero image with shared element transition.
class HeroImage extends StatelessWidget {
  const HeroImage({
    super.key,
    required this.tag,
    required this.image,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.onTap,
  });

  final String tag;
  final ImageProvider image;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final safeWidth = width != null && width!.isFinite
        ? width!.clamp(0.0, 10000.0).toDouble()
        : null;
    final safeHeight = height != null && height!.isFinite
        ? height!.clamp(0.0, 10000.0).toDouble()
        : null;

    return Hero(
      tag: tag,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: borderRadius ?? BorderRadius.zero,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : safeWidth;
              final availableHeight = constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : safeHeight;
              return Image(
                image: image,
                width: safeWidth ?? availableWidth,
                height: safeHeight ?? availableHeight,
                fit: fit,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return placeholder ??
                      Container(
                        width: safeWidth ?? availableWidth,
                        height: safeHeight ?? availableHeight,
                        color: palette.skeleton,
                        child: const Center(child: CircularProgressIndicator()),
                      );
                },
                errorBuilder: (context, error, stackTrace) =>
                    errorWidget ??
                    Container(
                      width: safeWidth ?? availableWidth,
                      height: safeHeight ?? availableHeight,
                      color: palette.skeleton,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: palette.textMuted,
                          size: 48,
                        ),
                      ),
                    ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Hero video with shared element transition.
class HeroVideo extends StatelessWidget {
  const HeroVideo({
    super.key,
    required this.tag,
    required this.child,
    this.width,
    this.height,
    this.borderRadius,
    this.placeholder,
    this.onTap,
  });

  final String tag;
  final Widget child;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: tag,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: borderRadius ?? BorderRadius.zero,
          child: SizedBox(
            width: width != null && width!.isFinite
                ? width!.clamp(0.0, 10000.0).toDouble()
                : null,
            height: height != null && height!.isFinite
                ? height!.clamp(0.0, 10000.0).toDouble()
                : null,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                child,
                if (placeholder != null) Positioned.fill(child: placeholder!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hero avatar with shared element transition.
class HeroAvatar extends StatelessWidget {
  const HeroAvatar({
    super.key,
    required this.tag,
    this.imageUrl,
    this.radius = 32,
    this.backgroundColor,
    this.child,
    this.onTap,
  });

  final String tag;
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Widget? child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final safeRadius = radius.isFinite ? radius.clamp(0.0, 1000.0) : 32.0;
    final normalizedUrl = imageUrl?.trim();
    final validUrl = normalizedUrl != null && normalizedUrl.isNotEmpty;

    return Hero(
      tag: tag,
      child: GestureDetector(
        onTap: onTap,
        child: CircleAvatar(
          radius: safeRadius,
          backgroundImage: validUrl
              ? CachedNetworkImageProvider(normalizedUrl)
              : null,
          backgroundColor: backgroundColor ?? palette.brandSoft,
          child: !validUrl
              ? (child ??
                    Icon(
                      Icons.person_rounded,
                      size: safeRadius,
                      color: palette.brand,
                    ))
              : null,
        ),
      ),
    );
  }
}

/// Shared element transition wrapper for any widget.
class SharedElementTransition extends StatelessWidget {
  const SharedElementTransition({
    super.key,
    required this.tag,
    required this.child,
    this.placeholder,
    this.onTap,
  });

  final String tag;
  final Widget child;
  final Widget? placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Hero(
      tag: tag,
      placeholderBuilder: (context, size, widget) =>
          placeholder ??
          Container(
            width: size.width,
            height: size.height,
            color: palette.skeleton,
          ),
      child: GestureDetector(onTap: onTap, child: child),
    );
  }
}

/// Page transition with shared element.
class SharedElementPageTransition extends PageRouteBuilder {
  SharedElementPageTransition({
    required Widget page,
    required String heroTag,
    Duration transitionDuration = Motion.medium,
    Curve curve = Motion.standard,
  }) : super(
         pageBuilder: (context, animation, secondaryAnimation) => page,
         transitionDuration: transitionDuration,
         reverseTransitionDuration: transitionDuration,
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           return FadeTransition(opacity: animation, child: child);
         },
       );
}
