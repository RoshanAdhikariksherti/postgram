import 'package:flutter/material.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';


/// ============================================================================
/// POST MENU BOTTOM SHEET
/// ============================================================================
///
/// A bottom sheet showing options for a post.
/// Matches the design from the image: Save, Unfollow, Snooze, Report, Mute.
///
/// ============================================================================

class PostMenuBottomSheet extends StatelessWidget {
  final String postId;
  final String authorUsername;
  final String authorDisplayName;
  final bool isSaved;
  final bool isFollowing;
  final bool isOwnPost;
  final VoidCallback? onSavePressed;
  final VoidCallback? onUnfollowPressed;
  final VoidCallback? onSnoozePressed;
  final VoidCallback? onReportPressed;
  final VoidCallback? onMutePressed;
  final VoidCallback? onDeletePressed;
  final VoidCallback? onPinPressed;
  final VoidCallback? onCopyLinkPressed;
  final VoidCallback? onNotInterestedPressed;
  final VoidCallback? onHidePressed;
  final VoidCallback? onClose;

  const PostMenuBottomSheet({
    super.key,
    required this.postId,
    required this.authorUsername,
    this.authorDisplayName = '',
    this.isSaved = false,
    this.isFollowing = true,
    this.isOwnPost = false,
    this.onSavePressed,
    this.onUnfollowPressed,
    this.onSnoozePressed,
    this.onReportPressed,
    this.onMutePressed,
    this.onDeletePressed,
    this.onPinPressed,
    this.onCopyLinkPressed,
    this.onNotInterestedPressed,
    this.onHidePressed,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.card : Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PostgramSpacing.xLarge),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.only(
              top: PostgramSpacing.medium,
              bottom: PostgramSpacing.medium,
            ),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.medium,
              vertical: PostgramSpacing.small,
            ),
            child: Text(
              'Post menu',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),

          // Menu items
          _buildMenuItem(
            context: context,
            icon: Icons.bookmark_outline_rounded,
            label: isSaved ? 'Unsave post' : 'Save post',
            onTap: onSavePressed,
          ),

          if (!isOwnPost && isFollowing)
            _buildMenuItem(
              context: context,
              icon: Icons.person_off_outlined,
              label:
                  'Unfollow ${authorDisplayName.isNotEmpty ? authorDisplayName : authorUsername}',
              onTap: onUnfollowPressed,
            ),

          if (!isOwnPost)
            _buildMenuItem(
              context: context,
              icon: Icons.notifications_off_outlined,
              label: 'Snooze for 30 days',
              onTap: onSnoozePressed,
            ),

          if (!isOwnPost)
            _buildMenuItem(
              context: context,
              icon: Icons.thumb_down_off_alt_rounded,
              label: 'Not interested',
              onTap: onNotInterestedPressed,
            ),

          if (!isOwnPost)
            _buildMenuItem(
              context: context,
              icon: Icons.visibility_off_outlined,
              label: 'Hide post',
              onTap: onHidePressed,
            ),

          // Actions the author of the post can perform.
          if (isOwnPost) ...[
            _buildMenuItem(
              context: context,
              icon: Icons.push_pin_outlined,
              label: 'Pin post',
              onTap: onPinPressed,
            ),
            _buildMenuItem(
              context: context,
              icon: Icons.link_rounded,
              label: 'Copy link',
              onTap: onCopyLinkPressed,
            ),
          ],

          // Divider
          Divider(
            color: theme.dividerColor,
            height: 1,
          ),

          // Danger zone
          _buildMenuItem(
            context: context,
            icon: Icons.report_gmailerrorred_rounded,
            label: 'Report post',
            onTap: onReportPressed,
            isDestructive: true,
          ),

          if (!isOwnPost)
            _buildMenuItem(
              context: context,
              icon: Icons.volume_off_outlined,
              label:
                  'Mute ${authorDisplayName.isNotEmpty ? authorDisplayName : authorUsername}',
              onTap: onMutePressed,
              isDestructive: true,
            ),

          if (isOwnPost)
            _buildMenuItem(
              context: context,
              icon: Icons.delete_outline_rounded,
              label: 'Delete post',
              onTap: onDeletePressed,
              isDestructive: true,
            ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool isDestructive = false,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap != null
          ? () {
              if (onClose != null) onClose!();
              onTap();
            }
          : null,
      highlightColor: theme.highlightColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.medium,
          vertical: PostgramSpacing.medium,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive
                  ? context.palette.negative
                  : theme.colorScheme.onSurface,
              size: 22,
            ),
            const SizedBox(width: PostgramSpacing.medium),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDestructive
                    ? context.palette.negative
                    : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Show the bottom sheet
  static Future<void> show(
    BuildContext context, {
    required String postId,
    required String authorUsername,
    String authorDisplayName = '',
    bool isSaved = false,
    bool isFollowing = true,
    bool isOwnPost = false,
    VoidCallback? onSavePressed,
    VoidCallback? onUnfollowPressed,
    VoidCallback? onSnoozePressed,
    VoidCallback? onReportPressed,
    VoidCallback? onMutePressed,
    VoidCallback? onDeletePressed,
    VoidCallback? onPinPressed,
    VoidCallback? onCopyLinkPressed,
    VoidCallback? onNotInterestedPressed,
    VoidCallback? onHidePressed,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => PostMenuBottomSheet(
        postId: postId,
        authorUsername: authorUsername,
        authorDisplayName: authorDisplayName,
        isSaved: isSaved,
        isFollowing: isFollowing,
        isOwnPost: isOwnPost,
        onSavePressed: onSavePressed,
        onUnfollowPressed: onUnfollowPressed,
        onSnoozePressed: onSnoozePressed,
        onReportPressed: onReportPressed,
        onMutePressed: onMutePressed,
        onDeletePressed: onDeletePressed,
        onPinPressed: onPinPressed,
        onCopyLinkPressed: onCopyLinkPressed,
        onNotInterestedPressed: onNotInterestedPressed,
        onHidePressed: onHidePressed,
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }
}

/// ============================================================================
/// COMMENT MENU BOTTOM SHEET
/// ============================================================================
///
/// A bottom sheet showing options for a comment.
///
/// ============================================================================

class CommentMenuBottomSheet extends StatelessWidget {
  final String commentId;
  final String authorUsername;
  final String authorDisplayName;
  final bool isLiked;
  final bool isAuthor;
  final VoidCallback? onLikePressed;
  final VoidCallback? onReplyPressed;
  final VoidCallback? onCopyPressed;
  final VoidCallback? onReportPressed;
  final VoidCallback? onDeletePressed;
  final VoidCallback? onClose;

  const CommentMenuBottomSheet({
    super.key,
    required this.commentId,
    required this.authorUsername,
    this.authorDisplayName = '',
    this.isLiked = false,
    this.isAuthor = false,
    this.onLikePressed,
    this.onReplyPressed,
    this.onCopyPressed,
    this.onReportPressed,
    this.onDeletePressed,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.card : Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(PostgramSpacing.xLarge),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.only(
              top: PostgramSpacing.medium,
              bottom: PostgramSpacing.medium,
            ),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PostgramSpacing.medium,
              vertical: PostgramSpacing.small,
            ),
            child: Text(
              'Comment menu',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),

          // Menu items
          _buildMenuItem(
            context: context,
            icon: Icons.favorite_outline_rounded,
            label: isLiked ? 'Unlike' : 'Like',
            onTap: onLikePressed,
          ),

          _buildMenuItem(
            context: context,
            icon: Icons.reply_outlined,
            label: 'Reply',
            onTap: onReplyPressed,
          ),

          _buildMenuItem(
            context: context,
            icon: Icons.content_copy_outlined,
            label: 'Copy',
            onTap: onCopyPressed,
          ),

          if (isAuthor) ...[
            _buildMenuItem(
              context: context,
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              onTap: onDeletePressed,
              isDestructive: true,
            ),
          ] else ...[
            // Divider
            Divider(
              color: theme.dividerColor,
              height: 1,
            ),

            _buildMenuItem(
              context: context,
              icon: Icons.report_gmailerrorred_rounded,
              label: 'Report',
              onTap: onReportPressed,
              isDestructive: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool isDestructive = false,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap != null
          ? () {
              if (onClose != null) onClose!();
              onTap();
            }
          : null,
      highlightColor: theme.highlightColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.medium,
          vertical: PostgramSpacing.medium,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive
                  ? context.palette.negative
                  : theme.colorScheme.onSurface,
              size: 22,
            ),
            const SizedBox(width: PostgramSpacing.medium),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDestructive
                    ? context.palette.negative
                    : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Show the bottom sheet
  static Future<void> show(
    BuildContext context, {
    required String commentId,
    required String authorUsername,
    String authorDisplayName = '',
    bool isLiked = false,
    bool isAuthor = false,
    VoidCallback? onLikePressed,
    VoidCallback? onReplyPressed,
    VoidCallback? onCopyPressed,
    VoidCallback? onReportPressed,
    VoidCallback? onDeletePressed,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => CommentMenuBottomSheet(
        commentId: commentId,
        authorUsername: authorUsername,
        authorDisplayName: authorDisplayName,
        isLiked: isLiked,
        isAuthor: isAuthor,
        onLikePressed: onLikePressed,
        onReplyPressed: onReplyPressed,
        onCopyPressed: onCopyPressed,
        onReportPressed: onReportPressed,
        onDeletePressed: onDeletePressed,
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }
}
