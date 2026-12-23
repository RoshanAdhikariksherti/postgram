import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/effects/reaction_burst.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Following Post Card - Reusable widget for displaying posts in the Following feed
/// This widget matches the design shown in the Following tab UI from the image
class FollowingPostCard extends StatelessWidget {
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String timestamp;
  final String caption;
  final String imageUrl;
  final String location;
  final String likeCount;
  final String commentCount;
  final String shareCount;
  final String saveCount;
  final bool isLiked;
  final bool isVerified;
  final List<FollowingComment> comments;
  final VoidCallback? onLikePressed;
  final VoidCallback? onDoubleTapLike;
  final VoidCallback? onCommentPressed;
  final VoidCallback? onSharePressed;
  final VoidCallback? onSavePressed;
  final VoidCallback? onMorePressed;
  final VoidCallback? onUserPressed;

  const FollowingPostCard({
    super.key,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    required this.timestamp,
    required this.caption,
    required this.imageUrl,
    required this.location,
    required this.likeCount,
    required this.commentCount,
    required this.shareCount,
    required this.saveCount,
    this.isLiked = false,
    this.isVerified = false,
    this.comments = const [],
    this.onLikePressed,
    this.onDoubleTapLike,
    this.onCommentPressed,
    this.onSharePressed,
    this.onSavePressed,
    this.onMorePressed,
    this.onUserPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
        border: Border.all(color: context.palette.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post header with user info
          Padding(
            padding: const EdgeInsets.all(DesignTokens.space4),
            child: Row(
              children: [
                // Avatar
                _buildAvatar(context, isDark),
                const SizedBox(width: DesignTokens.space3),
                // User info
                Expanded(child: _buildUserInfo(context, isDark, theme)),
                // More options
                _buildMoreButton(context, isDark),
              ],
            ),
          ),
          // Timestamp
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
            ),
            child: Text(
              '$timestamp • ',
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.palette.textMuted,
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.space2),
          // Caption
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
            ),
            child: Text(
              caption,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                color: context.palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.space3),
          // Post image with location overlay
          _buildPostImage(isDark, theme),
          // Action buttons and counts
          Padding(
            padding: const EdgeInsets.all(DesignTokens.space3),
            child: Row(
              children: [
                // Like button
                _buildActionButton(
                  context: context,
                  icon: isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_outline_rounded,
                  label: likeCount,
                  color: isLiked ? context.palette.brand : null,
                  onPressed: onLikePressed,
                  isDark: isDark,
                ),
                const SizedBox(width: DesignTokens.space2),
                // Comment button
                _buildActionButton(
                  context: context,
                  icon: Icons.chat_bubble_outline_rounded,
                  label: commentCount,
                  onPressed: onCommentPressed,
                  isDark: isDark,
                ),
                const SizedBox(width: DesignTokens.space2),
                // Share button
                _buildActionButton(
                  context: context,
                  icon: Icons.repeat_rounded,
                  label: shareCount,
                  onPressed: onSharePressed,
                  isDark: isDark,
                ),
                const SizedBox(width: DesignTokens.space2),
                // Save button
                _buildActionButton(
                  context: context,
                  icon: Icons.bookmark_outline_rounded,
                  label: saveCount,
                  onPressed: onSavePressed,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          // Comments section
          if (comments.isNotEmpty) ...[
            const Divider(height: 1, thickness: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: DesignTokens.space2,
              ),
              child: Column(
                children: comments
                    .map(
                      (comment) => _buildComment(
                        context: context,
                        isDark: isDark,
                        theme: theme,
                        comment: comment,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: onUserPressed,
      child: Container(
        padding: EdgeInsets.all(1),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [context.palette.brand, context.palette.link],
          ),
        ),
        child: CircleAvatar(
          radius: 20,
          backgroundImage: avatarUrl != null
              ? CachedNetworkImageProvider(avatarUrl!, maxWidth: 120, maxHeight: 120)
              : null,
          backgroundColor: context.palette.surface,
          child: avatarUrl == null
              ? Text(
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildUserInfo(BuildContext context, bool isDark, ThemeData theme) {
    return GestureDetector(
      onTap: onUserPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                displayName.trim().isNotEmpty ? displayName : username,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: context.palette.textPrimary,
                ),
              ),
              if (isVerified) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.verified_rounded,
                  size: 14,
                  color: context.palette.brand,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMoreButton(BuildContext context, bool isDark) {
    return IconButton(
      icon: Icon(
        Icons.more_vert_rounded,
        color: context.palette.textSecondary,
        size: 20,
      ),
      onPressed: onMorePressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );
  }

  Widget _buildPostImage(bool isDark, ThemeData theme) {
    return Stack(
      children: [
        GestureDetector(
          onDoubleTap: onDoubleTapLike,
          child: ReactionBurst(
            active: isLiked,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(DesignTokens.radiusLg),
              ),
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                width: double.infinity,
                height: 300,
                fit: BoxFit.cover,
                memCacheWidth: 1080,
                placeholder: (context, url) => Container(
                  height: 300,
                  color: context.palette.surface,
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF7C3AED),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  height: 300,
                  color: context.palette.surface,
                  child: const Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: Color(0xFF8C86A3),
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Location badge
        Positioned(
          bottom: DesignTokens.space3,
          right: DesignTokens.space3,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space3,
              vertical: DesignTokens.space2,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  location,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    Color? color,
    VoidCallback? onPressed,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Row(
        children: [
          Icon(icon, color: color ?? (context.palette.textSecondary), size: 20),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color ?? (context.palette.textSecondary),
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComment({
    required BuildContext context,
    required bool isDark,
    required ThemeData theme,
    required FollowingComment comment,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space2,
      ),
      child: Row(
        children: [
          // Comment avatar
          CircleAvatar(
            radius: 16,
            backgroundImage: comment.avatarUrl != null
                ? CachedNetworkImageProvider(
                    comment.avatarUrl!,
                    maxWidth: 96,
                    maxHeight: 96,
                  )
                : null,
            backgroundColor: context.palette.surface,
            child: comment.avatarUrl == null
                ? Text(
                    comment.displayName.isNotEmpty
                        ? comment.displayName[0].toUpperCase()
                        : 'U',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: DesignTokens.space3),
          // Comment content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text:
                            '${comment.displayName.trim().isNotEmpty ? comment.displayName : comment.username} ',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.palette.textPrimary,
                        ),
                      ),
                      TextSpan(
                        text: comment.text,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: context.palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                // Comment metadata
                Row(
                  children: [
                    Text(
                      '${comment.likes} likes • ',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.palette.textMuted,
                      ),
                    ),
                    Text(
                      comment.timestamp,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.palette.textMuted,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space2),
                    // Like button for comment
                    GestureDetector(
                      onTap: comment.onLikePressed,
                      child: Icon(
                        Icons.favorite_outline_rounded,
                        size: 14,
                        color: context.palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Comment model for FollowingPostCard
class FollowingComment {
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String text;
  final String likes;
  final String timestamp;
  final VoidCallback? onLikePressed;

  const FollowingComment({
    required this.username,
    required this.displayName,
    this.avatarUrl,
    required this.text,
    required this.likes,
    required this.timestamp,
    this.onLikePressed,
  });
}
