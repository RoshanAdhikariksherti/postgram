import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Staggered reveal animation for lists and grids.
///
/// Items animate in sequentially with configurable delay between each item.
/// Respects reduced motion setting.
class StaggeredReveal extends StatelessWidget {
  const StaggeredReveal({
    super.key,
    required this.children,
    this.delay = const Duration(milliseconds: 80),
    this.duration = Motion.medium,
    this.curve = Motion.standard,
    this.axis = Axis.vertical,
    this.startOffset = const Offset(0, 0.3),
    this.fadeIn = true,
    this.onComplete,
  });

  /// Children to animate.
  final List<Widget> children;

  /// Delay between each item's animation start.
  final Duration delay;

  /// Duration of each item's animation.
  final Duration duration;

  /// Animation curve.
  final Curve curve;

  /// Axis of the list.
  final Axis axis;

  /// Starting offset as fraction of item size.
  final Offset startOffset;

  /// Whether to fade in.
  final bool fadeIn;

  /// Callback when all animations complete.
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduced(context);

    if (reduce) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return _StaggeredRevealWidget(
      children: children,
      delay: delay,
      duration: duration,
      curve: curve,
      axis: axis,
      startOffset: startOffset,
      fadeIn: fadeIn,
      onComplete: onComplete,
    );
  }
}

class _StaggeredRevealWidget extends StatefulWidget {
  const _StaggeredRevealWidget({
    required this.children,
    required this.delay,
    required this.duration,
    required this.curve,
    required this.axis,
    required this.startOffset,
    required this.fadeIn,
    this.onComplete,
  });

  final List<Widget> children;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final Axis axis;
  final Offset startOffset;
  final bool fadeIn;
  final VoidCallback? onComplete;

  @override
  State<_StaggeredRevealWidget> createState() => _StaggeredRevealWidgetState();
}

class _StaggeredRevealWidgetState extends State<_StaggeredRevealWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final totalDelay = widget.delay * widget.children.length;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration + totalDelay,
    )..forward();

    if (widget.onComplete != null) {
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete?.call();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final items = <Widget>[];
        for (int i = 0; i < widget.children.length; i++) {
          final itemDelay = widget.delay * i;
          final itemDuration = widget.duration;
          final itemStart = itemDelay.inMilliseconds /
              (_controller.duration!.inMilliseconds.toDouble());
          final itemEnd = (itemDelay + itemDuration).inMilliseconds /
              (_controller.duration!.inMilliseconds.toDouble());

          double itemProgress = 0.0;
          if (_controller.value >= itemStart) {
            itemProgress = ((_controller.value - itemStart) / (itemEnd - itemStart))
                .clamp(0.0, 1.0);
          }

          final curvedProgress = widget.curve.transform(itemProgress);
          final slideOffset = Offset(
            widget.startOffset.dx * (1 - curvedProgress),
            widget.startOffset.dy * (1 - curvedProgress),
          );
          final opacity = widget.fadeIn ? curvedProgress : 1.0;

          items.add(
            Transform.translate(
              offset: slideOffset,
              child: Opacity(
                opacity: opacity,
                child: widget.children[i],
              ),
            ),
          );
        }

        if (widget.axis == Axis.horizontal) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: items,
          );
        } else {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          );
        }
      },
    );
  }
}

/// Staggered list view for dynamic content.
class StaggeredListView extends StatelessWidget {
  const StaggeredListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.delay = const Duration(milliseconds: 60),
    this.duration = Motion.medium,
    this.curve = Motion.standard,
    this.padding,
    this.scrollDirection = Axis.vertical,
    this.shrinkWrap = false,
    this.physics,
    this.itemExtent,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.cacheExtent,
    this.onComplete,
  });

  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final EdgeInsetsGeometry? padding;
  final Axis scrollDirection;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final double? itemExtent;
  final bool addAutomaticKeepAlives;
  final bool addRepaintBoundaries;
  final bool addSemanticIndexes;
  final double? cacheExtent;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduced(context);

    if (reduce || itemCount == 0) {
      return ListView.builder(
        padding: padding,
        scrollDirection: scrollDirection,
        shrinkWrap: shrinkWrap,
        physics: physics,
        itemCount: itemCount,
        itemExtent: itemExtent,
        itemBuilder: itemBuilder,
        addAutomaticKeepAlives: addAutomaticKeepAlives,
        addRepaintBoundaries: addRepaintBoundaries,
        addSemanticIndexes: addSemanticIndexes,
        cacheExtent: cacheExtent,
      );
    }

    return _StaggeredListViewWidget(
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      delay: delay,
      duration: duration,
      curve: curve,
      padding: padding,
      scrollDirection: scrollDirection,
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemExtent: itemExtent,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      cacheExtent: cacheExtent,
      onComplete: onComplete,
    );
  }
}

class _StaggeredListViewWidget extends StatefulWidget {
  const _StaggeredListViewWidget({
    required this.itemCount,
    required this.itemBuilder,
    required this.delay,
    required this.duration,
    required this.curve,
    this.padding,
    required this.scrollDirection,
    required this.shrinkWrap,
    this.physics,
    this.itemExtent,
    required this.addAutomaticKeepAlives,
    required this.addRepaintBoundaries,
    required this.addSemanticIndexes,
    this.cacheExtent,
    this.onComplete,
  });

  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final EdgeInsetsGeometry? padding;
  final Axis scrollDirection;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final double? itemExtent;
  final bool addAutomaticKeepAlives;
  final bool addRepaintBoundaries;
  final bool addSemanticIndexes;
  final double? cacheExtent;
  final VoidCallback? onComplete;

  @override
  State<_StaggeredListViewWidget> createState() => _StaggeredListViewWidgetState();
}

class _StaggeredListViewWidgetState extends State<_StaggeredListViewWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<int> _visibleIndices = [];

  @override
  void initState() {
    super.initState();
    final totalDelay = widget.delay * widget.itemCount;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration + totalDelay,
    )..forward();

    if (widget.onComplete != null) {
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete?.call();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return ListView.builder(
          padding: widget.padding,
          scrollDirection: widget.scrollDirection,
          shrinkWrap: widget.shrinkWrap,
          physics: widget.physics,
          itemCount: widget.itemCount,
          itemExtent: widget.itemExtent,
          addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
          addRepaintBoundaries: widget.addRepaintBoundaries,
          addSemanticIndexes: widget.addSemanticIndexes,
          cacheExtent: widget.cacheExtent,
          itemBuilder: (context, index) {
            final itemDelay = widget.delay * index;
            final itemDuration = widget.duration;
            final itemStart = itemDelay.inMilliseconds /
                (_controller.duration!.inMilliseconds.toDouble());
            final itemEnd = (itemDelay + itemDuration).inMilliseconds /
                (_controller.duration!.inMilliseconds.toDouble());

            double itemProgress = 0.0;
            if (_controller.value >= itemStart) {
              itemProgress = ((_controller.value - itemStart) / (itemEnd - itemStart))
                  .clamp(0.0, 1.0);
            }

            final curvedProgress = widget.curve.transform(itemProgress);
            final slideOffset = Offset(
              0,
              0.3 * (1 - curvedProgress),
            );
            final opacity = curvedProgress;

            return Transform.translate(
              offset: slideOffset,
              child: Opacity(
                opacity: opacity,
                child: widget.itemBuilder(context, index),
              ),
            );
          },
        );
      },
    );
  }
}

/// Staggered grid view for dynamic content.
class StaggeredGridView extends StatelessWidget {
  const StaggeredGridView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.gridDelegate,
    this.delay = const Duration(milliseconds: 60),
    this.duration = Motion.medium,
    this.curve = Motion.standard,
    this.padding,
    this.scrollDirection = Axis.vertical,
    this.shrinkWrap = false,
    this.physics,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.cacheExtent,
    this.onComplete,
  });

  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final SliverGridDelegate gridDelegate;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final EdgeInsetsGeometry? padding;
  final Axis scrollDirection;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool addAutomaticKeepAlives;
  final bool addRepaintBoundaries;
  final bool addSemanticIndexes;
  final double? cacheExtent;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduced(context);

    if (reduce || itemCount == 0) {
      return GridView.builder(
        padding: padding,
        scrollDirection: scrollDirection,
        shrinkWrap: shrinkWrap,
        physics: physics,
        gridDelegate: gridDelegate,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
        addAutomaticKeepAlives: addAutomaticKeepAlives,
        addRepaintBoundaries: addRepaintBoundaries,
        addSemanticIndexes: addSemanticIndexes,
        cacheExtent: cacheExtent,
      );
    }

    return _StaggeredGridViewWidget(
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      gridDelegate: gridDelegate,
      delay: delay,
      duration: duration,
      curve: curve,
      padding: padding,
      scrollDirection: scrollDirection,
      shrinkWrap: shrinkWrap,
      physics: physics,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      cacheExtent: cacheExtent,
      onComplete: onComplete,
    );
  }
}

class _StaggeredGridViewWidget extends StatefulWidget {
  const _StaggeredGridViewWidget({
    required this.itemCount,
    required this.itemBuilder,
    required this.gridDelegate,
    required this.delay,
    required this.duration,
    required this.curve,
    this.padding,
    required this.scrollDirection,
    required this.shrinkWrap,
    this.physics,
    required this.addAutomaticKeepAlives,
    required this.addRepaintBoundaries,
    required this.addSemanticIndexes,
    this.cacheExtent,
    this.onComplete,
  });

  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final SliverGridDelegate gridDelegate;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final EdgeInsetsGeometry? padding;
  final Axis scrollDirection;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool addAutomaticKeepAlives;
  final bool addRepaintBoundaries;
  final bool addSemanticIndexes;
  final double? cacheExtent;
  final VoidCallback? onComplete;

  @override
  State<_StaggeredGridViewWidget> createState() => _StaggeredGridViewWidgetState();
}

class _StaggeredGridViewWidgetState extends State<_StaggeredGridViewWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final totalDelay = widget.delay * widget.itemCount;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration + totalDelay,
    )..forward();

    if (widget.onComplete != null) {
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete?.call();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return GridView.builder(
          padding: widget.padding,
          scrollDirection: widget.scrollDirection,
          shrinkWrap: widget.shrinkWrap,
          physics: widget.physics,
          gridDelegate: widget.gridDelegate,
          itemCount: widget.itemCount,
          addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
          addRepaintBoundaries: widget.addRepaintBoundaries,
          addSemanticIndexes: widget.addSemanticIndexes,
          cacheExtent: widget.cacheExtent,
          itemBuilder: (context, index) {
            final itemDelay = widget.delay * index;
            final itemDuration = widget.duration;
            final itemStart = itemDelay.inMilliseconds /
                (_controller.duration!.inMilliseconds.toDouble());
            final itemEnd = (itemDelay + itemDuration).inMilliseconds /
                (_controller.duration!.inMilliseconds.toDouble());

            double itemProgress = 0.0;
            if (_controller.value >= itemStart) {
              itemProgress = ((_controller.value - itemStart) / (itemEnd - itemStart))
                  .clamp(0.0, 1.0);
            }

            final curvedProgress = widget.curve.transform(itemProgress);
            final slideOffset = Offset(
              0,
              0.3 * (1 - curvedProgress),
            );
            final opacity = curvedProgress;

            return Transform.translate(
              offset: slideOffset,
              child: Opacity(
                opacity: opacity,
                child: widget.itemBuilder(context, index),
              ),
            );
          },
        );
      },
    );
  }
}
