import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Brand-aligned gradient container (Primary Violet -> Secondary Violet -> Accent Purple).
class GradientSurface extends StatelessWidget {
  const GradientSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.padding,
    this.colors,
    this.begin = Alignment.topLeft,
    this.end = Alignment.bottomRight,
  });

  final Widget child;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry? padding;
  final List<Color>? colors;
  final AlignmentGeometry begin;
  final AlignmentGeometry end;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: begin,
          end: end,
          colors: colors ??
              const [
                PostgramColors.primaryViolet,
                PostgramColors.secondaryViolet,
                PostgramColors.accentPurple,
              ],
        ),
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
  }
}

/// Subtle ambient brand glow around featured cards, badges, or CTAs.
class GlowContainer extends StatelessWidget {
  const GlowContainer({
    super.key,
    required this.child,
    this.glowColor,
    this.borderRadius = 16,
    this.blurRadius = 20,
    this.intensity = 0.24,
  });

  final Widget child;
  final Color? glowColor;
  final double borderRadius;
  final double blurRadius;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final color = (glowColor ?? context.palette.brand).withValues(
      alpha: context.isDarkMode ? intensity : intensity * 0.75,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: blurRadius,
            spreadRadius: 1,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Layered surface card with theme-aware hairline border and soft depth shadow.
class DepthCard extends StatelessWidget {
  const DepthCard({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.elevation = 1,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final int elevation;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = context.isDarkMode;
    final shadowAlpha = isDark ? 0.35 : 0.06 * elevation.clamp(1, 4);
    final blur = (8 * elevation).toDouble().clamp(4.0, 28.0);

    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: palette.border, width: DesignTokens.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: shadowAlpha),
            blurRadius: blur,
            offset: Offset(0, 2.0 * elevation.clamp(1, 3)),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(borderRadius),
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(borderRadius),
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );

    return box;
  }
}
