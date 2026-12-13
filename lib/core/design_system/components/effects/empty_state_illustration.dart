import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/material.dart' as m;
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Empty state illustration with optional animation and action.
///
/// Provides consistent empty state visuals across the app.
/// Supports multiple illustration styles and custom actions.
class EmptyStateIllustration extends StatefulWidget {
  const EmptyStateIllustration({
    super.key,
    required this.type,
    this.title,
    this.message,
    this.actionLabel,
    this.onActionPressed,
    this.secondaryActionLabel,
    this.onSecondaryActionPressed,
    this.icon,
    this.iconSize = 80,
    this.illustrationSize = 200,
    this.animated = true,
    this.animationDuration = Motion.long,
    this.customIllustration,
  });

  /// Predefined empty state type.
  final EmptyStateType type;

  /// Optional title override.
  final String? title;

  /// Optional message override.
  final String? message;

  /// Primary action button label.
  final String? actionLabel;

  /// Primary action callback.
  final VoidCallback? onActionPressed;

  /// Secondary action button label.
  final String? secondaryActionLabel;

  /// Secondary action callback.
  final VoidCallback? onSecondaryActionPressed;

  /// Custom icon (overrides type default).
  final IconData? icon;

  /// Icon size.
  final double iconSize;

  /// Illustration size.
  final double illustrationSize;

  /// Whether to animate the illustration.
  final bool animated;

  /// Animation duration.
  final Duration animationDuration;

  /// Completely custom illustration widget.
  final Widget? customIllustration;

  @override
  State<EmptyStateIllustration> createState() => _EmptyStateIllustrationState();

  /// Show in a dialog.
  static Future<void> show(
    BuildContext context, {
    required EmptyStateType type,
    String? title,
    String? message,
    String? actionLabel,
    VoidCallback? onActionPressed,
  }) {
    return m.showDialog(
      context: context,
      builder: (context) => AlertDialog(
        content: EmptyStateIllustration(
          type: type,
          title: title,
          message: message,
          actionLabel: actionLabel,
          onActionPressed: () {
            Navigator.of(context).pop();
            onActionPressed?.call();
          },
        ),
      ),
    );
  }
}

class _EmptyStateIllustrationState extends State<EmptyStateIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  late final Animation<double> _scaleAnimation = Tween<double>(
    begin: 0.8,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  late final Animation<double> _fadeAnimation = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant EmptyStateIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.animationDuration;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.animated && !Motion.reduced(context)) {
      if (!_controller.isAnimating && _controller.value < 1) {
        _controller.forward();
      }
    } else {
      _controller.stop();
      _controller.value = 1;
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
    final config = _getConfig(widget.type);

    final title = widget.title ?? config.title;
    final message = widget.message ?? config.message;
    final icon = widget.icon ?? config.icon;
    final defaultActionLabel =
        _nonEmpty(widget.actionLabel) ?? config.actionLabel;
    final defaultAction = widget.onActionPressed;
    final secondaryActionLabel = _nonEmpty(widget.secondaryActionLabel);

    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: constraints.hasBoundedWidth
              ? math.min(420, constraints.maxWidth)
              : 420,
        ),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Illustration
                    if (widget.customIllustration != null)
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 320,
                          maxHeight: 320,
                        ),
                        child: widget.customIllustration!,
                      )
                    else
                      _buildIllustration(icon, palette),

                    const SizedBox(height: 24),

                    // Title
                    if (title != null)
                      Text(
                        title,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: DesignTokens.fontTitle,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),

                    const SizedBox(height: 8),

                    // Message
                    if (message != null)
                      Text(
                        message,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: DesignTokens.fontBody,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),

                    const SizedBox(height: 24),

                    // Actions
                    if (defaultActionLabel != null ||
                        secondaryActionLabel != null)
                      Column(
                        children: [
                          if (defaultActionLabel != null &&
                              defaultAction != null)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: defaultAction,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      DesignTokens.radiusFull,
                                    ),
                                  ),
                                ),
                                child: Text(defaultActionLabel),
                              ),
                            ),
                          if (secondaryActionLabel != null &&
                              widget.onSecondaryActionPressed != null) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: widget.onSecondaryActionPressed,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      DesignTokens.radiusFull,
                                    ),
                                  ),
                                ),
                                child: Text(secondaryActionLabel),
                              ),
                            ),
                          ],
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

  Widget _buildIllustration(IconData icon, Palette palette) {
    final illustrationSize = _safeDimension(widget.illustrationSize, 200, 320);
    final iconSize = _safeDimension(widget.iconSize, 80, illustrationSize);
    if (widget.animated && !Motion.reduced(context)) {
      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Transform.scale(
            scale: 0.9 + 0.1 * _controller.value,
            child: Container(
              width: illustrationSize,
              height: illustrationSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    palette.brandSoft,
                    palette.brandSoft.withValues(alpha: 0.5),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Icon(icon, size: iconSize, color: palette.brand),
            ),
          );
        },
      );
    }

    return Container(
      width: illustrationSize,
      height: illustrationSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [palette.brandSoft, palette.brandSoft.withValues(alpha: 0.5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(icon, size: iconSize, color: palette.brand),
    );
  }

  String? _nonEmpty(String? value) =>
      value == null || value.trim().isEmpty ? null : value;

  double _safeDimension(double value, double fallback, double maximum) =>
      value.isFinite ? value.clamp(0.0, maximum).toDouble() : fallback;

  _EmptyStateConfig _getConfig(EmptyStateType type) {
    switch (type) {
      case EmptyStateType.noPosts:
        return _EmptyStateConfig(
          title: 'No posts yet',
          message: 'Be the first to share something amazing!',
          icon: Icons.post_add_rounded,
          actionLabel: 'Create post',
        );
      case EmptyStateType.noFeed:
        return _EmptyStateConfig(
          title: 'Your feed is empty',
          message: 'Follow some people to see their posts here.',
          icon: Icons.rss_feed_rounded,
          actionLabel: 'Find people',
        );
      case EmptyStateType.noSearchResults:
        return _EmptyStateConfig(
          title: 'No results found',
          message: 'Try searching with different keywords.',
          icon: Icons.search_off_rounded,
        );
      case EmptyStateType.noNotifications:
        return _EmptyStateConfig(
          title: 'No notifications',
          message: 'You\'re all caught up!',
          icon: Icons.notifications_none_rounded,
        );
      case EmptyStateType.noMessages:
        return _EmptyStateConfig(
          title: 'No messages yet',
          message: 'Start a conversation with someone.',
          icon: Icons.chat_bubble_outline_rounded,
          actionLabel: 'New message',
        );
      case EmptyStateType.noFollowers:
        return _EmptyStateConfig(
          title: 'No followers yet',
          message: 'Share your profile to grow your audience.',
          icon: Icons.people_outline_rounded,
        );
      case EmptyStateType.noFollowing:
        return _EmptyStateConfig(
          title: 'You\'re not following anyone',
          message: 'Follow people to see their posts in your feed.',
          icon: Icons.person_add_outlined,
          actionLabel: 'Find people',
        );
      case EmptyStateType.noBookmarks:
        return _EmptyStateConfig(
          title: 'No saved posts',
          message: 'Bookmark posts to find them here later.',
          icon: Icons.bookmark_outline_rounded,
        );
      case EmptyStateType.noDrafts:
        return _EmptyStateConfig(
          title: 'No drafts',
          message: 'Your saved drafts will appear here.',
          icon: Icons.drafts_outlined,
        );
      case EmptyStateType.noLiveStreams:
        return _EmptyStateConfig(
          title: 'No live streams',
          message: 'Check back later for live content.',
          icon: Icons.videocam_off_rounded,
        );
      case EmptyStateType.noCommunities:
        return _EmptyStateConfig(
          title: 'No communities yet',
          message: 'Join or create a community to get started.',
          icon: Icons.groups_outlined,
          actionLabel: 'Create community',
        );
      case EmptyStateType.noGroups:
        return _EmptyStateConfig(
          title: 'No groups yet',
          message: 'Create a group to chat with friends.',
          icon: Icons.group_outlined,
          actionLabel: 'Create group',
        );
      case EmptyStateType.noChannels:
        return _EmptyStateConfig(
          title: 'No channels',
          message: 'Create a channel to broadcast to followers.',
          icon: Icons.live_tv_outlined,
          actionLabel: 'Create channel',
        );
      case EmptyStateType.noPolls:
        return _EmptyStateConfig(
          title: 'No polls',
          message: 'Create a poll to engage your audience.',
          icon: Icons.poll_outlined,
          actionLabel: 'Create poll',
        );
      case EmptyStateType.noReels:
        return _EmptyStateConfig(
          title: 'No reels yet',
          message: 'Create your first reel to share with the world.',
          icon: Icons.video_library_outlined,
          actionLabel: 'Create reel',
        );
      case EmptyStateType.noStories:
        return _EmptyStateConfig(
          title: 'No stories',
          message: 'Share a story to let friends know what you\'re up to.',
          icon: Icons.add_circle_outline_rounded,
          actionLabel: 'Create story',
        );
      case EmptyStateType.noCalls:
        return _EmptyStateConfig(
          title: 'No call history',
          message: 'Your voice and video calls will appear here.',
          icon: Icons.call_outlined,
        );
      case EmptyStateType.noContacts:
        return _EmptyStateConfig(
          title: 'No contacts',
          message: 'Sync contacts to find friends on Postgram.',
          icon: Icons.contacts_outlined,
          actionLabel: 'Sync contacts',
        );
      case EmptyStateType.offline:
        return _EmptyStateConfig(
          title: 'You\'re offline',
          message: 'Check your connection and try again.',
          icon: Icons.wifi_off_rounded,
          actionLabel: 'Retry',
        );
      case EmptyStateType.error:
        return _EmptyStateConfig(
          title: 'Something went wrong',
          message: 'Please try again or contact support.',
          icon: Icons.error_outline_rounded,
          actionLabel: 'Retry',
        );
      case EmptyStateType.permissionDenied:
        return _EmptyStateConfig(
          title: 'Permission required',
          message: 'Enable permissions in settings to use this feature.',
          icon: Icons.lock_outline_rounded,
          actionLabel: 'Open settings',
        );
      case EmptyStateType.emptyState:
        return _EmptyStateConfig(
          title: 'Nothing here',
          message: 'There\'s no content to show right now.',
          icon: Icons.inbox_outlined,
        );
    }
  }
}

class _EmptyStateConfig {
  const _EmptyStateConfig({
    this.title,
    this.message,
    required this.icon,
    this.actionLabel,
  });

  final String? title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
}

enum EmptyStateType {
  noPosts,
  noFeed,
  noSearchResults,
  noNotifications,
  noMessages,
  noFollowers,
  noFollowing,
  noBookmarks,
  noDrafts,
  noLiveStreams,
  noCommunities,
  noGroups,
  noChannels,
  noPolls,
  noReels,
  noStories,
  noCalls,
  noContacts,
  offline,
  error,
  permissionDenied,
  emptyState,
}

/// Compact empty state for inline use.
class CompactEmptyState extends StatelessWidget {
  const CompactEmptyState({
    super.key,
    required this.type,
    this.title,
    this.message,
    this.onActionPressed,
    this.actionLabel,
  });

  final EmptyStateType type;
  final String? title;
  final String? message;
  final VoidCallback? onActionPressed;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final config = _getConfig(type);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.brandSoft,
            ),
            child: Icon(config.icon, size: 28, color: palette.brand),
          ),
          const SizedBox(height: 16),
          if (title != null || config.title != null)
            Text(
              title ?? config.title!,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: DesignTokens.fontHeading,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          if (message != null || config.message != null) ...[
            const SizedBox(height: 8),
            Text(
              message ?? config.message!,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: DesignTokens.fontBody,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (actionLabel != null || config.actionLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onActionPressed,
              child: Text(actionLabel ?? config.actionLabel!),
            ),
          ],
        ],
      ),
    );
  }

  _EmptyStateConfig _getConfig(EmptyStateType type) {
    // Same as above, abbreviated
    switch (type) {
      case EmptyStateType.noPosts:
        return _EmptyStateConfig(
          title: 'No posts',
          message: 'Create your first post!',
          icon: Icons.post_add_rounded,
          actionLabel: 'Create post',
        );
      // ... abbreviated for brevity
      default:
        return _EmptyStateConfig(
          title: 'Empty',
          message: 'No content available',
          icon: Icons.inbox_outlined,
        );
    }
  }
}

/// Error state widget with retry functionality.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Something went wrong',
    this.message = 'Please try again later.',
    this.icon = Icons.error_outline_rounded,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.illustrationSize = 120,
  });

  final String title;
  final String message;
  final IconData icon;
  final VoidCallback? onRetry;
  final String retryLabel;
  final double illustrationSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final safeIllustrationSize = illustrationSize.isFinite
        ? illustrationSize.clamp(0.0, 320.0).toDouble()
        : 120.0;

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: math.min(safeIllustrationSize, constraints.maxWidth),
            height: safeIllustrationSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.negativeSoft,
            ),
            child: Icon(
              icon,
              size: safeIllustrationSize * 0.5,
              color: palette.negative,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: DesignTokens.fontTitle,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: DesignTokens.fontBody,
            ),
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(retryLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.negative,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading state with customizable animation.
class LoadingState extends StatefulWidget {
  const LoadingState({
    super.key,
    this.message = 'Loading...',
    this.icon,
    this.iconSize = 48,
    this.showProgress = false,
    this.progress,
    this.animationDuration = const Duration(seconds: 2),
  });

  final String message;
  final IconData? icon;
  final double iconSize;
  final bool showProgress;
  final double? progress;
  final Duration animationDuration;

  @override
  State<LoadingState> createState() => _LoadingStateState();
}

class _LoadingStateState extends State<LoadingState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  );

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LoadingState oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.animationDuration;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (Motion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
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
    final iconSize = widget.iconSize.isFinite
        ? widget.iconSize.clamp(0.0, 200.0).toDouble()
        : 48.0;
    final progress = widget.progress;
    final safeProgress = progress != null && progress.isFinite
        ? progress.clamp(0.0, 1.0).toDouble()
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Transform.rotate(
              angle: Motion.reduced(context)
                  ? 0
                  : _controller.value * 2 * 3.14159,
              child: Container(
                width: iconSize * 2,
                height: iconSize * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [palette.brand, palette.brandSoft],
                  ),
                ),
                child: Icon(
                  widget.icon ?? Icons.hourglass_empty_rounded,
                  size: iconSize,
                  color: Colors.white,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          widget.message,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: DesignTokens.fontBody,
          ),
          textAlign: TextAlign.center,
        ),
        if (widget.showProgress && safeProgress != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: LinearProgressIndicator(
                value: safeProgress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${(safeProgress * 100).round()}%',
            style: TextStyle(
              color: palette.textMuted,
              fontSize: DesignTokens.fontCaption,
            ),
          ),
        ],
      ],
    );
  }
}
