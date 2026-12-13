import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/spacing.dart';
import 'package:postgram/core/effects/reaction_burst.dart';

import '../models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// POST CARD
/// ============================================================================
///
/// A card displaying a post in the feed.
/// Used in Home screen and other feed views.
///
/// ============================================================================

class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onDoubleTapLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onRepost;
  final VoidCallback? onSave;
  final VoidCallback? onMorePressed;
  final VoidCallback? onUserTap;
  final bool showActions;

  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
    this.onDoubleTapLike,
    this.onComment,
    this.onShare,
    this.onRepost,
    this.onSave,
    this.onMorePressed,
    this.onUserTap,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      color: isDark ? context.palette.background : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PostgramSpacing.medium),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PostgramSpacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Post header with user info
            _buildPostHeader(context),

            // Post caption
            if (post.caption.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.medium,
                  vertical: PostgramSpacing.small,
                ),
                child: Text(
                  post.caption,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                    height: 1.4,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],

            // Post hashtags
            if (post.hashtags?.isNotEmpty ?? false) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PostgramSpacing.medium,
                ),
                child: Wrap(
                  spacing: PostgramSpacing.small,
                  children: post.hashtags!
                      .map(
                        (hashtag) => Text(
                          '#$hashtag',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.palette.brand,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: PostgramSpacing.small),
            ],

            // Post image
            if (post.imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(PostgramSpacing.medium),
                child: GestureDetector(
                  onDoubleTap: onDoubleTapLike,
                  child: ReactionBurst(
                    active: post.isLiked,
                    child: CachedNetworkImage(
                      imageUrl: post.imageUrl!,
                      width: double.infinity,
                      height: 300,
                      fit: BoxFit.cover,
                      memCacheWidth: 1080,
                      placeholder: (context, url) => Container(
                        height: 300,
                        color: context.palette.background,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: context.palette.brand,
                          ),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        height: 300,
                        color: context.palette.background,
                        child: Center(
                          child: Icon(
                            Icons.image_not_supported_outlined,
                            size: 48,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: PostgramSpacing.medium),
            ],

            // Engagement stats and actions
            _buildEngagementSection(context),

            // Divider
            if (showActions) Divider(color: theme.dividerColor, height: 1),

            // Action buttons
            if (showActions) _buildActionButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPostHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(PostgramSpacing.medium),
      child: Row(
        children: [
          // User avatar
          GestureDetector(
            onTap: onUserTap,
            child: CircleAvatar(
              radius: 20,
              backgroundImage: post.userAvatar != null
                  ? NetworkImage(post.userAvatar!)
                  : null,
              child: post.userAvatar == null
                  ? Text(
                      post.username.isNotEmpty
                          ? post.username[0].toUpperCase()
                          : 'U',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: PostgramSpacing.small),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onUserTap,
                  child: Text(
                    post.displayNameOrUsername,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  post.formattedTimeAgo,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),

          // More button
          if (onMorePressed != null)
            IconButton(
              icon: Icon(
                Icons.more_vert,
                color: theme.colorScheme.onSurface,
                size: 20,
              ),
              onPressed: onMorePressed,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }

  Widget _buildEngagementSection(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PostgramSpacing.medium),
      child: Row(
        children: [
          // Likes
          Text(
            '${post.likeCount.formatCount()} likes',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: PostgramSpacing.medium),

          // Comments
          Text(
            '${post.commentCount.formatCount()} comments',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: PostgramSpacing.medium),

          // Shares
          Text(
            '${post.shareCount.formatCount()} shares',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.small,
        vertical: PostgramSpacing.small,
      ),
      child: Row(
        children: [
          // Like button
          Expanded(
            child: _buildActionButton(
              context: context,
              icon: post.isLiked ? Icons.favorite : Icons.favorite_outline,
              label: 'Like',
              count: post.likeCount,
              isActive: post.isLiked,
              onTap: onLike,
              color: PostgramColors.heart,
            ),
          ),

          // Comment button
          Expanded(
            child: _buildActionButton(
              context: context,
              icon: Icons.comment_outlined,
              label: 'Comment',
              count: post.commentCount,
              onTap: onComment,
            ),
          ),

          // Repost button
          Expanded(
            child: _buildActionButton(
              context: context,
              icon: Icons.repeat_rounded,
              label: 'Repost',
              count: post.shareCount,
              isActive: false,
              onTap: onRepost,
              color: context.palette.brand,
            ),
          ),

          // Share button
          Expanded(
            child: _buildActionButton(
              context: context,
              icon: Icons.share_outlined,
              label: 'Share',
              count: post.shareCount,
              onTap: onShare,
            ),
          ),

          // Save button
          Expanded(
            child: _buildActionButton(
              context: context,
              icon: post.isSaved ? Icons.bookmark : Icons.bookmark_outline,
              label: 'Save',
              isActive: post.isSaved,
              onTap: onSave,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    int? count,
    bool isActive = false,
    Color? color,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: PostgramSpacing.small),
        child: Column(
          children: [
            Icon(
              icon,
              color: isActive
                  ? color ?? context.palette.brand
                  : theme.colorScheme.onSurface,
              size: 22,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================================
/// POST CARD COMPACT
/// ============================================================================
///
/// A compact version of the post card for grid views.
///
/// ============================================================================

class PostCardCompact extends StatelessWidget {
  final Post post;
  final VoidCallback? onTap;
  final VoidCallback? onLike;

  const PostCardCompact({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? context.palette.background : Colors.white,
          borderRadius: BorderRadius.circular(PostgramSpacing.medium),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            if (post.imageUrl != null)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(PostgramSpacing.medium),
                ),
                child: Image.network(
                  post.imageUrl!,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      height: 200,
                      color: context.palette.background,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                              : null,
                          color: context.palette.brand,
                        ),
                      ),
                    );
                  },
                ),
              ),

            // Info
            Padding(
              padding: const EdgeInsets.all(PostgramSpacing.small),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.favorite_outline,
                        size: 14,
                        color: theme.colorScheme.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        post.likeCount.formatCount(),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(width: PostgramSpacing.small),
                      Icon(
                        Icons.comment_outlined,
                        size: 14,
                        color: theme.colorScheme.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        post.commentCount.formatCount(),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    post.caption,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Extension to format numbers with suffixes (K, M, B)
extension on int {
  String formatCount() {
    if (this >= 1000000000) {
      return '${(this / 1000000000).toStringAsFixed(1)}B';
    } else if (this >= 1000000) {
      return '${(this / 1000000).toStringAsFixed(1)}M';
    } else if (this >= 1000) {
      return '${(this / 1000).toStringAsFixed(1)}K';
    }
    return toString();
  }
}
