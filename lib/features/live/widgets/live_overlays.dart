import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/live/widgets/live_tiktok_effects.dart';

/// Live stream overlay widgets for TikTok/Bigo style streaming

/// Main overlay stack that manages all active overlays
class LiveOverlayStack extends StatefulWidget {
  final List<StreamOverlay> overlays;
  final Widget child;
  final Size? streamSize;

  const LiveOverlayStack({
    super.key,
    required this.overlays,
    required this.child,
    this.streamSize,
  });

  @override
  State<LiveOverlayStack> createState() => _LiveOverlayStackState();
}

class _LiveOverlayStackState extends State<LiveOverlayStack> {
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        ...widget.overlays
            .where((o) => o.enabled)
            .map((overlay) => _buildOverlay(overlay)),
      ],
    );
  }

  Widget _buildOverlay(StreamOverlay overlay) {
    switch (overlay.type) {
      case 'lowerThird':
        return LowerThirdOverlay(
          data: OverlayDataFromMap.fromMap(overlay.data),
        );
      case 'liveBadge':
        return LiveBadgeOverlay(data: overlay.data);
      case 'countdownTimer':
        return CountdownTimerOverlay(
          data: CountdownDataFromMap.fromMap(overlay.data),
        );
      case 'subscriberGoal':
        return GoalBarOverlay(
          data: GoalBarDataFromMap.fromMap(overlay.data),
          label: 'Subscribers',
          icon: Icons.workspace_premium_rounded,
        );
      case 'donationGoal':
        return GoalBarOverlay(
          data: GoalBarDataFromMap.fromMap(overlay.data),
          label: 'Donations',
          icon: Icons.attach_money_rounded,
        );
      case 'viewerCounter':
        return ViewerCounterOverlay(
          data: ViewerCounterDataFromMap.fromMap(overlay.data),
        );
      case 'animatedNameTag':
        return AnimatedNameTagOverlay(
          data: NameTagDataFromMap.fromMap(overlay.data),
        );
      case 'socialHandle':
        return SocialHandleOverlay(
          data: SocialHandleDataFromMap.fromMap(overlay.data),
        );
      case 'webcamFrame':
        return WebcamFrameOverlay(data: overlay.data);
      case 'animatedBorder':
        return AnimatedBorderOverlay(data: overlay.data);
      case 'neonFrame':
        return NeonFrameOverlay(data: overlay.data);
      case 'streamStarting':
        return StreamStartingOverlay(data: overlay.data);
      case 'streamEnding':
        return StreamEndingOverlay(data: overlay.data);
      case 'screenShare':
        return ScreenShareLayoutOverlay(data: overlay.data);
      case 'pip':
        return PipOverlay(data: overlay.data);
      case 'multiCam':
        return MultiCamOverlay(data: overlay.data);
      case 'splitScreen':
        return SplitScreenOverlay(data: overlay.data);
      case 'animatedBackground':
        return AnimatedBackgroundOverlay(data: overlay.data);
      default:
        return const SizedBox.shrink();
    }
  }
}

/// Extension to create data objects from maps
extension OverlayDataFromMap on LowerThirdData {
  static LowerThirdData fromMap(Map<String, dynamic> map) {
    return LowerThirdData(
      name: map['name'] ?? '',
      title: map['title'] ?? '',
      socialHandle: map['socialHandle'] ?? '',
      showSocial: map['showSocial'] ?? false,
    );
  }
}

extension CountdownDataFromMap on CountdownData {
  static CountdownData fromMap(Map<String, dynamic> map) {
    return CountdownData(
      duration: Duration(seconds: map['durationSeconds'] ?? 300),
      label: map['label'] ?? 'Starting in',
      autoStart: map['autoStart'] ?? false,
    );
  }
}

extension GoalBarDataFromMap on GoalBarData {
  static GoalBarData fromMap(Map<String, dynamic> map) {
    return GoalBarData(
      current: map['current'] ?? 0,
      target: map['target'] ?? 1000,
      label: map['label'] ?? 'Goal',
      icon: IconData(
        map['iconCodePoint'] ?? Icons.star.codePoint,
        fontFamily: 'MaterialIcons',
      ),
    );
  }
}

extension ViewerCounterDataFromMap on ViewerCounterData {
  static ViewerCounterData fromMap(Map<String, dynamic> map) {
    return ViewerCounterData(
      count: map['count'] ?? 0,
      showPeak: map['showPeak'] ?? true,
      animated: map['animated'] ?? true,
    );
  }
}

extension NameTagDataFromMap on NameTagData {
  static NameTagData fromMap(Map<String, dynamic> map) {
    return NameTagData(
      username: map['username'] ?? '',
      displayName: map['displayName'] ?? '',
      verified: map['verified'] ?? false,
      vipLevel: map['vipLevel'] ?? 0,
    );
  }
}

extension SocialHandleDataFromMap on SocialHandleData {
  static SocialHandleData fromMap(Map<String, dynamic> map) {
    return SocialHandleData(
      platform: map['platform'] ?? 'instagram',
      handle: map['handle'] ?? '',
      showIcon: map['showIcon'] ?? true,
    );
  }
}

/// Lower third overlay (name/title display)
class LowerThirdOverlay extends StatefulWidget {
  final LowerThirdData data;

  const LowerThirdOverlay({super.key, required this.data});

  @override
  State<LowerThirdOverlay> createState() => _LowerThirdOverlayState();
}

class _LowerThirdOverlayState extends State<LowerThirdOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Positioned(
      left: 20,
      right: 20,
      bottom: 120,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.9),
                  Colors.black.withValues(alpha: 0.7),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: palette.brand.withValues(alpha: 0.5),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.brand.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Avatar
                CircleAvatar(
                  radius: 22,
                  backgroundColor: palette.brand.withValues(alpha: 0.3),
                  child: widget.data.name.isNotEmpty
                      ? Text(
                          widget.data.name[0].toUpperCase(),
                          style: TextStyle(
                            color: palette.brand,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : Icon(Icons.person, color: palette.brand, size: 22),
                ),
                const SizedBox(width: 14),
                // Name and title
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          widget.data.displayName.isNotEmpty
                              ? widget.data.displayName
                              : widget.data.name,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (widget.data.verified) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            color: Colors.blueAccent,
                            size: 16,
                          ),
                        ],
                        if (widget.data.vipLevel > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'VIP ${widget.data.vipLevel}',
                              style: TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (widget.data.title.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.data.title,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (widget.data.showSocial &&
                        widget.data.socialHandle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.link_rounded,
                            color: Colors.white54,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '@${widget.data.socialHandle}',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Live badge with pulsing animation
class LiveBadgeOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const LiveBadgeOverlay({super.key, required this.data});

  @override
  State<LiveBadgeOverlay> createState() => _LiveBadgeOverlayState();
}

class _LiveBadgeOverlayState extends State<LiveBadgeOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 40,
      left: 20,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.red.withValues(alpha: 0.9),
                    Colors.redAccent.withValues(alpha: 0.9),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withValues(
                      alpha: _pulseAnimation.value * 0.6,
                    ),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: _pulseAnimation.value,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.data['viewerCount']?.toString() ?? '0',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.visibility_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Countdown timer overlay
class CountdownTimerOverlay extends StatefulWidget {
  final CountdownData data;

  const CountdownTimerOverlay({super.key, required this.data});

  @override
  State<CountdownTimerOverlay> createState() => _CountdownTimerOverlayState();
}

class _CountdownTimerOverlayState extends State<CountdownTimerOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Duration _remaining;
  Timer? _timer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _remaining = widget.data.duration;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    if (widget.data.autoStart) {
      _startCountdown();
    }
  }

  void _startCountdown() {
    if (_started) return;
    _started = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_remaining.inSeconds > 0) {
          _remaining -= const Duration(seconds: 1);
          _controller.forward().then((_) => _controller.reverse());
        } else {
          _timer?.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final minutes = _remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = _remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    return Positioned(
      top: 100,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final scale = 1.0 + _controller.value * 0.1;
            return Transform.scale(
              scale: scale,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.9),
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: palette.brand.withValues(alpha: 0.5),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.brand.withValues(alpha: 0.4),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.data.label,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _TimeBlock(value: minutes, label: 'MIN'),
                        Container(
                          width: 2,
                          height: 28,
                          color: Colors.white54,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        _TimeBlock(value: seconds, label: 'SEC'),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final String value;
  final String label;

  const _TimeBlock({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Goal bar overlay (subscriber/donation goals)
class GoalBarOverlay extends StatefulWidget {
  final GoalBarData data;
  final String label;
  final IconData icon;

  const GoalBarOverlay({
    super.key,
    required this.data,
    required this.label,
    required this.icon,
  });

  @override
  State<GoalBarOverlay> createState() => _GoalBarOverlayState();
}

class _GoalBarOverlayState extends State<GoalBarOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: widget.data.progress,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant GoalBarOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.current != widget.data.current ||
        oldWidget.data.target != widget.data.target) {
      _progressAnimation =
          Tween<double>(
            begin: _progressAnimation.value,
            end: widget.data.progress,
          ).animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
          );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = widget.data.target > 10000
        ? Colors.amberAccent
        : palette.brand;

    return Positioned(
      top: 100,
      right: 20,
      child: AnimatedBuilder(
        animation: _progressAnimation,
        builder: (context, _) {
          return Container(
            width: 200,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.9),
                  Colors.black.withValues(alpha: 0.7),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(alpha: 0.5),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(widget.icon, color: color, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      widget.label,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${widget.data.current} / ${widget.data.target}',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 10,
                    color: Colors.white.withValues(alpha: 0.1),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _progressAnimation.value.clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, color.withValues(alpha: 0.7)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${(widget.data.progress * 100).toStringAsFixed(1)}% Complete',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Viewer counter overlay with animated number
class ViewerCounterOverlay extends StatefulWidget {
  final ViewerCounterData data;

  const ViewerCounterOverlay({super.key, required this.data});

  @override
  State<ViewerCounterOverlay> createState() => _ViewerCounterOverlayState();
}

class _ViewerCounterOverlayState extends State<ViewerCounterOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<int> _countAnimation;
  int _previousCount = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _countAnimation = IntTween(
      begin: 0,
      end: widget.data.count,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ViewerCounterOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.count != widget.data.count) {
      _previousCount = oldWidget.data.count;
      _countAnimation = IntTween(begin: _previousCount, end: widget.data.count)
          .animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
          );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Positioned(
      top: 100,
      left: 20,
      child: AnimatedBuilder(
        animation: _countAnimation,
        builder: (context, _) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.85),
                  Colors.black.withValues(alpha: 0.6),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: palette.brand.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.groups_rounded, color: palette.brand, size: 18),
                const SizedBox(width: 8),
                Text(
                  _formatCount(_countAnimation.value),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'viewers',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.data.showPeak) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Peak: ${_formatCount(widget.data.count)}',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

/// Animated name tag overlay
class AnimatedNameTagOverlay extends StatefulWidget {
  final NameTagData data;

  const AnimatedNameTagOverlay({super.key, required this.data});

  @override
  State<AnimatedNameTagOverlay> createState() => _AnimatedNameTagOverlayState();
}

class _AnimatedNameTagOverlayState extends State<AnimatedNameTagOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _floatAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _floatAnimation = Tween<double>(
      begin: -5,
      end: 5,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Positioned(
      top: 50,
      left: 20,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Transform.translate(
            offset: Offset(0, _floatAnimation.value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.9),
                    Colors.black.withValues(alpha: 0.7),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: palette.brand.withValues(
                    alpha: _glowAnimation.value * 0.5,
                  ),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.brand.withValues(
                      alpha: _glowAnimation.value * 0.4,
                    ),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // VIP badge
                  if (widget.data.vipLevel > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.amber.withValues(alpha: 0.8),
                            Colors.orange.withValues(alpha: 0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'VIP ${widget.data.vipLevel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  // Username
                  Text(
                    '@${widget.data.username}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (widget.data.verified) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.verified_rounded,
                      color: Colors.blueAccent,
                      size: 16,
                    ),
                  ],
                  // Display name
                  if (widget.data.displayName.isNotEmpty &&
                      widget.data.displayName != widget.data.username) ...[
                    const SizedBox(width: 8),
                    Text(
                      widget.data.displayName,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Social media handle overlay
class SocialHandleOverlay extends StatefulWidget {
  final SocialHandleData data;

  const SocialHandleOverlay({super.key, required this.data});

  @override
  State<SocialHandleOverlay> createState() => _SocialHandleOverlayState();
}

class _SocialHandleOverlayState extends State<SocialHandleOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final platformColors = {
      'instagram': const Color(0xFFE1306C),
      'tiktok': const Color(0xFF000000),
      'youtube': const Color(0xFFFF0000),
      'twitter': const Color(0xFF1DA1F2),
      'facebook': const Color(0xFF1877F2),
      'twitch': const Color(0xFF9146FF),
    };
    final color =
        platformColors[widget.data.platform.toLowerCase()] ?? palette.brand;

    return Positioned(
      bottom: 200,
      right: 20,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.9),
                Colors.black.withValues(alpha: 0.7),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.data.showIcon) ...[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getPlatformIcon(widget.data.platform),
                    color: color,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Follow on ${_capitalize(widget.data.platform)}',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        '@${widget.data.handle}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Follow',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getPlatformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'instagram':
        return Icons.camera_alt_rounded;
      case 'tiktok':
        return Icons.music_note_rounded;
      case 'youtube':
        return Icons.play_circle_rounded;
      case 'twitter':
        return Icons.alternate_email_rounded;
      case 'facebook':
        return Icons.facebook_rounded;
      case 'twitch':
        return Icons.tv_rounded;
      default:
        return Icons.link_rounded;
    }
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}

/// Webcam frame overlay
class WebcamFrameOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const WebcamFrameOverlay({super.key, required this.data});

  @override
  State<WebcamFrameOverlay> createState() => _WebcamFrameOverlayState();
}

class _WebcamFrameOverlayState extends State<WebcamFrameOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
    _rotationAnimation = Tween<double>(
      begin: 0,
      end: 2 * math.pi,
    ).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cornerSize = 30.0;
    final cornerThickness = 3.0;

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _rotationAnimation,
          builder: (context, _) {
            return CustomPaint(
              painter: _WebcamFramePainter(
                color: widget.data['color'] as Color? ?? palette.brand,
                cornerSize: cornerSize,
                cornerThickness: cornerThickness,
                rotation: _rotationAnimation.value,
                animated: widget.data['animated'] ?? true,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _WebcamFramePainter extends CustomPainter {
  final Color color;
  final double cornerSize;
  final double cornerThickness;
  final double rotation;
  final bool animated;

  _WebcamFramePainter({
    required this.color,
    required this.cornerSize,
    required this.cornerThickness,
    required this.rotation,
    required this.animated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = cornerThickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final margin = 20.0;
    final rect = Rect.fromLTWH(
      margin,
      margin,
      size.width - 2 * margin,
      size.height - 2 * margin,
    );

    // Draw animated corners
    _drawCorner(
      canvas,
      rect.topLeft,
      Offset(cornerSize, 0),
      Offset(0, cornerSize),
      paint,
    );
    _drawCorner(
      canvas,
      rect.topRight,
      Offset(-cornerSize, 0),
      Offset(0, cornerSize),
      paint,
    );
    _drawCorner(
      canvas,
      rect.bottomLeft,
      Offset(cornerSize, 0),
      Offset(0, -cornerSize),
      paint,
    );
    _drawCorner(
      canvas,
      rect.bottomRight,
      Offset(-cornerSize, 0),
      Offset(0, -cornerSize),
      paint,
    );

    // Draw rotating center indicator if animated
    if (animated) {
      final centerPaint = Paint()
        ..color = color.withValues(alpha: 0.3)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(
        rect.center,
        40 + math.sin(rotation * 2) * 10,
        centerPaint,
      );
      canvas.drawCircle(
        rect.center,
        60 + math.cos(rotation * 3) * 15,
        centerPaint,
      );
    }
  }

  void _drawCorner(
    Canvas canvas,
    Offset corner,
    Offset hOffset,
    Offset vOffset,
    Paint paint,
  ) {
    final path = Path()
      ..moveTo(corner.dx, corner.dy)
      ..lineTo(corner.dx + hOffset.dx, corner.dy + hOffset.dy)
      ..moveTo(corner.dx, corner.dy)
      ..lineTo(corner.dx + vOffset.dx, corner.dy + vOffset.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _WebcamFramePainter &&
        oldDelegate.rotation != rotation;
  }
}

/// Animated border overlay
class AnimatedBorderOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const AnimatedBorderOverlay({super.key, required this.data});

  @override
  State<AnimatedBorderOverlay> createState() => _AnimatedBorderOverlayState();
}

class _AnimatedBorderOverlayState extends State<AnimatedBorderOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.data['color'] as Color? ?? Colors.purpleAccent;

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final pulse = 0.5 + math.sin(_controller.value * math.pi * 2) * 0.5;
            return Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: color.withValues(alpha: pulse),
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: pulse * 0.5),
                    blurRadius: 30,
                    spreadRadius: 2,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Neon frame overlay
class NeonFrameOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const NeonFrameOverlay({super.key, required this.data});

  @override
  State<NeonFrameOverlay> createState() => _NeonFrameOverlayState();
}

class _NeonFrameOverlayState extends State<NeonFrameOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.data['color'] as Color? ?? Colors.cyanAccent;

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final intensity = 0.5 + _controller.value * 0.5;
            return Container(
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: color.withValues(alpha: intensity),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: intensity * 0.8),
                    blurRadius: 30,
                    spreadRadius: 5,
                  ),
                  BoxShadow(
                    color: color.withValues(alpha: intensity * 0.4),
                    blurRadius: 60,
                    spreadRadius: 10,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Stream starting soon overlay
class StreamStartingOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const StreamStartingOverlay({super.key, required this.data});

  @override
  State<StreamStartingOverlay> createState() => _StreamStartingOverlayState();
}

class _StreamStartingOverlayState extends State<StreamStartingOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.95),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated play button
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            palette.brand.withValues(
                              alpha: _pulseAnimation.value,
                            ),
                            palette.brand.withValues(
                              alpha: _pulseAnimation.value * 0.7,
                            ),
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: palette.brand.withValues(
                              alpha: _pulseAnimation.value * 0.6,
                            ),
                            blurRadius: 40,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 60,
                      ),
                    ),
                    const SizedBox(height: 30),
                    // Title
                    Text(
                      widget.data['title'] ?? 'Stream Starting Soon',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Subtitle
                    Text(
                      widget.data['subtitle'] ??
                          'Get ready for an amazing live stream!',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 30),
                    // Countdown
                    CountdownTimerOverlay(
                      data: CountdownData(
                        duration: Duration(
                          minutes: widget.data['minutes'] ?? 5,
                        ),
                        label: 'Starting in',
                        autoStart: true,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Stream ending overlay
class StreamEndingOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const StreamEndingOverlay({super.key, required this.data});

  @override
  State<StreamEndingOverlay> createState() => _StreamEndingOverlayState();
}

class _StreamEndingOverlayState extends State<StreamEndingOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.95),
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.grey.withValues(alpha: 0.8),
                          Colors.grey.shade700.withValues(alpha: 0.8),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.stop_circle_rounded,
                      color: Colors.white,
                      size: 60,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    widget.data['title'] ?? 'Stream Ended',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.data['subtitle'] ?? 'Thanks for watching!',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 30),
                  // Stats
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StatItem(
                          label: 'Viewers',
                          value: widget.data['totalViewers']?.toString() ?? '0',
                          icon: Icons.visibility_rounded,
                        ),
                        const SizedBox(width: 30),
                        _StatItem(
                          label: 'Gifts',
                          value: widget.data['totalGifts']?.toString() ?? '0',
                          icon: Icons.card_giftcard_rounded,
                        ),
                        const SizedBox(width: 30),
                        _StatItem(
                          label: 'Likes',
                          value: widget.data['totalLikes']?.toString() ?? '0',
                          icon: Icons.favorite_rounded,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Screen share layout overlay
class ScreenShareLayoutOverlay extends StatelessWidget {
  final Map<String, dynamic> data;

  const ScreenShareLayoutOverlay({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final streamUrl = data['streamUrl'] as String?;
    final isHost = data['isHost'] as bool? ?? false;

    if (streamUrl == null || streamUrl.isEmpty) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.screen_share_rounded, size: 64, color: Colors.white54),
              const SizedBox(height: 16),
              Text(
                isHost ? 'Start screen sharing to broadcast' : 'Waiting for host to share screen',
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Screen share video feed
        Positioned.fill(
          child: Image.network(
            streamUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: Colors.grey.shade900,
              child: Center(
                child: Icon(Icons.broken_image_outlined, size: 64, color: Colors.white30),
              ),
            ),
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                color: Colors.grey.shade900,
                child: Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                        : null,
                    color: Colors.white,
                  ),
                ),
              );
            },
          ),
        ),
        // Screen share indicator
        Positioned(
          top: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'SCREEN SHARE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Host controls
        if (isHost)
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: () {
                  // Trigger stop screen share
                  // This would call a callback or use a provider
                },
                icon: const Icon(Icons.stop_screen_share_rounded, size: 18),
                label: const Text('Stop Sharing'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Picture-in-Picture overlay
class PipOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const PipOverlay({super.key, required this.data});

  @override
  State<PipOverlay> createState() => _PipOverlayState();
}

class _PipOverlayState extends State<PipOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Offset _position = const Offset(20, 100);
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pipWidth = size.width * 0.3;
    final pipHeight = pipWidth * 9 / 16;

    // Get video feed URL from data
    final videoUrl = widget.data['videoUrl'] as String?;
    final isLocal = widget.data['isLocal'] as bool? ?? false;

    return Positioned(
      left: _position.dx.clamp(0, size.width - pipWidth - 20),
      top: _position.dy.clamp(0, size.height - pipHeight - 100),
      child: GestureDetector(
        onPanStart: (_) => _isDragging = true,
        onPanUpdate: (details) {
          if (!_isDragging) return;
          setState(() {
            _position += details.delta;
          });
        },
        onPanEnd: (_) => _isDragging = false,
        child: Container(
          width: pipWidth,
          height: pipHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Video feed
                if (videoUrl != null && videoUrl.isNotEmpty)
                  Image.network(
                    videoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey.shade900,
                      child: Center(
                        child: Icon(
                          isLocal ? Icons.videocam_off_rounded : Icons.wifi_off_rounded,
                          size: 32,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey.shade900,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white54,
                          ),
                        ),
                      );
                    },
                  )
                else
                  Container(
                    color: Colors.grey.shade900,
                    child: Center(
                      child: Icon(
                        isLocal ? Icons.videocam_rounded : Icons.cloud_off_rounded,
                        size: 32,
                        color: Colors.white30,
                      ),
                    ),
                  ),
                // PiP indicator
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.picture_in_picture_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'PiP',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Multi-camera layout overlay
class MultiCamOverlay extends StatelessWidget {
  final Map<String, dynamic> data;

  const MultiCamOverlay({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final cameras = (data['cameras'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    if (cameras.isEmpty) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Text(
            'Add cameras to use multi-cam layout',
            style: TextStyle(color: Colors.white54, fontSize: 16),
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cameras.length > 2 ? 2 : cameras.length,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: cameras.length,
      itemBuilder: (context, index) {
        final cam = cameras[index];
        final url = cam['url'] as String?;
        final label = cam['label'] as String? ?? 'Camera ${index + 1}';

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                url != null && url.isNotEmpty
                    ? Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: Colors.grey.shade900,
                          child: Center(
                            child: Text(label, style: TextStyle(color: Colors.white54)),
                          ),
                        ),
                      )
                    : Container(
                        color: Colors.grey.shade900,
                        child: Center(
                          child: Text(label, style: TextStyle(color: Colors.white54)),
                        ),
                      ),
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Split screen overlay
class SplitScreenOverlay extends StatelessWidget {
  final Map<String, dynamic> data;

  const SplitScreenOverlay({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final leftUrl = data['leftUrl'] as String?;
    final rightUrl = data['rightUrl'] as String?;
    final leftLabel = data['leftLabel'] as String? ?? 'Left Feed';
    final rightLabel = data['rightLabel'] as String? ?? 'Right Feed';

    return Row(
      children: [
        // Left panel
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  leftUrl != null && leftUrl.isNotEmpty
                      ? Image.network(
                          leftUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildPlaceholder(leftLabel),
                        )
                      : _buildPlaceholder(leftLabel),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        leftLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Right panel
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  rightUrl != null && rightUrl.isNotEmpty
                      ? Image.network(
                          rightUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildPlaceholder(rightLabel),
                        )
                      : _buildPlaceholder(rightLabel),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        rightLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder(String label) {
    return Container(
      color: Colors.grey.shade900,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.videocam_off_rounded, size: 32, color: Colors.white30),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Animated background overlay
class AnimatedBackgroundOverlay extends StatefulWidget {
  final Map<String, dynamic> data;

  const AnimatedBackgroundOverlay({super.key, required this.data});

  @override
  State<AnimatedBackgroundOverlay> createState() =>
      _AnimatedBackgroundOverlayState();
}

class _AnimatedBackgroundOverlayState extends State<AnimatedBackgroundOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<_BgParticle> _particles = [];
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    // Create particles
    for (int i = 0; i < 30; i++) {
      _particles.add(
        _BgParticle(
          x: _random.nextDouble(),
          y: _random.nextDouble(),
          size: 2 + _random.nextDouble() * 6,
          speed: 0.1 + _random.nextDouble() * 0.3,
          color: _randomColor(),
          angle: _random.nextDouble() * 2 * math.pi,
        ),
      );
    }
  }

  Color _randomColor() {
    final colors = [
      Colors.purpleAccent,
      Colors.cyanAccent,
      Colors.pinkAccent,
      Colors.amberAccent,
      Colors.greenAccent,
    ];
    return colors[_random.nextInt(colors.length)];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _AnimatedBackgroundPainter(
                particles: _particles,
                progress: _controller.value,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _BgParticle {
  double x, y;
  final double size;
  final double speed;
  final Color color;
  double angle;

  _BgParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.color,
    required this.angle,
  });
}

class _AnimatedBackgroundPainter extends CustomPainter {
  final List<_BgParticle> particles;
  final double progress;

  _AnimatedBackgroundPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    // Draw only transparent particles over the camera feed. A live effect must
    // never paint an opaque background above the host's video.
    for (final particle in particles) {
      final paint = Paint()
        ..color = particle.color.withValues(
          alpha:
              0.08 + 0.12 * math.sin(progress * math.pi * 2 + particle.angle),
        )
        ..style = PaintingStyle.fill;

      final x =
          (particle.x +
              math.sin(progress * math.pi * 2 + particle.angle) * 0.1) *
          size.width;
      final y = (particle.y + progress * particle.speed) % 1.0 * size.height;

      canvas.drawCircle(Offset(x, y), particle.size, paint);

      // Draw glow
      final glowPaint = Paint()
        ..color = particle.color.withValues(alpha: 0.04)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
      canvas.drawCircle(Offset(x, y), particle.size * 3, glowPaint);
    }

    // Draw connecting lines
    final linePaint = Paint()
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < particles.length; i++) {
      for (int j = i + 1; j < particles.length; j++) {
        final p1 = particles[i];
        final p2 = particles[j];
        final x1 =
            (p1.x + math.sin(progress * math.pi * 2 + p1.angle) * 0.1) *
            size.width;
        final y1 = (p1.y + progress * p1.speed) % 1.0 * size.height;
        final x2 =
            (p2.x + math.sin(progress * math.pi * 2 + p2.angle) * 0.1) *
            size.width;
        final y2 = (p2.y + progress * p2.speed) % 1.0 * size.height;
        final dist = math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2));
        if (dist < 150) {
          linePaint.color = p1.color.withValues(alpha: (1 - dist / 150) * 0.2);
          canvas.drawLine(Offset(x1, y1), Offset(x2, y2), linePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is _AnimatedBackgroundPainter &&
        oldDelegate.progress != progress;
  }
}

/// Beauty filter control panel
class BeautyFilterPanel extends StatefulWidget {
  final Function(BeautyLevel) onBeautyChanged;
  final Function(ArFilterType) onArFilterChanged;
  final Function(BackgroundType) onBackgroundChanged;
  final Function(ColorGrade) onColorGradeChanged;
  final BeautyLevel currentBeauty;
  final ArFilterType currentArFilter;
  final BackgroundType currentBackground;
  final ColorGrade currentColorGrade;

  const BeautyFilterPanel({
    super.key,
    required this.onBeautyChanged,
    required this.onArFilterChanged,
    required this.onBackgroundChanged,
    required this.onColorGradeChanged,
    required this.currentBeauty,
    required this.currentArFilter,
    required this.currentBackground,
    required this.currentColorGrade,
  });

  @override
  State<BeautyFilterPanel> createState() => _BeautyFilterPanelState();
}

class _BeautyFilterPanelState extends State<BeautyFilterPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final screenH = MediaQuery.sizeOf(context).height;
    return Container(
      height: (screenH * 0.42).clamp(280.0, 420.0),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Text(
                  'Camera & Beauty',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          // Tabs
          Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: palette.brand,
                borderRadius: BorderRadius.circular(20),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: palette.textSecondary,
              labelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              tabs: const [
                Tab(text: 'Beauty'),
                Tab(text: 'AR Filters'),
                Tab(text: 'Background'),
                Tab(text: 'Color Grade'),
              ],
            ),
          ),
          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _BeautyTab(
                  current: widget.currentBeauty,
                  onChanged: widget.onBeautyChanged,
                ),
                _ArFiltersTab(
                  current: widget.currentArFilter,
                  onChanged: widget.onArFilterChanged,
                ),
                _BackgroundTab(
                  current: widget.currentBackground,
                  onChanged: widget.onBackgroundChanged,
                ),
                _ColorGradeTab(
                  current: widget.currentColorGrade,
                  onChanged: widget.onColorGradeChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BeautyTab extends StatelessWidget {
  final BeautyLevel current;
  final Function(BeautyLevel) onChanged;

  const _BeautyTab({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: BeautyLevel.values.map((level) {
        final isSelected = level == current;
        return GestureDetector(
          onTap: () => onChanged(level),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSelected
                  ? palette.brand.withValues(alpha: 0.2)
                  : palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? palette.brand : palette.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isSelected ? palette.brand : Colors.grey)
                        .withValues(alpha: 0.2),
                  ),
                  child: Icon(
                    Icons.face_retouching_natural_rounded,
                    color: isSelected ? palette.brand : palette.textSecondary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        level.label,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getBeautyDescription(level),
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: palette.brand,
                    size: 24,
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  String _getBeautyDescription(BeautyLevel level) {
    switch (level) {
      case BeautyLevel.off:
        return 'No beauty filter applied';
      case BeautyLevel.natural:
        return 'Subtle skin smoothing';
      case BeautyLevel.smooth:
        return 'Moderate skin smoothing & tone';
      case BeautyLevel.flawless:
        return 'Strong smoothing, blemish removal';
      case BeautyLevel.glamour:
        return 'Maximum enhancement, airbrush look';
    }
  }
}

class _ArFiltersTab extends StatelessWidget {
  final ArFilterType current;
  final Function(ArFilterType) onChanged;

  const _ArFiltersTab({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.9,
      ),
      itemCount: ArFilterType.values.length,
      itemBuilder: (context, index) {
        final filter = ArFilterType.values[index];
        final isSelected = filter == current;

        return GestureDetector(
          onTap: () => onChanged(filter),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected
                  ? palette.brand.withValues(alpha: 0.2)
                  : palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? palette.brand : palette.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isSelected ? palette.brand : Colors.grey)
                        .withValues(alpha: 0.2),
                  ),
                  child: Icon(
                    _getFilterIcon(filter),
                    color: isSelected ? palette.brand : palette.textSecondary,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  filter.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData _getFilterIcon(ArFilterType filter) {
    switch (filter) {
      case ArFilterType.none:
        return Icons.block_rounded;
      case ArFilterType.cat:
        return Icons.pets_rounded;
      case ArFilterType.dog:
        return Icons.pets_rounded;
      case ArFilterType.bunny:
        return Icons.cruelty_free_rounded;
      case ArFilterType.glasses:
        return Icons.visibility_rounded;
      case ArFilterType.mustache:
        return Icons.face_rounded;
      case ArFilterType.flower:
        return Icons.local_florist_rounded;
      case ArFilterType.butterfly:
        return Icons.scatter_plot_rounded;
      case ArFilterType.angel:
        return Icons.auto_awesome_rounded;
      case ArFilterType.devil:
        return Icons.whatshot_rounded;
    }
  }
}

class _BackgroundTab extends StatelessWidget {
  final BackgroundType current;
  final Function(BackgroundType) onChanged;

  const _BackgroundTab({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.2,
      ),
      itemCount: BackgroundType.values.length,
      itemBuilder: (context, index) {
        final bg = BackgroundType.values[index];
        final isSelected = bg == current;

        return GestureDetector(
          onTap: () => onChanged(bg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected
                  ? palette.brand.withValues(alpha: 0.2)
                  : palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? palette.brand : palette.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: _getBgGradient(bg),
                  ),
                  child: bg.assetName != null
                      ? Icon(
                          Icons.image_rounded,
                          color: isSelected
                              ? palette.brand
                              : palette.textSecondary,
                          size: 28,
                        )
                      : Icon(
                          Icons.blur_on_rounded,
                          color: isSelected
                              ? palette.brand
                              : palette.textSecondary,
                          size: 28,
                        ),
                ),
                const SizedBox(height: 8),
                Text(
                  bg.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Gradient? _getBgGradient(BackgroundType bg) {
    switch (bg) {
      case BackgroundType.none:
        return null;
      case BackgroundType.blur:
        return LinearGradient(
          colors: [Colors.grey.shade800, Colors.grey.shade900],
        );
      case BackgroundType.classroom:
        return const LinearGradient(
          colors: [Color(0xFF4A90E2), Color(0xFF357ABD)],
        );
      case BackgroundType.studio:
        return const LinearGradient(
          colors: [Color(0xFF2C3E50), Color(0xFF1A252F)],
        );
      case BackgroundType.nature:
        return const LinearGradient(
          colors: [Color(0xFF27AE60), Color(0xFF1E824C)],
        );
      case BackgroundType.city:
        return const LinearGradient(
          colors: [Color(0xFF8E44AD), Color(0xFF6C3A8C)],
        );
      case BackgroundType.space:
        return const LinearGradient(
          colors: [Color(0xFF0B0C2A), Color(0xFF1B1F3B)],
        );
      case BackgroundType.abstract:
        return const LinearGradient(
          colors: [Color(0xFFE74C3C), Color(0xFF8E44AD)],
        );
      case BackgroundType.gradient:
        return const LinearGradient(
          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
        );
      case BackgroundType.custom:
        return const LinearGradient(
          colors: [Color(0xFFFC466B), Color(0xFF3F5EFB)],
        );
    }
  }
}

class _ColorGradeTab extends StatelessWidget {
  final ColorGrade current;
  final Function(ColorGrade) onChanged;

  const _ColorGradeTab({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.9,
      ),
      itemCount: ColorGrade.values.length,
      itemBuilder: (context, index) {
        final grade = ColorGrade.values[index];
        final isSelected = grade == current;

        return GestureDetector(
          onTap: () => onChanged(grade),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected
                  ? palette.brand.withValues(alpha: 0.2)
                  : palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? palette.brand : palette.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: _getGradeGradient(grade),
                  ),
                  child: isSelected
                      ? Icon(Icons.check_rounded, color: Colors.white, size: 28)
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  grade.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Gradient? _getGradeGradient(ColorGrade grade) {
    switch (grade) {
      case ColorGrade.none:
        return null;
      case ColorGrade.cinematic:
        return const LinearGradient(
          colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
        );
      case ColorGrade.vintage:
        return const LinearGradient(
          colors: [Color(0xFFD4A574), Color(0xFF8B6914)],
        );
      case ColorGrade.warm:
        return const LinearGradient(
          colors: [Color(0xFFFF6B35), Color(0xFFF7931E)],
        );
      case ColorGrade.cool:
        return const LinearGradient(
          colors: [Color(0xFF4ECDC4), Color(0xFF44A08D)],
        );
      case ColorGrade.moody:
        return const LinearGradient(
          colors: [Color(0xFF2C3E50), Color(0xFF1A1A2E)],
        );
      case ColorGrade.vibrant:
        return const LinearGradient(
          colors: [Color(0xFFEE0979), Color(0xFFFF6A00)],
        );
      case ColorGrade.bw:
        return const LinearGradient(colors: [Colors.black, Colors.white]);
      case ColorGrade.film:
        return const LinearGradient(
          colors: [Color(0xFF8B4513), Color(0xFFDEB887)],
        );
      case ColorGrade.pastel:
        return const LinearGradient(
          colors: [Color(0xFFFFB3BA), Color(0xFFFFDFBA)],
        );
      case ColorGrade.neon:
        return const LinearGradient(
          colors: [Color(0xFF00FFFF), Color(0xFFFF00FF)],
        );
      case ColorGrade.cyberpunk:
        return const LinearGradient(
          colors: [Color(0xFF0F0C29), Color(0xFF302B63), Color(0xFF24243E)],
        );
    }
  }
}
