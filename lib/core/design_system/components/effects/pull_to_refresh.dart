import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Pull-to-refresh indicator with customizable animation.
///
/// Shows animated progress during pull and refresh.
/// Supports custom headers, animations, and completion states.
class PullToRefresh extends StatefulWidget {
  const PullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.header,
    this.triggerDistance = 80,
    this.completeDistance = 60,
    this.animationDuration = Motion.medium,
    this.displacement = 40,
    this.onStateChange,
    this.physics,
  }) : assert(triggerDistance > 0),
       assert(completeDistance >= 0),
       assert(displacement >= 0),
       assert(animationDuration >= Duration.zero);

  /// Callback when refresh is triggered.
  final Future<void> Function() onRefresh;

  /// Scrollable child content.
  final Widget child;

  /// Custom header widget.
  final Widget? header;

  /// Distance to pull before refresh triggers.
  final double triggerDistance;

  /// Distance to show completion state.
  final double completeDistance;

  /// Animation duration.
  final Duration animationDuration;

  /// Content displacement during pull.
  final double displacement;

  /// Callback when refresh state changes.
  final ValueChanged<PullToRefreshState>? onStateChange;

  /// Scroll physics.
  final ScrollPhysics? physics;

  @override
  State<PullToRefresh> createState() => _PullToRefreshState();
}

enum PullToRefreshState {
  idle,
  pulling,
  triggered,
  refreshing,
  completing,
  complete,
}

class _PullToRefreshState extends State<PullToRefresh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  PullToRefreshState _state = PullToRefreshState.idle;
  double _pullDistance = 0.0;
  bool _isRefreshing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setState(PullToRefreshState newState) {
    if (!mounted || _state == newState) return;
    setState(() => _state = newState);
    widget.onStateChange?.call(newState);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) return false;
        if (notification is ScrollUpdateNotification) {
          _handleScrollUpdate(notification.metrics);
        } else if (notification is OverscrollNotification) {
          _handleOverscroll(notification);
        } else if (notification is ScrollEndNotification) {
          _handleScrollEnd();
        }
        return false;
      },
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(physics: widget.physics),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Header
            if (_state != PullToRefreshState.idle)
              Positioned(
                top:
                    -widget.triggerDistance -
                    widget.displacement +
                    _pullDistance,
                left: 0,
                right: 0,
                height: widget.triggerDistance + widget.displacement,
                child: _buildHeader(),
              ),

            // Content with pull displacement
            Transform.translate(
              offset: _holdsContentOpen
                  ? Offset(0, widget.displacement)
                  : Offset(0, _pullDistance * 0.5),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }

  bool get _holdsContentOpen =>
      _state == PullToRefreshState.refreshing ||
      _state == PullToRefreshState.completing ||
      _state == PullToRefreshState.complete;

  void _handleScrollUpdate(ScrollMetrics metrics) {
    if (_isRefreshing || _holdsContentOpen) return;
    if (metrics.pixels < metrics.minScrollExtent) {
      _updatePullDistance(
        (metrics.minScrollExtent - metrics.pixels).clamp(
          0.0,
          widget.triggerDistance + widget.displacement,
        ),
      );
    } else if (metrics.pixels > metrics.minScrollExtent) {
      _updatePullDistance(0.0);
    }
  }

  void _handleOverscroll(OverscrollNotification notification) {
    if (_isRefreshing || _holdsContentOpen || notification.overscroll >= 0)
      return;
    final pull = (_pullDistance - notification.overscroll * 0.5).clamp(
      0.0,
      widget.triggerDistance + widget.displacement,
    );
    _updatePullDistance(pull);
  }

  void _updatePullDistance(double distance) {
    if (!mounted) return;
    final nextState = distance == 0
        ? PullToRefreshState.idle
        : distance >= widget.triggerDistance
        ? PullToRefreshState.triggered
        : PullToRefreshState.pulling;
    final previousState = _state;
    if (_pullDistance == distance && previousState == nextState) return;
    setState(() {
      _pullDistance = distance;
      _state = nextState;
    });
    if (previousState != nextState) widget.onStateChange?.call(nextState);
  }

  void _handleScrollEnd() {
    if (_state == PullToRefreshState.triggered) {
      _startRefresh();
    } else if (_state == PullToRefreshState.pulling) {
      _reset();
    }
  }

  Future<void> _startRefresh() async {
    if (_isRefreshing || !mounted) return;
    _isRefreshing = true;
    _setState(PullToRefreshState.refreshing);
    setState(() {
      _pullDistance = widget.completeDistance.clamp(
        0.0,
        widget.triggerDistance + widget.displacement,
      );
    });
    _controller
      ..duration = widget.animationDuration
      ..forward();

    try {
      await widget.onRefresh();
      if (!mounted) return;
      _controller
        ..reset()
        ..forward();
      _setState(PullToRefreshState.completing);
      await Future<void>.delayed(
        widget.completeDistance == 0
            ? Duration.zero
            : const Duration(milliseconds: 500),
      );
      if (!mounted) return;
      _setState(PullToRefreshState.complete);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) _reset();
    } catch (_) {
      if (mounted) _reset();
    } finally {
      _isRefreshing = false;
    }
  }

  void _reset() {
    if (!mounted) return;
    final oldState = _state;
    setState(() {
      _state = PullToRefreshState.idle;
      _pullDistance = 0.0;
    });
    if (oldState != PullToRefreshState.idle) {
      widget.onStateChange?.call(PullToRefreshState.idle);
    }
    _controller.reset();
  }

  @override
  void didUpdateWidget(covariant PullToRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animationDuration != widget.animationDuration) {
      _controller.duration = widget.animationDuration;
    }
  }

  Widget _buildHeader() {
    final palette = context.palette;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        double progress = 0.0;
        if (_state == PullToRefreshState.pulling ||
            _state == PullToRefreshState.triggered) {
          progress = (_pullDistance / widget.triggerDistance).clamp(0.0, 1.0);
        } else if (_state == PullToRefreshState.refreshing) {
          progress = _controller.value;
        }

        return widget.header ??
            _DefaultPullToRefreshHeader(
              progress: progress,
              state: _state,
              triggerDistance: widget.triggerDistance,
              pullDistance: _pullDistance,
              color: palette.brand,
            );
      },
    );
  }
}

class _DefaultPullToRefreshHeader extends StatelessWidget {
  const _DefaultPullToRefreshHeader({
    required this.progress,
    required this.state,
    required this.triggerDistance,
    required this.pullDistance,
    required this.color,
  });

  final double progress;
  final PullToRefreshState state;
  final double triggerDistance;
  final double pullDistance;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      height: triggerDistance,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Progress indicator
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40,
            height: 40,
            child: state == PullToRefreshState.refreshing
                ? CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  )
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      // Background ring
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          strokeWidth: 3,
                          backgroundColor: Colors.transparent,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            color.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      // Arrow or checkmark
                      AnimatedRotation(
                        turns: state == PullToRefreshState.triggered ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          state == PullToRefreshState.triggered
                              ? Icons.check_rounded
                              : Icons.arrow_downward_rounded,
                          color: color,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          // Status text
          Text(
            state == PullToRefreshState.pulling
                ? 'Pull to refresh'
                : state == PullToRefreshState.triggered
                ? 'Release to refresh'
                : state == PullToRefreshState.refreshing
                ? 'Refreshing...'
                : state == PullToRefreshState.completing
                ? 'Complete!'
                : 'Pull to refresh',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: DesignTokens.fontCaption,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Custom pull-to-refresh with animated mascot.
class MascotPullToRefresh extends StatelessWidget {
  const MascotPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.mascot,
    this.triggerDistance = 100,
    this.animationDuration = Motion.medium,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final Widget? mascot;
  final double triggerDistance;
  final Duration animationDuration;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return PullToRefresh(
      onRefresh: onRefresh,
      triggerDistance: triggerDistance,
      animationDuration: animationDuration,
      child: child,
      header: _MascotHeader(
        mascot:
            mascot ??
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [palette.brand, palette.brandSoft],
                ),
              ),
              child: Icon(
                Icons.rocket_launch_rounded,
                size: 30,
                color: Colors.white,
              ),
            ),
      ),
    );
  }
}

class _MascotHeader extends StatefulWidget {
  const _MascotHeader({required this.mascot});

  final Widget mascot;

  @override
  State<_MascotHeader> createState() => _MascotHeaderState();
}

class _MascotHeaderState extends State<_MascotHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat(reverse: true);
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
        return Transform.translate(
          offset: Offset(0, -10 * _controller.value),
          child: Transform.rotate(
            angle: 0.1 * math.sin(_controller.value * 2 * math.pi),
            child: widget.mascot,
          ),
        );
      },
    );
  }
}

/// Pull-to-refresh with custom animated logo.
class LogoPullToRefresh extends StatefulWidget {
  const LogoPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.logo,
    this.triggerDistance = 80,
    this.animationDuration = Motion.medium,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final Widget? logo;
  final double triggerDistance;
  final Duration animationDuration;

  @override
  State<LogoPullToRefresh> createState() => _LogoPullToRefreshState();
}

class _LogoPullToRefreshState extends State<LogoPullToRefresh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return PullToRefresh(
      onRefresh: widget.onRefresh,
      triggerDistance: widget.triggerDistance,
      animationDuration: widget.animationDuration,
      child: widget.child,
      header: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Container(
            height: widget.triggerDistance,
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Transform.scale(
                  scale: 0.8 + 0.4 * _controller.value,
                  child: Transform.rotate(
                    angle: 0.3 * math.sin(_controller.value * 4 * math.pi),
                    child:
                        widget.logo ??
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [palette.brand, palette.brandSoft],
                            ),
                          ),
                          child: Icon(
                            Icons.bolt_rounded,
                            size: 28,
                            color: Colors.white,
                          ),
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pull to refresh',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: DesignTokens.fontCaption,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
      onStateChange: (state) {
        if (state == PullToRefreshState.pulling ||
            state == PullToRefreshState.triggered) {
          _controller.forward();
        } else if (state == PullToRefreshState.refreshing) {
          _controller.repeat(reverse: true);
        } else {
          _controller.stop();
          _controller.reset();
        }
      },
    );
  }
}
