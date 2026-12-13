import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Soft brand-colored light drifting behind a screen's content.
///
/// Intended for hero/entry surfaces (auth, onboarding), not lists. The glow
/// is painted with radial gradients in a single [CustomPainter], wrapped in a
/// [RepaintBoundary], and loops slowly ([Motion.ambient]). Under reduced
/// motion it is painted once, statically. Its opacity is kept low so text
/// contrast stays unchanged in light and dark themes.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({
    super.key,
    required this.child,
    this.intensity = 0.16,
  });

  final Widget child;

  /// Peak alpha of the glow. Keep at or below ~0.2 to protect contrast.
  final double intensity;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.ambient,
  );

  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _running) {
      _controller.stop();
      _running = false;
    } else if (!reduce && !_running) {
      _controller.repeat();
      _running = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _AuroraPainter(
                  progress: _running ? _controller.value : 0,
                  intensity: widget.intensity,
                  isDark: context.isDarkMode,
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter({
    required this.progress,
    required this.intensity,
    required this.isDark,
  });

  final double progress;
  final double intensity;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final shortest = size.shortestSide;
    final wave = progress * 2 * math.pi;

    // Two blobs on slightly different phases so the motion never looks
    // mechanical. Positions are fractions of the surface.
    final blobs = <_Blob>[
      _Blob(
        center: Offset(
          0.2 + 0.06 * math.sin(wave),
          0.12 + 0.04 * math.cos(wave),
        ),
        radius: shortest * 0.75,
        color: PostgramColors.accentPurple,
      ),
      _Blob(
        center: Offset(
          0.85 + 0.05 * math.cos(wave + 1.3),
          0.35 + 0.05 * math.sin(wave + 1.3),
        ),
        radius: shortest * 0.65,
        color: PostgramColors.primaryViolet,
      ),
    ];

    final alpha = isDark ? intensity : intensity * 0.7;
    for (final blob in blobs) {
      final center = Offset(
        blob.center.dx * size.width,
        blob.center.dy * size.height,
      );
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            blob.color.withValues(alpha: alpha),
            blob.color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: blob.radius));
      // The gradient clamps to transparent beyond its radius, so one rect
      // covering the surface is enough.
      canvas.drawRect(Offset.zero & size, paint);
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.progress != progress ||
      old.intensity != intensity ||
      old.isDark != isDark;
}

class _Blob {
  const _Blob({
    required this.center,
    required this.radius,
    required this.color,
  });

  final Offset center;
  final double radius;
  final Color color;
}
