import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Frosted glass surface backed by [BackdropFilter] with theme-aware tint
/// and subtle hairline border.
///
/// Wraps the blur in a [RepaintBoundary] and falls back to a solid translucent
/// surface when [blur] is 0 or reduced motion / low-overhead mode is desired.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.blur = Motion.blurMedium,
    this.borderRadius = BorderRadius.zero,
    this.padding,
    this.opacity,
    this.borderColor,
    this.tintColor,
  });

  final Widget child;
  final double blur;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? opacity;
  final Color? borderColor;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDarkMode;
    final effectiveOpacity = opacity ?? (isDark ? 0.62 : 0.78);
    final baseColor = tintColor ?? palette.surface;
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : PostgramColors.primaryViolet.withValues(alpha: 0.12));

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: effectiveOpacity),
        borderRadius: borderRadius,
        border: Border.all(color: border, width: DesignTokens.hairline),
      ),
      child: child,
    );

    if (blur <= 0) {
      return ClipRRect(borderRadius: borderRadius, child: content);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: RepaintBoundary(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: content,
        ),
      ),
    );
  }
}

/// Rounded frosted glass card for floating overlays, auth cards, and media HUDs.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 20,
    this.blur = Motion.blurMedium,
    this.padding = const EdgeInsets.all(16),
    this.opacity,
  });

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;
  final double? opacity;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      blur: blur,
      opacity: opacity,
      borderRadius: BorderRadius.circular(radius),
      padding: padding,
      child: child,
    );
  }
}

/// Frosted glass bottom navigation container that adapts cleanly to Light,
/// Dark, and OLED themes.
class GlassNavigationBar extends StatelessWidget {
  const GlassNavigationBar({
    super.key,
    required this.child,
    this.blur = Motion.blurMedium,
  });

  final Widget child;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDarkMode;
    return ClipRect(
      child: RepaintBoundary(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface.withValues(alpha: isDark ? 0.82 : 0.88),
              border: Border(
                top: BorderSide(
                  color: palette.border,
                  width: DesignTokens.hairline,
                ),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
