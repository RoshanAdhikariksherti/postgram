import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/motion/motion.dart';

/// Parallax SliverAppBar header for profile, community, and explore screens.
class ParallaxHeader extends StatelessWidget {
  const ParallaxHeader({
    super.key,
    required this.expandedHeight,
    required this.background,
    this.title,
    this.actions,
    this.pinned = true,
  });

  final double expandedHeight;
  final Widget background;
  final Widget? title;
  final List<Widget>? actions;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduced(context);
    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: pinned,
      stretch: !reduce,
      actions: actions,
      flexibleSpace: FlexibleSpaceBar(
        title: title,
        collapseMode: reduce ? CollapseMode.none : CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            background,
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    PostgramColors.deepDark.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
