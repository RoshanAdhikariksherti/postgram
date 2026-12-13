import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/effects/reaction_burst.dart';
import 'package:postgram/features/polls/widgets/post_poll_preview.dart';
import 'package:postgram/features/posts/widgets/post_text.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';

/// Feed post card matching the Postgram home timeline design.
class FeedPostCard extends StatefulWidget {
  const FeedPostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
    this.onDoubleTapLike,
    this.onComment,
    this.onShare,
    this.onSave,
    this.onRepost,
    this.onRepostsTap,
    this.onMorePressed,
    this.onUserTap,
    this.isRecommended = false,
  });

  final FeedPost post;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onDoubleTapLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onSave;
  final VoidCallback? onRepost;
  final VoidCallback? onRepostsTap;
  final VoidCallback? onMorePressed;
  final VoidCallback? onUserTap;

  /// Shows the "Recommended for you" badge for posts from unfollowed authors.
  final bool isRecommended;

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  bool _actionsEmphasized = false;

  FeedPost get post => widget.post;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onLike => widget.onLike;
  VoidCallback? get onDoubleTapLike => widget.onDoubleTapLike;
  VoidCallback? get onComment => widget.onComment;
  VoidCallback? get onShare => widget.onShare;
  VoidCallback? get onSave => widget.onSave;
  VoidCallback? get onRepost => widget.onRepost;
  VoidCallback? get onRepostsTap => widget.onRepostsTap;
  VoidCallback? get onMorePressed => widget.onMorePressed;
  VoidCallback? get onUserTap => widget.onUserTap;
  bool get isRecommended => widget.isRecommended;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      onLongPressStart: (_) => setState(() => _actionsEmphasized = true),
      onLongPressEnd: (_) => setState(() => _actionsEmphasized = false),
      onLongPressCancel: () => setState(() => _actionsEmphasized = false),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.035),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(context),
            if (post.caption.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              PostText(
                post.caption,
                maxLines: 5,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.48,
                  color: colors.onSurface,
                ),
              ),
            ],
            if (post.pollId?.isNotEmpty ?? false) ...[
              const SizedBox(height: 12),
              PostPollPreview(pollId: post.pollId!),
            ],
            if (_hasMedia) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: LayoutBuilder(
                  builder: (context, constraints) => AspectRatio(
                    aspectRatio: constraints.maxWidth < 600 ? 4 / 5 : 1.2,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          onDoubleTap: onDoubleTapLike,
                          child: ReactionBurst(
                            active: post.isLiked,
                            child: _media(context),
                          ),
                        ),
                        if ((post.carouselUrls?.length ?? 0) > 1)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.inverseSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '1/${post.carouselUrls!.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onInverseSurface,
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
            const SizedBox(height: 10),
            _actions(context),
          ],
        ),
      ),
    );
  }

  bool get _hasMedia =>
      post.mediaType != PostMediaType.text &&
      ((post.imageUrl?.isNotEmpty ?? false) ||
          (post.carouselUrls?.isNotEmpty ?? false) ||
          (post.videoThumbnail?.isNotEmpty ?? false) ||
          post.hasVideo);

  String? get _mediaUrl {
    if (post.imageUrl?.isNotEmpty ?? false) return post.imageUrl;
    if (post.carouselUrls?.isNotEmpty ?? false) return post.carouselUrls!.first;
    if (post.videoThumbnail?.isNotEmpty ?? false) return post.videoThumbnail;
    return null;
  }

  Widget _media(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = _mediaUrl;
    if (url == null) {
      if (post.hasVideo) {
        return Container(
          color: colors.surfaceContainerHighest,
          alignment: Alignment.center,
          child: const CircleAvatar(
            radius: 24,
            backgroundColor: Color(0x73000000),
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
        );
      }
      return Container(
        color: colors.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: colors.onSurfaceVariant,
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (_, __) =>
              Container(color: colors.surfaceContainerHighest),
          errorWidget: (_, __, ___) => Container(
            color: colors.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(
              Icons.broken_image_outlined,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        if (post.mediaType == PostMediaType.video)
          const Center(
            child: CircleAvatar(
              radius: 24,
              backgroundColor: Color(0x73000000),
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
        if (post.mediaType == PostMediaType.carousel &&
            (post.carouselUrls?.length ?? 0) > 1)
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x99000000),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '1/${post.carouselUrls!.length}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onUserTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primaryContainer,
            ),
            clipBehavior: Clip.antiAlias,
            child: post.userAvatar?.isNotEmpty == true
                ? CachedNetworkImage(
                    imageUrl: post.userAvatar!,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => _initialAvatar(context),
                    errorWidget: (_, __, ___) => _initialAvatar(context),
                  )
                : _initialAvatar(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      post.displayNameOrUsername,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (post.isVerified) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.verified,
                      size: 15,
                      color: context.palette.brand,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                post.location?.isNotEmpty == true
                    ? '${_relativeTime(post.createdAt)} · ${post.location}'
                    : _relativeTime(post.createdAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (isRecommended) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome,
                  size: 12,
                  color: context.palette.brand,
                ),
                const SizedBox(width: 4),
                Text(
                  'Recommended for you',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
        IconButton(
          onPressed: onMorePressed,
          icon: Icon(
            Icons.more_horiz_rounded,
            size: 20,
            color: colors.onSurfaceVariant,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _initialAvatar(BuildContext context) => Center(
    child: Text(
      post.displayNameOrUsername.isNotEmpty
          ? post.displayNameOrUsername[0].toUpperCase()
          : 'P',
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: context.palette.brand,
      ),
    ),
  );

  Widget _actions(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Counts stay compact; the action names appear only in tooltips.
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Row(
            children: [
              _stat(
                icon: Icons.favorite_border_rounded,
                label: 'Likes',
                count: post.likeCount,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 14),
              _stat(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Comments',
                count: post.commentCount,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 14),
              _stat(
                icon: Icons.repeat_rounded,
                label: 'Reposts',
                count: post.shareCount,
                color: colors.onSurfaceVariant,
                onTap: onRepostsTap,
              ),
              const Spacer(),
            ],
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ReactionBurst(
                active: post.isLiked,
                child: _iconAction(
                  icon: post.isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  label: post.isLiked ? 'Unlike' : 'Like',
                  color: post.isLiked
                      ? const Color(0xFFE53935)
                      : colors.onSurfaceVariant,
                  onTap: onLike,
                  stagger: 0,
                ),
              ),
              _iconAction(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Comment',
                color: colors.onSurfaceVariant,
                onTap: onComment,
                stagger: 1,
              ),
              _iconAction(
                icon: Icons.repeat_rounded,
                label: post.isReposted ? 'Undo repost' : 'Repost',
                color: post.isReposted
                    ? colors.primary
                    : colors.onSurfaceVariant,
                onTap: onRepost,
                stagger: 2,
              ),
              _iconAction(
                icon: post.isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: post.isSaved ? 'Remove bookmark' : 'Bookmark',
                color: post.isSaved
                    ? const Color(0xFFFFC107)
                    : colors.onSurfaceVariant,
                onTap: onSave,
                stagger: 3,
              ),
              _iconAction(
                icon: Icons.ios_share_rounded,
                label: 'Share',
                color: colors.onSurfaceVariant,
                onTap: onShare,
                stagger: 4,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _iconAction({
    required IconData icon,
    required String label,
    required Color color,
    required int stagger,
    VoidCallback? onTap,
  }) {
    return AnimatedScale(
      scale: _actionsEmphasized ? 1.18 : 1,
      duration: Duration(milliseconds: 150 + (stagger * 35)),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        decoration: BoxDecoration(
          color: _actionsEmphasized
              ? color.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: animation,
              child: RotationTransition(
                turns: Tween<double>(begin: -0.06, end: 0).animate(animation),
                child: child,
              ),
            ),
            child: Icon(
              icon,
              key: ValueKey(icon.codePoint),
              size: 21,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                _compact(count),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _compact(int value) {
    if (value >= 1000000) {
      final v = value / 1000000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}M';
    }
    if (value >= 1000) {
      final v = value / 1000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}K';
    }
    return '$value';
  }

  static String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
    return '${(diff.inDays / 365).floor()}y ago';
  }
}
