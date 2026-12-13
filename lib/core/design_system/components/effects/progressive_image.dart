import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Progressive image loader with blur-up effect.
///
/// Loads a low-quality thumbnail first, then cross-fades to high-quality image.
/// Supports blur placeholder, dominant color placeholder, and custom placeholders.
class ProgressiveImage extends StatefulWidget {
  const ProgressiveImage({
    super.key,
    required this.image,
    this.thumbnail,
    this.placeholder,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.thumbnailFit = BoxFit.cover,
    this.fadeDuration = Motion.medium,
    this.thumbnailFadeDuration = Motion.short,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.isAntiAlias = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.cacheWidth,
    this.cacheHeight,
    this.errorWidget,
    this.loadingBuilder,
    this.frameBuilder,
  });

  /// High-quality image provider.
  final ImageProvider image;

  /// Low-quality thumbnail provider (optional).
  final ImageProvider? thumbnail;

  /// Custom placeholder widget (optional).
  final Widget? placeholder;

  /// How to fit the image.
  final BoxFit fit;

  /// Image width.
  final double? width;

  /// Image height.
  final double? height;

  /// Border radius for clipping.
  final BorderRadius? borderRadius;

  /// How to fit the thumbnail.
  final BoxFit thumbnailFit;

  /// Fade duration for main image.
  final Duration fadeDuration;

  /// Fade duration for thumbnail.
  final Duration thumbnailFadeDuration;

  /// Image alignment.
  final Alignment alignment;

  /// Image repeat.
  final ImageRepeat repeat;

  /// Whether to match text direction.
  final bool matchTextDirection;

  /// Filter quality.
  final FilterQuality filterQuality;

  /// Whether to apply anti-aliasing.
  final bool isAntiAlias;

  /// Semantic label.
  final String? semanticLabel;

  /// Whether to exclude from semantics.
  final bool excludeFromSemantics;

  /// Cache width.
  final int? cacheWidth;

  /// Cache height.
  final int? cacheHeight;

  /// Error widget builder.
  final Widget Function(BuildContext, Object, StackTrace?)? errorWidget;

  /// Custom loading builder.
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;

  /// Custom frame builder.
  final Widget Function(BuildContext, Widget, int?, bool)? frameBuilder;

  @override
  State<ProgressiveImage> createState() => _ProgressiveImageState();
}

class _ProgressiveImageState extends State<ProgressiveImage>
    with TickerProviderStateMixin {
  late final AnimationController _thumbnailController = AnimationController(
    vsync: this,
    duration: widget.thumbnailFadeDuration,
  );
  late final AnimationController _imageController = AnimationController(
    vsync: this,
    duration: widget.fadeDuration,
  );

  bool _thumbnailLoaded = false;
  bool _imageLoaded = false;
  bool _thumbnailError = false;
  bool _imageError = false;
  bool _thumbnailCallbackScheduled = false;
  bool _imageCallbackScheduled = false;

  @override
  void didUpdateWidget(covariant ProgressiveImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _imageLoaded = false;
      _imageError = false;
      _imageCallbackScheduled = false;
      _imageController
        ..stop()
        ..reset();
    }
    if (oldWidget.thumbnail != widget.thumbnail) {
      _thumbnailLoaded = false;
      _thumbnailError = false;
      _thumbnailCallbackScheduled = false;
      _thumbnailController
        ..stop()
        ..reset();
    }
    if (oldWidget.fadeDuration != widget.fadeDuration) {
      _imageController.duration = widget.fadeDuration;
    }
    if (oldWidget.thumbnailFadeDuration != widget.thumbnailFadeDuration) {
      _thumbnailController.duration = widget.thumbnailFadeDuration;
    }
  }

  void _scheduleThumbnailState({required bool error}) {
    if (_thumbnailCallbackScheduled ||
        (error ? _thumbnailError : _thumbnailLoaded))
      return;
    _thumbnailCallbackScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _thumbnailCallbackScheduled = false;
      if (!mounted) return;
      if (error) {
        if (_thumbnailError) return;
        setState(() => _thumbnailError = true);
      } else {
        if (_thumbnailLoaded) return;
        setState(() => _thumbnailLoaded = true);
        _thumbnailController.forward();
      }
    });
  }

  void _scheduleImageState({required bool error}) {
    if (_imageCallbackScheduled || (error ? _imageError : _imageLoaded)) return;
    _imageCallbackScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _imageCallbackScheduled = false;
      if (!mounted) return;
      if (error) {
        if (_imageError) return;
        setState(() => _imageError = true);
        _imageController.value = 1;
      } else {
        if (_imageLoaded) return;
        setState(() => _imageLoaded = true);
        _imageController.forward();
      }
    });
  }

  @override
  void dispose() {
    _thumbnailController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_imageLoaded)
            widget.thumbnail != null && !_thumbnailError
                ? _buildThumbnail()
                : widget.placeholder ?? _buildPlaceholder(palette),
          AnimatedBuilder(
            animation: _imageController,
            builder: (context, child) {
              if (!_imageLoaded && !_imageError) return const SizedBox.shrink();
              return Opacity(opacity: _imageController.value, child: child);
            },
            child: Image(
              image: ResizeImage.resizeIfNeeded(
                widget.cacheWidth,
                widget.cacheHeight,
                widget.image,
              ),
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
              alignment: widget.alignment,
              repeat: widget.repeat,
              matchTextDirection: widget.matchTextDirection,
              filterQuality: widget.filterQuality,
              isAntiAlias: widget.isAntiAlias,
              semanticLabel: widget.semanticLabel,
              excludeFromSemantics: widget.excludeFromSemantics,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) {
                  _scheduleImageState(error: false);
                }
                return widget.frameBuilder?.call(
                      context,
                      child,
                      frame,
                      wasSynchronouslyLoaded,
                    ) ??
                    child;
              },
              loadingBuilder: widget.loadingBuilder,
              errorBuilder: (context, error, stackTrace) {
                _scheduleImageState(error: true);
                return widget.errorWidget?.call(context, error, stackTrace) ??
                    _buildErrorWidget(context, palette);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail() => Image(
    image: ResizeImage.resizeIfNeeded(
      widget.cacheWidth,
      widget.cacheHeight,
      widget.thumbnail!,
    ),
    width: widget.width,
    height: widget.height,
    fit: widget.thumbnailFit,
    alignment: widget.alignment,
    repeat: widget.repeat,
    matchTextDirection: widget.matchTextDirection,
    filterQuality: widget.filterQuality,
    isAntiAlias: widget.isAntiAlias,
    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
      if (wasSynchronouslyLoaded || frame != null) {
        _scheduleThumbnailState(error: false);
        return FadeTransition(opacity: _thumbnailController, child: child);
      }
      return const SizedBox.shrink();
    },
    errorBuilder: (context, error, stackTrace) {
      _scheduleThumbnailState(error: true);
      return const SizedBox.shrink();
    },
  );

  Widget _buildPlaceholder(Palette palette) => Container(
    width: widget.width,
    height: widget.height,
    color: palette.skeleton,
    child: Center(child: CircularProgressIndicator(color: palette.brand)),
  );

  Widget _buildErrorWidget(BuildContext context, Palette palette) => Container(
    width: widget.width,
    height: widget.height,
    color: palette.skeleton,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_rounded, color: palette.textMuted, size: 48),
          const SizedBox(height: 8),
          Text(
            'Failed to load image',
            style: TextStyle(
              color: palette.textMuted,
              fontSize: DesignTokens.fontCaption,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Blur-up image with progressive enhancement.
class BlurUpImage extends StatefulWidget {
  const BlurUpImage({
    super.key,
    required this.image,
    this.thumbnail,
    this.placeholder,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.blurSigma = 20,
    this.fadeDuration = Motion.medium,
    this.thumbnailFadeDuration = Motion.short,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.isAntiAlias = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.cacheWidth,
    this.cacheHeight,
    this.errorWidget,
    this.loadingBuilder,
    this.frameBuilder,
  });

  final ImageProvider image;
  final ImageProvider? thumbnail;
  final Widget? placeholder;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final double blurSigma;
  final Duration fadeDuration;
  final Duration thumbnailFadeDuration;
  final Alignment alignment;
  final ImageRepeat repeat;
  final bool matchTextDirection;
  final FilterQuality filterQuality;
  final bool isAntiAlias;
  final String? semanticLabel;
  final bool excludeFromSemantics;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget Function(BuildContext, Object, StackTrace?)? errorWidget;
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;
  final Widget Function(BuildContext, Widget, int?, bool)? frameBuilder;

  @override
  State<BlurUpImage> createState() => _BlurUpImageState();
}

class _BlurUpImageState extends State<BlurUpImage>
    with TickerProviderStateMixin {
  late final AnimationController _thumbnailController = AnimationController(
    vsync: this,
    duration: widget.thumbnailFadeDuration,
  );
  late final AnimationController _imageController = AnimationController(
    vsync: this,
    duration: widget.fadeDuration,
  );

  bool _thumbnailLoaded = false;
  bool _imageLoaded = false;
  bool _thumbnailError = false;
  bool _imageError = false;
  bool _thumbnailCallbackScheduled = false;
  bool _imageCallbackScheduled = false;

  @override
  void didUpdateWidget(covariant BlurUpImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _imageLoaded = false;
      _imageError = false;
      _imageCallbackScheduled = false;
      _imageController
        ..stop()
        ..reset();
    }
    if (oldWidget.thumbnail != widget.thumbnail) {
      _thumbnailLoaded = false;
      _thumbnailError = false;
      _thumbnailCallbackScheduled = false;
      _thumbnailController
        ..stop()
        ..reset();
    }
    if (oldWidget.fadeDuration != widget.fadeDuration) {
      _imageController.duration = widget.fadeDuration;
    }
    if (oldWidget.thumbnailFadeDuration != widget.thumbnailFadeDuration) {
      _thumbnailController.duration = widget.thumbnailFadeDuration;
    }
  }

  void _scheduleThumbnailState({required bool error}) {
    if (_thumbnailCallbackScheduled ||
        (error ? _thumbnailError : _thumbnailLoaded))
      return;
    _thumbnailCallbackScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _thumbnailCallbackScheduled = false;
      if (!mounted) return;
      if (error) {
        if (_thumbnailError) return;
        setState(() => _thumbnailError = true);
      } else {
        if (_thumbnailLoaded) return;
        setState(() => _thumbnailLoaded = true);
        _thumbnailController.forward();
      }
    });
  }

  void _scheduleImageState({required bool error}) {
    if (_imageCallbackScheduled || (error ? _imageError : _imageLoaded)) return;
    _imageCallbackScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _imageCallbackScheduled = false;
      if (!mounted) return;
      if (error) {
        if (_imageError) return;
        setState(() => _imageError = true);
        _imageController.value = 1;
      } else {
        if (_imageLoaded) return;
        setState(() => _imageLoaded = true);
        _imageController.forward();
      }
    });
  }

  @override
  void dispose() {
    _thumbnailController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_imageLoaded)
            widget.thumbnail != null && !_thumbnailError
                ? _buildBlurredThumbnail()
                : widget.placeholder ?? _buildPlaceholder(palette),
          AnimatedBuilder(
            animation: _imageController,
            builder: (context, child) {
              if (!_imageLoaded && !_imageError) return const SizedBox.shrink();
              return Opacity(opacity: _imageController.value, child: child);
            },
            child: Image(
              image: ResizeImage.resizeIfNeeded(
                widget.cacheWidth,
                widget.cacheHeight,
                widget.image,
              ),
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
              alignment: widget.alignment,
              repeat: widget.repeat,
              matchTextDirection: widget.matchTextDirection,
              filterQuality: widget.filterQuality,
              isAntiAlias: widget.isAntiAlias,
              semanticLabel: widget.semanticLabel,
              excludeFromSemantics: widget.excludeFromSemantics,
              loadingBuilder: widget.loadingBuilder,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) {
                  _scheduleImageState(error: false);
                }
                return widget.frameBuilder?.call(
                      context,
                      child,
                      frame,
                      wasSynchronouslyLoaded,
                    ) ??
                    child;
              },
              errorBuilder: (context, error, stackTrace) {
                _scheduleImageState(error: true);
                return widget.errorWidget?.call(context, error, stackTrace) ??
                    _buildErrorWidget(context, palette);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlurredThumbnail() => ImageFiltered(
    imageFilter: ImageFilter.blur(
      sigmaX: widget.blurSigma.clamp(0.0, 100.0),
      sigmaY: widget.blurSigma.clamp(0.0, 100.0),
    ),
    child: Image(
      image: ResizeImage.resizeIfNeeded(
        widget.cacheWidth,
        widget.cacheHeight,
        widget.thumbnail!,
      ),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      repeat: widget.repeat,
      matchTextDirection: widget.matchTextDirection,
      filterQuality: widget.filterQuality,
      isAntiAlias: widget.isAntiAlias,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          _scheduleThumbnailState(error: false);
          return FadeTransition(opacity: _thumbnailController, child: child);
        }
        return const SizedBox.shrink();
      },
      errorBuilder: (context, error, stackTrace) {
        _scheduleThumbnailState(error: true);
        return const SizedBox.shrink();
      },
    ),
  );

  Widget _buildPlaceholder(Palette palette) => Container(
    width: widget.width,
    height: widget.height,
    color: palette.skeleton,
    child: Center(child: CircularProgressIndicator(color: palette.brand)),
  );

  Widget _buildErrorWidget(BuildContext context, Palette palette) => Container(
    width: widget.width,
    height: widget.height,
    color: palette.skeleton,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_rounded, color: palette.textMuted, size: 48),
          const SizedBox(height: 8),
          Text(
            'Failed to load image',
            style: TextStyle(
              color: palette.textMuted,
              fontSize: DesignTokens.fontCaption,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Dominant color placeholder image.
class DominantColorImage extends StatefulWidget {
  const DominantColorImage({
    super.key,
    required this.image,
    required this.dominantColor,
    this.thumbnail,
    this.placeholder,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.fadeDuration = Motion.medium,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.isAntiAlias = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.cacheWidth,
    this.cacheHeight,
    this.errorWidget,
    this.loadingBuilder,
    this.frameBuilder,
  });

  final ImageProvider image;
  final Color dominantColor;
  final ImageProvider? thumbnail;
  final Widget? placeholder;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Duration fadeDuration;
  final Alignment alignment;
  final ImageRepeat repeat;
  final bool matchTextDirection;
  final FilterQuality filterQuality;
  final bool isAntiAlias;
  final String? semanticLabel;
  final bool excludeFromSemantics;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget Function(BuildContext, Object, StackTrace?)? errorWidget;
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;
  final Widget Function(BuildContext, Widget, int?, bool)? frameBuilder;

  @override
  State<DominantColorImage> createState() => _DominantColorImageState();
}

class _DominantColorImageState extends State<DominantColorImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.fadeDuration,
  );

  bool _loaded = false;
  bool _error = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoad() {
    if (!mounted) return;
    setState(() => _loaded = true);
    _controller.forward();
  }

  void _onError() {
    if (!mounted) return;
    setState(() => _error = true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Dominant color placeholder
        if (!_loaded && !_error)
          Container(
            width: widget.width,
            height: widget.height,
            color: widget.dominantColor,
            child:
                widget.placeholder ??
                Center(
                  child: CircularProgressIndicator(
                    color: widget.dominantColor.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white,
                  ),
                ),
          ),

        // Main image
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            if (!_loaded && !_error) return const SizedBox.shrink();

            return Opacity(opacity: _controller.value, child: child);
          },
          child: Image(
            image: ResizeImage.resizeIfNeeded(
              widget.cacheWidth,
              widget.cacheHeight,
              widget.image,
            ),
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            alignment: widget.alignment,
            repeat: widget.repeat,
            matchTextDirection: widget.matchTextDirection,
            filterQuality: widget.filterQuality,
            isAntiAlias: widget.isAntiAlias,
            semanticLabel: widget.semanticLabel,
            excludeFromSemantics: widget.excludeFromSemantics,
            loadingBuilder: widget.loadingBuilder,
            frameBuilder: widget.frameBuilder != null
                ? (context, child, frame, wasSynchronouslyLoaded) {
                    if (wasSynchronouslyLoaded || frame != null) {
                      _onLoad();
                      return child;
                    }
                    return const SizedBox.shrink();
                  }
                : null,
            errorBuilder: (context, error, stackTrace) {
              _onError();
              return widget.errorWidget != null
                  ? widget.errorWidget!(context, error, stackTrace!)
                  : _buildErrorWidget(context);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildErrorWidget(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      color: widget.dominantColor,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_rounded,
              color: widget.dominantColor.computeLuminance() > 0.5
                  ? Colors.black54
                  : Colors.white54,
              size: 48,
            ),
            const SizedBox(height: 8),
            Text(
              'Failed to load image',
              style: TextStyle(
                color: widget.dominantColor.computeLuminance() > 0.5
                    ? Colors.black54
                    : Colors.white54,
                fontSize: DesignTokens.fontCaption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Image fade-in transition widget.
class FadeInImage extends StatefulWidget {
  const FadeInImage({
    super.key,
    required this.image,
    this.placeholder,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.duration = Motion.medium,
    this.curve = Motion.standard,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.isAntiAlias = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.cacheWidth,
    this.cacheHeight,
    this.errorWidget,
    this.loadingBuilder,
    this.frameBuilder,
  });

  final ImageProvider image;
  final Widget? placeholder;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Duration duration;
  final Curve curve;
  final Alignment alignment;
  final ImageRepeat repeat;
  final bool matchTextDirection;
  final FilterQuality filterQuality;
  final bool isAntiAlias;
  final String? semanticLabel;
  final bool excludeFromSemantics;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget Function(BuildContext, Object, StackTrace?)? errorWidget;
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;
  final Widget Function(BuildContext, Widget, int?, bool)? frameBuilder;

  @override
  State<FadeInImage> createState() => _FadeInImageState();
}

class _FadeInImageState extends State<FadeInImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: widget.curve,
  );

  bool _loaded = false;
  bool _error = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoad() {
    if (!mounted) return;
    setState(() => _loaded = true);
    _controller.forward();
  }

  void _onError() {
    if (!mounted) return;
    setState(() => _error = true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Placeholder
        if (!_loaded && !_error)
          widget.placeholder ??
              Container(
                width: widget.width,
                height: widget.height,
                color: palette.skeleton,
                child: Center(
                  child: CircularProgressIndicator(color: palette.brand),
                ),
              ),

        // Image with fade-in
        AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            if (!_loaded && !_error) return const SizedBox.shrink();

            return Opacity(opacity: _animation.value, child: child);
          },
          child: ClipRRect(
            borderRadius: widget.borderRadius ?? BorderRadius.zero,
            child: Image(
              image: ResizeImage.resizeIfNeeded(
                widget.cacheWidth,
                widget.cacheHeight,
                widget.image,
              ),
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
              alignment: widget.alignment,
              repeat: widget.repeat,
              matchTextDirection: widget.matchTextDirection,
              filterQuality: widget.filterQuality,
              isAntiAlias: widget.isAntiAlias,
              semanticLabel: widget.semanticLabel,
              excludeFromSemantics: widget.excludeFromSemantics,
              loadingBuilder: widget.loadingBuilder,
              frameBuilder: widget.frameBuilder != null
                  ? (context, child, frame, wasSynchronouslyLoaded) {
                      if (wasSynchronouslyLoaded || frame != null) {
                        _onLoad();
                        return child;
                      }
                      return const SizedBox.shrink();
                    }
                  : null,
              errorBuilder: (context, error, stackTrace) {
                _onError();
                return widget.errorWidget != null
                    ? widget.errorWidget!(context, error, stackTrace!)
                    : _buildErrorWidget(context, palette);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorWidget(BuildContext context, Palette palette) {
    return Container(
      width: widget.width,
      height: widget.height,
      color: palette.skeleton,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_rounded,
              color: palette.textMuted,
              size: 48,
            ),
            const SizedBox(height: 8),
            Text(
              'Failed to load image',
              style: TextStyle(
                color: palette.textMuted,
                fontSize: DesignTokens.fontCaption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
