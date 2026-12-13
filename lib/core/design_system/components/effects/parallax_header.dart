import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

Widget _parallaxErrorWidget(BuildContext context) {
  final palette = context.palette;
  return ColoredBox(
    color: palette.skeleton,
    child: Center(
      child: Icon(Icons.broken_image_rounded, color: palette.textMuted),
    ),
  );
}

/// Parallax scrolling header with flexible space.
///
/// Image or content moves at different speed than scroll content,
/// creating depth effect. Commonly used for profile headers, post details,
/// and story viewers.
class ParallaxHeader extends StatelessWidget {
  const ParallaxHeader({
    super.key,
    required this.image,
    this.height = 300,
    this.minHeight = 100,
    this.parallaxFactor = 0.5,
    this.placeholder,
    this.errorWidget,
    this.fit = BoxFit.cover,
    this.overlayGradient,
    this.child,
  }) : assert(height >= 0),
       assert(minHeight >= 0),
       assert(height >= minHeight),
       assert(parallaxFactor >= 0 && parallaxFactor <= 1);

  /// Image provider for the header background.
  final ImageProvider image;

  /// Maximum height when scrolled to top.
  final double height;

  /// Minimum height when fully scrolled.
  final double minHeight;

  /// Parallax factor (0.0 = no parallax, 1.0 = fixed).
  final double parallaxFactor;

  /// Placeholder while image loads.
  final Widget? placeholder;

  /// Widget to show on image error.
  final Widget? errorWidget;

  /// Image fit mode.
  final BoxFit fit;

  /// Gradient overlay on top of image.
  final Gradient? overlayGradient;

  /// Additional child content (e.g., profile info).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      floating: false,
      delegate: _ParallaxHeaderDelegate(
        image: image,
        height: height,
        minHeight: minHeight,
        parallaxFactor: parallaxFactor,
        placeholder: placeholder,
        errorWidget: errorWidget,
        fit: fit,
        overlayGradient: overlayGradient,
        child: child,
      ),
    );
  }
}

class _ParallaxHeaderDelegate extends SliverPersistentHeaderDelegate {
  _ParallaxHeaderDelegate({
    required this.image,
    required this.height,
    required this.minHeight,
    required this.parallaxFactor,
    this.placeholder,
    this.errorWidget,
    required this.fit,
    this.overlayGradient,
    this.child,
  });

  final ImageProvider image;
  final double height;
  final double minHeight;
  final double parallaxFactor;
  final Widget? placeholder;
  final Widget? errorWidget;
  final BoxFit fit;
  final Gradient? overlayGradient;
  final Widget? child;

  @override
  double get maxExtent => height;

  @override
  double get minExtent => minHeight;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    if (oldDelegate is! _ParallaxHeaderDelegate) return true;
    return oldDelegate.image != image ||
        oldDelegate.height != height ||
        oldDelegate.minHeight != minHeight ||
        oldDelegate.parallaxFactor != parallaxFactor ||
        oldDelegate.placeholder != placeholder ||
        oldDelegate.errorWidget != errorWidget ||
        oldDelegate.fit != fit ||
        oldDelegate.overlayGradient != overlayGradient ||
        oldDelegate.child != child;
  }

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final extentRange = maxExtent - minExtent;
    final progress = extentRange > 0
        ? (shrinkOffset / extentRange).clamp(0.0, 1.0)
        : 0.0;
    final imageOpacity = (1 - progress * 0.3).clamp(0.7, 1.0);

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.translate(
            offset: Offset(0, -shrinkOffset * (1 - parallaxFactor)),
            child: SizedBox(
              height: maxExtent,
              width: double.infinity,
              child: Opacity(
                opacity: imageOpacity,
                child: Image(
                  image: image,
                  fit: fit,
                  errorBuilder: (context, error, stackTrace) =>
                      errorWidget ?? _defaultErrorWidget(context),
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return placeholder ?? _defaultPlaceholder(context);
                  },
                ),
              ),
            ),
          ),
          if (overlayGradient != null)
            DecoratedBox(decoration: BoxDecoration(gradient: overlayGradient)),
          if (child != null)
            Positioned.fill(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(padding: const EdgeInsets.all(16), child: child),
              ),
            ),
        ],
      ),
    );
  }

  Widget _defaultPlaceholder(BuildContext context) {
    final palette = context.palette;
    return Container(
      color: palette.skeleton,
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _defaultErrorWidget(BuildContext context) {
    final palette = context.palette;
    return Container(
      color: palette.skeleton,
      child: Center(
        child: Icon(
          Icons.broken_image_rounded,
          color: palette.textMuted,
          size: 48,
        ),
      ),
    );
  }
}

/// Parallax app bar with flexible space.
class ParallaxAppBar extends StatelessWidget {
  const ParallaxAppBar({
    super.key,
    required this.image,
    this.height = 250,
    this.minHeight = kToolbarHeight,
    this.parallaxFactor = 0.3,
    this.title,
    this.leading,
    this.actions,
    this.overlayGradient,
    this.backgroundColor,
    this.titleStyle,
    this.centerTitle = false,
  }) : assert(height >= 0),
       assert(minHeight >= 0),
       assert(height >= minHeight),
       assert(parallaxFactor >= 0 && parallaxFactor <= 1);

  final ImageProvider image;
  final double height;
  final double minHeight;
  final double parallaxFactor;
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final Gradient? overlayGradient;
  final Color? backgroundColor;
  final TextStyle? titleStyle;
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        ParallaxHeader(
          image: image,
          height: height,
          minHeight: minHeight,
          parallaxFactor: parallaxFactor,
          overlayGradient: overlayGradient,
        ),
        SliverAppBar(
          pinned: true,
          floating: false,
          snap: false,
          backgroundColor: backgroundColor ?? Colors.transparent,
          elevation: 0,
          leading: leading,
          title: title,
          centerTitle: centerTitle,
          titleTextStyle: titleStyle,
          actions: actions,
          flexibleSpace: Container(
            decoration: BoxDecoration(gradient: overlayGradient),
          ),
        ),
      ],
    );
  }
}

/// Parallax background for any scrollable content.
class ParallaxBackground extends StatelessWidget {
  const ParallaxBackground({
    super.key,
    required this.image,
    this.height = 200,
    this.parallaxFactor = 0.4,
    this.child,
    this.fit = BoxFit.cover,
  }) : assert(height >= 0),
       assert(parallaxFactor >= 0 && parallaxFactor <= 1);

  final ImageProvider image;
  final double height;
  final double parallaxFactor;
  final Widget? child;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: image,
            fit: fit,
            errorBuilder: (context, error, stackTrace) =>
                _parallaxErrorWidget(context),
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

/// Parallax image widget for use within lists.
class ParallaxImage extends StatelessWidget {
  const ParallaxImage({
    super.key,
    required this.image,
    this.height = 200,
    this.parallaxFactor = 0.5,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.overlayGradient,
  }) : assert(height >= 0),
       assert(parallaxFactor >= 0 && parallaxFactor <= 1);

  final ImageProvider image;
  final double height;
  final double parallaxFactor;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Gradient? overlayGradient;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: image,
              fit: fit,
              errorBuilder: (context, error, stackTrace) =>
                  _parallaxErrorWidget(context),
            ),
            if (overlayGradient != null)
              DecoratedBox(
                decoration: BoxDecoration(gradient: overlayGradient),
              ),
          ],
        ),
      ),
    );
  }
}

/// Hero parallax image for shared element transitions.
class HeroParallaxImage extends StatelessWidget {
  const HeroParallaxImage({
    super.key,
    required this.tag,
    required this.image,
    this.height = 300,
    this.width,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.onTap,
  }) : assert(height >= 0),
       assert(width == null || width >= 0);

  final String tag;
  final ImageProvider image;
  final double height;
  final double? width;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Hero(
      tag: tag,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: borderRadius ?? BorderRadius.zero,
          child: SizedBox(
            height: height,
            width: width,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  image: image,
                  fit: fit,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return placeholder ??
                        Container(
                          color: palette.skeleton,
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
