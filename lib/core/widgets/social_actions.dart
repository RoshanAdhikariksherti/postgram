import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Social action button row for posts (like, comment, repost, share, bookmark)
/// Uses OFFICIAL Postgram brand colors
class SocialActionBar extends StatelessWidget {
  final int likesCount;
  final int commentsCount;
  final int repostsCount;
  final int viewsCount;
  final bool isLiked;
  final bool isReposted;
  final bool isBookmarked;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onRepost;
  final VoidCallback? onShare;
  final VoidCallback? onBookmark;

  const SocialActionBar({
    super.key,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.repostsCount = 0,
    this.viewsCount = 0,
    this.isLiked = false,
    this.isReposted = false,
    this.isBookmarked = false,
    this.onLike,
    this.onComment,
    this.onRepost,
    this.onShare,
    this.onBookmark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SocialActionButton(
          icon:
              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: likesCount > 0 ? _formatCount(likesCount) : 'Like',
          color: isLiked ? context.palette.negative : null,
          onTap: onLike,
        ),
        SocialActionButton(
          icon: Icons.mode_comment_outlined,
          label: commentsCount > 0 ? _formatCount(commentsCount) : 'Comment',
          onTap: onComment,
        ),
        SocialActionButton(
          icon: isReposted ? Icons.repeat_rounded : Icons.repeat_outlined,
          label: repostsCount > 0 ? _formatCount(repostsCount) : 'Repost',
          color: isReposted ? context.palette.positive : null,
          onTap: onRepost,
        ),
        SocialActionButton(
          icon: Icons.bar_chart_rounded,
          label: viewsCount > 0 ? _formatCount(viewsCount) : 'View',
          onTap: onShare,
        ),
        SocialActionButton(
          icon: isBookmarked
              ? Icons.bookmark_rounded
              : Icons.bookmark_border_rounded,
          label: isBookmarked ? 'Saved' : 'Save',
          color: isBookmarked ? context.palette.brand : null,
          onTap: onBookmark,
        ),
      ],
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '$count';
  }
}

/// Individual social action button
class SocialActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback? onTap;

  const SocialActionButton({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final iconColor = color ?? cs.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space2,
          vertical: DesignTokens.space1 + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: iconColor),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 5),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: iconColor,
                  fontSize: DesignTokens.fontMicro,
                  fontWeight: color != null ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Follow button with different states
class FollowButton extends StatelessWidget {
  final String userId;
  final String? currentUserId;
  final bool isFollowing;
  final bool isPending;
  final bool isPrivate;
  final Function(bool) onFollowToggle;

  const FollowButton({
    super.key,
    required this.userId,
    this.currentUserId,
    this.isFollowing = false,
    this.isPending = false,
    this.isPrivate = false,
    required this.onFollowToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (userId == currentUserId) {
      return OutlinedButton(
        onPressed: null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
        ),
        child: const Text('Edit Profile'),
      );
    }

    if (isPending) {
      return OutlinedButton(
        onPressed: () => onFollowToggle(false),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
          side: BorderSide(color: cs.outline),
        ),
        child: Text(
          'Requested',
          style: theme.textTheme.labelMedium?.copyWith(
            color: cs.onSurface,
          ),
        ),
      );
    }

    if (isFollowing) {
      return OutlinedButton(
        onPressed: () => onFollowToggle(false),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
          side: BorderSide(color: cs.outline),
        ),
        child: Text(
          'Following',
          style: theme.textTheme.labelMedium?.copyWith(
            color: cs.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return FilledButton(
      onPressed: () => onFollowToggle(true),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
        backgroundColor: context.palette.brand,
        foregroundColor: context.palette.onBrand,
      ),
      child: Text(
        isPrivate ? 'Follow' : 'Follow',
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Message button for profiles
class MessageButton extends StatelessWidget {
  final String userId;
  final String? currentUserId;
  final VoidCallback onPressed;

  const MessageButton({
    super.key,
    required this.userId,
    this.currentUserId,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (userId == currentUserId) {
      return const SizedBox.shrink();
    }

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
        side: BorderSide(color: cs.outline),
      ),
      child: Icon(
        Icons.mail_outline_rounded,
        color: cs.primary,
        size: 18,
      ),
    );
  }
}

/// Like animation widget
class LikeAnimation extends StatefulWidget {
  final bool animate;
  final Widget child;

  const LikeAnimation({
    super.key,
    this.animate = false,
    required this.child,
  });

  @override
  State<LikeAnimation> createState() => _LikeAnimationState();
}

class _LikeAnimationState extends State<LikeAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    ));

    if (widget.animate) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(LikeAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !oldWidget.animate) {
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
    return ScaleTransition(
      scale: _scaleAnimation,
      child: widget.child,
    );
  }
}

/// Reaction picker popup
class ReactionPicker extends StatelessWidget {
  final Function(String) onReactionSelected;

  const ReactionPicker({
    super.key,
    required this.onReactionSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(DesignTokens.space2),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(color: context.palette.border),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ReactionButton(
            icon: Icons.favorite_rounded,
            label: 'Love',
            color: context.palette.negative,
            onTap: () => onReactionSelected('love'),
          ),
          _ReactionButton(
            icon: Icons.favorite_border_rounded,
            label: 'Like',
            color: context.palette.brand,
            onTap: () => onReactionSelected('like'),
          ),
          _ReactionButton(
            icon: Icons.sentiment_satisfied_rounded,
            label: 'Happy',
            color: context.palette.caution,
            onTap: () => onReactionSelected('happy'),
          ),
          _ReactionButton(
            icon: Icons.thumb_up_rounded,
            label: 'Thumbs Up',
            color: context.palette.info,
            onTap: () => onReactionSelected('thumbs_up'),
          ),
          _ReactionButton(
            icon: Icons.lightbulb_rounded,
            label: 'Insightful',
            color: context.palette.positive,
            onTap: () => onReactionSelected('insightful'),
          ),
        ],
      ),
    );
  }
}

class _ReactionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ReactionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Share button with multiple options
class ShareButton extends StatelessWidget {
  final VoidCallback onShare;
  final int shareCount;

  const ShareButton({
    super.key,
    required this.onShare,
    this.shareCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return SocialActionButton(
      icon: Icons.share_rounded,
      label: shareCount > 0 ? '$shareCount' : 'Share',
      onTap: onShare,
    );
  }
}
