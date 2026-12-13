import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Animated presence indicator showing user online/offline status.
///
/// Supports multiple states: online, offline, busy, away, invisible.
/// Features smooth state transitions and optional pulsing for online state.
class AnimatedPresenceIndicator extends StatefulWidget {
  const AnimatedPresenceIndicator({
    super.key,
    required this.status,
    this.size = 12,
    this.borderWidth = 2,
    this.borderColor,
    this.showPulse = true,
    this.onTap,
    this.tooltip,
  });

  /// User presence status.
  final PresenceStatus status;

  /// Size of the indicator dot.
  final double size;

  /// Border width around the dot.
  final double borderWidth;

  /// Border color. Defaults to surface color.
  final Color? borderColor;

  /// Whether to show pulse animation for online status.
  final bool showPulse;

  /// Optional tap handler.
  final VoidCallback? onTap;

  /// Tooltip text.
  final String? tooltip;

  @override
  State<AnimatedPresenceIndicator> createState() => _AnimatedPresenceIndicatorState();
}

enum PresenceStatus {
  online,
  offline,
  busy,
  away,
  invisible,
}

class _AnimatedPresenceIndicatorState extends State<AnimatedPresenceIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  late final AnimationController _stateController = AnimationController(
    vsync: this,
    duration: Motion.medium,
  );

  bool _pulseRunning = false;
  PresenceStatus _previousStatus = PresenceStatus.offline;

  @override
  void initState() {
    super.initState();
    _previousStatus = widget.status;
    _updateAnimations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = Motion.reduced(context);
    if (reduce && _pulseRunning) {
      _pulseController.stop();
      _pulseRunning = false;
    } else if (!reduce && !_pulseRunning && widget.showPulse && widget.status == PresenceStatus.online) {
      _pulseController.repeat(reverse: true);
      _pulseRunning = true;
    }
  }

  @override
  void didUpdateWidget(AnimatedPresenceIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _previousStatus = oldWidget.status;
      _updateAnimations();
    }
  }

  void _updateAnimations() {
    final reduce = Motion.reduced(context);

    // State transition animation
    _stateController.forward(from: 0);

    // Pulse animation for online status
    if (widget.showPulse && widget.status == PresenceStatus.online && !reduce) {
      if (!_pulseRunning) {
        _pulseController.repeat(reverse: true);
        _pulseRunning = true;
      }
    } else {
      if (_pulseRunning) {
        _pulseController.stop();
        _pulseRunning = false;
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _stateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final borderColor = widget.borderColor ?? palette.surface;

    return AnimatedBuilder(
      animation: Listenable.merge([_stateController, _pulseController]),
      builder: (context, _) {
        final stateProgress = Curves.easeOutCubic.transform(_stateController.value);
        final pulseProgress = _pulseRunning ? _pulseController.value : 0;

        // Calculate scale for state transition
        final scale = 0.5 + 0.5 * stateProgress;

        // Calculate pulse effect for online status
        double pulseScale = 1.0;
        double pulseOpacity = 0.0;
        if (widget.status == PresenceStatus.online && widget.showPulse) {
          pulseScale = 1.0 + 0.4 * (0.5 + 0.5 * math.sin(pulseProgress * 2 * math.pi)).abs();
          pulseOpacity = 0.3 + 0.4 * (0.5 + 0.5 * math.sin(pulseProgress * 2 * math.pi)).abs();
        }

        final statusColor = _getStatusColor(widget.status);
        final tooltip = widget.tooltip ?? _getStatusText(widget.status);

        Widget indicator = Stack(
          alignment: Alignment.center,
          children: [
            // Pulse ring for online
            if (widget.status == PresenceStatus.online && widget.showPulse)
              Transform.scale(
                scale: pulseScale,
                child: Opacity(
                  opacity: pulseOpacity,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            // Main indicator dot
            Transform.scale(
              scale: scale,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: widget.status == PresenceStatus.invisible
                      ? palette.border
                      : statusColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: widget.borderWidth,
                  ),
                  boxShadow: widget.status == PresenceStatus.online
                      ? [
                          BoxShadow(
                            color: statusColor.withValues(alpha: 0.4),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            // Invisible overlay
            if (widget.status == PresenceStatus.invisible)
              Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: statusColor,
                      width: 1.5,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.visibility_off_rounded,
                      size: widget.size * 0.6,
                      color: statusColor,
                    ),
                  ),
                ),
              ),
          ],
        );

        if (widget.onTap != null) {
          indicator = InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(widget.size),
            child: Padding(
              padding: EdgeInsets.all(widget.size * 0.5),
              child: indicator,
            ),
          );
        }

        if (widget.tooltip != null) {
          indicator = Tooltip(
            message: tooltip,
            child: indicator,
          );
        }

        return indicator;
      },
    );
  }

  Color _getStatusColor(PresenceStatus status) {
    final palette = context.palette;
    switch (status) {
      case PresenceStatus.online:
        return palette.positive;
      case PresenceStatus.offline:
      case PresenceStatus.invisible:
        return palette.textDisabled;
      case PresenceStatus.busy:
        return palette.negative;
      case PresenceStatus.away:
        return palette.caution;
    }
  }

  String _getStatusText(PresenceStatus status) {
    switch (status) {
      case PresenceStatus.online:
        return 'Online';
      case PresenceStatus.offline:
        return 'Offline';
      case PresenceStatus.busy:
        return 'Busy';
      case PresenceStatus.away:
        return 'Away';
      case PresenceStatus.invisible:
        return 'Invisible';
    }
  }
}

/// Presence indicator with user avatar.
class PresenceAvatar extends StatelessWidget {
  const PresenceAvatar({
    super.key,
    required this.status,
    this.avatarUrl,
    this.userName,
    this.radius = 20,
    this.indicatorSize = 12,
    this.indicatorPosition = IndicatorPosition.bottomRight,
    this.onTap,
  });

  final PresenceStatus status;
  final String? avatarUrl;
  final String? userName;
  final double radius;
  final double indicatorSize;
  final IndicatorPosition indicatorPosition;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onTap,
          child: CircleAvatar(
            radius: radius,
            backgroundImage: avatarUrl != null
                ? CachedNetworkImageProvider(avatarUrl!)
                : null,
            backgroundColor: palette.brandSoft,
            child: avatarUrl == null
                ? Text(
                    userName?.isNotEmpty == true
                        ? userName![0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: palette.brand,
                      fontSize: radius * 0.7,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
        ),
        Positioned(
          bottom: indicatorPosition == IndicatorPosition.bottomRight ||
                  indicatorPosition == IndicatorPosition.bottomLeft
              ? -indicatorSize / 3
              : null,
          top: indicatorPosition == IndicatorPosition.topRight ||
                  indicatorPosition == IndicatorPosition.topLeft
              ? -indicatorSize / 3
              : null,
          right: indicatorPosition == IndicatorPosition.bottomRight ||
                  indicatorPosition == IndicatorPosition.topRight
              ? -indicatorSize / 3
              : null,
          left: indicatorPosition == IndicatorPosition.bottomLeft ||
                  indicatorPosition == IndicatorPosition.topLeft
              ? -indicatorSize / 3
              : null,
          child: AnimatedPresenceIndicator(
            status: status,
            size: indicatorSize,
            borderWidth: 2,
            borderColor: palette.surface,
            showPulse: true,
          ),
        ),
      ],
    );
  }
}

enum IndicatorPosition {
  topRight,
  topLeft,
  bottomRight,
  bottomLeft,
}

/// Presence indicator for chat list items.
class ChatPresenceIndicator extends StatelessWidget {
  const ChatPresenceIndicator({
    super.key,
    required this.status,
    this.lastSeen,
    this.showLastSeen = true,
    this.compact = false,
  });

  final PresenceStatus status;
  final DateTime? lastSeen;
  final bool showLastSeen;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fontSize = compact ? DesignTokens.fontMicro : DesignTokens.fontCaption;

    if (compact) {
      return AnimatedPresenceIndicator(
        status: status,
        size: 8,
        borderWidth: 1.5,
        showPulse: true,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedPresenceIndicator(
          status: status,
          size: 10,
          borderWidth: 2,
          showPulse: true,
        ),
        if (showLastSeen && status != PresenceStatus.online && lastSeen != null) ...[
          const SizedBox(width: 6),
          Text(
            _formatLastSeen(lastSeen!),
            style: TextStyle(
              color: palette.textMuted,
              fontSize: fontSize,
            ),
          ),
        ],
      ],
    );
  }

  String _formatLastSeen(DateTime lastSeen) {
    final now = DateTime.now();
    final difference = now.difference(lastSeen);

    if (difference.inMinutes < 1) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${lastSeen.day}/${lastSeen.month}/${lastSeen.year}';
    }
  }
}

/// Online users indicator for group chats and live rooms.
class OnlineUsersIndicator extends StatelessWidget {
  const OnlineUsersIndicator({
    super.key,
    required this.onlineCount,
    this.totalCount,
    this.maxAvatars = 5,
    this.avatarUrls = const [],
    this.avatarRadius = 14,
    this.onTap,
  });

  final int onlineCount;
  final int? totalCount;
  final int maxAvatars;
  final List<String> avatarUrls;
  final double avatarRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displayCount = onlineCount.clamp(0, maxAvatars);
    final remaining = onlineCount - displayCount;

    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Stacked avatars
          Stack(
            clipBehavior: Clip.none,
            children: List.generate(displayCount, (index) {
              final url = index < avatarUrls.length ? avatarUrls[index] : null;
              return Positioned(
                left: index * (avatarRadius * 1.5),
                child: CircleAvatar(
                  radius: avatarRadius,
                  backgroundImage: url != null ? CachedNetworkImageProvider(url) : null,
                  backgroundColor: palette.brandSoft,
                  child: url == null
                      ? Icon(
                          Icons.person_rounded,
                          size: avatarRadius * 0.7,
                          color: palette.brand,
                        )
                      : null,
                ),
              );
            }),
          ),
          // Remaining count badge
          if (remaining > 0)
            Padding(
              padding: EdgeInsets.only(left: displayCount * (avatarRadius * 1.5)),
              child: CircleAvatar(
                radius: avatarRadius,
                backgroundColor: palette.brand,
                child: Text(
                  '+$remaining',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: avatarRadius * 0.55,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          // Total count text
          if (totalCount != null && totalCount! > onlineCount) ...[
            const SizedBox(width: 8),
            Text(
              '$onlineCount of $totalCount online',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: DesignTokens.fontCaption,
              ),
            ),
          ] else ...[
            const SizedBox(width: 8),
            Text(
              '$onlineCount online',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: DesignTokens.fontCaption,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
