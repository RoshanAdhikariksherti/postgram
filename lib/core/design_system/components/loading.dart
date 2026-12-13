import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/spacing.dart';
import 'package:postgram/core/effects/skeleton_shimmer.dart';

/// ============================================================================
/// POSTGRAM LOADING COMPONENTS
/// ============================================================================
///
/// Loading indicator components for Postgram social networking app.
/// Inspired by: Telegram, WhatsApp, Instagram, Material Design 3
///
/// ============================================================================

/// Loading size variants
enum PostgramLoadingSize { small, medium, large }

/// Loading type variants
enum PostgramLoadingType { spinner, dots, bar, wave, pulse, circle }

/// Base loading widget
class PostgramLoading extends StatelessWidget {
  final PostgramLoadingType type;
  final PostgramLoadingSize size;
  final Color? color;
  final double? strokeWidth;

  const PostgramLoading({
    super.key,
    this.type = PostgramLoadingType.spinner,
    this.size = PostgramLoadingSize.medium,
    this.color,
    this.strokeWidth,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? PostgramColors.primaryViolet;
    final effectiveSize = _getSize(size);
    final effectiveStrokeWidth = strokeWidth ?? _getStrokeWidth(size);

    switch (type) {
      case PostgramLoadingType.spinner:
        return SizedBox(
          width: effectiveSize,
          height: effectiveSize,
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(effectiveColor),
            strokeWidth: effectiveStrokeWidth,
          ),
        );
      case PostgramLoadingType.dots:
      case PostgramLoadingType.bar:
      case PostgramLoadingType.wave:
      case PostgramLoadingType.pulse:
      case PostgramLoadingType.circle:
        return _AnimatedLoading(
          type: type,
          size: effectiveSize,
          color: effectiveColor,
        );
    }
  }

  double _getSize(PostgramLoadingSize size) {
    switch (size) {
      case PostgramLoadingSize.small:
        return 16.0;
      case PostgramLoadingSize.medium:
        return 24.0;
      case PostgramLoadingSize.large:
        return 32.0;
    }
  }

  double _getStrokeWidth(PostgramLoadingSize size) {
    switch (size) {
      case PostgramLoadingSize.small:
        return 1.5;
      case PostgramLoadingSize.medium:
        return 2.0;
      case PostgramLoadingSize.large:
        return 3.0;
    }
  }
}

/// Centered loading overlay
class PostgramLoadingOverlay extends StatelessWidget {
  final PostgramLoadingType type;
  final PostgramLoadingSize size;
  final Color? color;
  final Color? backgroundColor;

  const PostgramLoadingOverlay({
    super.key,
    this.type = PostgramLoadingType.spinner,
    this.size = PostgramLoadingSize.large,
    this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveBackground =
        backgroundColor ??
        (isDark ? PostgramColors.deepDark : PostgramColors.whiteSurface)
            .withValues(alpha: 0.8);

    return Center(
      child: Container(
        padding: const EdgeInsets.all(PostgramSpacing.space4),
        decoration: BoxDecoration(
          color: effectiveBackground,
          borderRadius: BorderRadius.circular(PostgramSpacing.space2),
        ),
        child: PostgramLoading(type: type, size: size, color: color),
      ),
    );
  }
}

/// Inline loading indicator (for buttons, etc.)
class PostgramInlineLoading extends StatelessWidget {
  final PostgramLoadingType type;
  final PostgramLoadingSize size;
  final Color? color;

  const PostgramInlineLoading({
    super.key,
    this.type = PostgramLoadingType.spinner,
    this.size = PostgramLoadingSize.small,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PostgramLoading(
      type: type,
      size: size,
      color: color ?? PostgramColors.whiteSurface,
    );
  }
}

/// Page loading indicator (full screen)
class PostgramPageLoading extends StatelessWidget {
  final PostgramLoadingType type;
  final PostgramLoadingSize size;
  final Color? color;
  final Color? backgroundColor;

  const PostgramPageLoading({
    super.key,
    this.type = PostgramLoadingType.spinner,
    this.size = PostgramLoadingSize.large,
    this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveBackground =
        backgroundColor ??
        (isDark ? PostgramColors.deepDark : PostgramColors.lightBackground);

    return Scaffold(
      backgroundColor: effectiveBackground,
      body: Center(
        child: PostgramLoading(
          type: type,
          size: size,
          color: color ?? PostgramColors.primaryViolet,
        ),
      ),
    );
  }
}

/// List item loading placeholder
class PostgramListItemPlaceholder extends StatelessWidget {
  final bool showAvatar;
  final bool showLines;
  final int lines;

  const PostgramListItemPlaceholder({
    super.key,
    this.showAvatar = true,
    this.showLines = true,
    this.lines = 2,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space4,
        vertical: PostgramSpacing.space2,
      ),
      child: Row(
        children: [
          if (showAvatar)
            const SkeletonShimmer(width: 40, height: 40, borderRadius: 20),
          if (showAvatar) const SizedBox(width: PostgramSpacing.space3),
          Expanded(
            child: Column(
              spacing: PostgramSpacing.space2,
              children: List.generate(
                lines,
                (index) => const SkeletonShimmer(
                  width: double.infinity,
                  height: 12,
                  borderRadius: 4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flutter-only implementation of the animated loading variants.
///
/// Retains the shapes, dimensions, and timing previously supplied by the
/// external spinner package without adding a dependency.
///
/// Adapted from flutter_spinkit 5.2.2 under the MIT license:
///
/// MIT License
///
/// Copyright (c) 2018 Jeremiah Ogbomo
///
/// Permission is hereby granted, free of charge, to any person obtaining a copy
/// of this software and associated documentation files (the "Software"), to deal
/// in the Software without restriction, including without limitation the rights
/// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
/// copies of the Software, and to permit persons to whom the Software is
/// furnished to do so, subject to the following conditions:
///
/// The above copyright notice and this permission notice shall be included in all
/// copies or substantial portions of the Software.
///
/// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
/// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
/// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
/// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
/// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
/// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
/// SOFTWARE.
class _AnimatedLoading extends StatefulWidget {
  const _AnimatedLoading({
    required this.type,
    required this.size,
    required this.color,
  });

  final PostgramLoadingType type;
  final double size;
  final Color color;

  @override
  State<_AnimatedLoading> createState() => _AnimatedLoadingState();
}

class _AnimatedLoadingState extends State<_AnimatedLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final duration = switch (widget.type) {
      PostgramLoadingType.dots => const Duration(milliseconds: 1400),
      PostgramLoadingType.pulse => const Duration(seconds: 1),
      _ => const Duration(milliseconds: 1200),
    };
    _controller = AnimationController(vsync: this, duration: duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.type) {
      case PostgramLoadingType.dots:
        return _buildDots();
      case PostgramLoadingType.bar:
        return _buildRotatingPlain();
      case PostgramLoadingType.wave:
        return _buildWave();
      case PostgramLoadingType.pulse:
        return _buildPulse();
      case PostgramLoadingType.circle:
        return _buildCircle();
      case PostgramLoadingType.spinner:
        return const SizedBox.shrink();
    }
  }

  Widget _buildDots() {
    return Center(
      child: SizedBox(
        width: widget.size * 2,
        height: widget.size,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(3, (index) {
            return ScaleTransition(
              scale: _DelayedTween(
                begin: 0,
                end: 1,
                delay: index * 0.2,
              ).animate(_controller),
              child: SizedBox.square(
                dimension: widget.size * 0.5,
                child: _coloredBox(circle: true),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildRotatingPlain() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final rotateX =
            const Interval(
              0,
              0.5,
              curve: Curves.easeIn,
            ).transform(_controller.value) *
            math.pi;
        final rotateY =
            const Interval(
              0.5,
              1,
              curve: Curves.easeOut,
            ).transform(_controller.value) *
            math.pi;
        return Center(
          child: Transform(
            transform: Matrix4.rotationX(-rotateX)
              ..multiply(Matrix4.rotationY(-rotateY)),
            alignment: Alignment.center,
            child: SizedBox.square(
              dimension: widget.size,
              child: _coloredBox(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWave() {
    const delays = [-1.2, -1.1, -1.0, -0.9, -0.8];
    return Center(
      child: SizedBox(
        width: widget.size * 1.25,
        height: widget.size,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(delays.length, (index) {
            final scale = _DelayedTween(
              begin: 0.4,
              end: 1,
              delay: delays[index],
            ).animate(_controller);
            return AnimatedBuilder(
              animation: scale,
              builder: (context, child) => Transform(
                transform: Matrix4.diagonal3Values(1, scale.value, 1),
                alignment: Alignment.center,
                child: child,
              ),
              child: SizedBox(
                width: widget.size / delays.length,
                height: widget.size,
                child: _coloredBox(),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildPulse() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = Curves.easeInOut.transform(_controller.value);
        return Center(
          child: Opacity(
            opacity: 1 - progress,
            child: Transform.scale(
              scale: progress,
              child: SizedBox.square(
                dimension: widget.size,
                child: _coloredBox(circle: true),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCircle() {
    const itemCount = 12;
    final position = widget.size * 0.5;
    return Center(
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          children: List.generate(itemCount, (index) {
            return Positioned.fill(
              left: position,
              top: position,
              child: Transform(
                transform: Matrix4.rotationZ(index * math.pi / 6),
                child: Align(
                  alignment: Alignment.center,
                  child: ScaleTransition(
                    scale: _DelayedTween(
                      begin: 0,
                      end: 1,
                      delay: index / itemCount,
                    ).animate(_controller),
                    child: SizedBox.square(
                      dimension: widget.size * 0.15,
                      child: _coloredBox(circle: true),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _coloredBox({bool circle = false}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.color,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
      ),
    );
  }
}

class _DelayedTween extends Tween<double> {
  _DelayedTween({
    required double delay,
    required super.begin,
    required super.end,
  }) : _delay = delay;

  final double _delay;

  @override
  double lerp(double t) {
    final delayed = (math.sin((t - _delay) * 2 * math.pi) + 1) / 2;
    return super.lerp(delayed);
  }
}

/// Legacy compatibility
abstract final class PLoading {
  static Widget spinner({double size = 24, Color? color}) => PostgramLoading(
    type: PostgramLoadingType.spinner,
    size: _getSize(size),
    color: color,
  );

  static Widget dots({double size = 24, Color? color}) => PostgramLoading(
    type: PostgramLoadingType.dots,
    size: _getSize(size),
    color: color,
  );

  static PostgramLoadingSize _getSize(double value) {
    if (value <= 20) return PostgramLoadingSize.small;
    if (value <= 30) return PostgramLoadingSize.medium;
    return PostgramLoadingSize.large;
  }
}
