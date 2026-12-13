import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Widget to display a single comment with author info, content, and actions
class CommentWidget extends ConsumerWidget {
  final CommentModel comment;
  final String postId;
  final VoidCallback? onReply;
  final bool showReplies;
  final int repliesCount;
  final bool isNested;

  const CommentWidget({
    super.key,
    required this.comment,
    required this.postId,
    this.onReply,
    this.showReplies = true,
    this.repliesCount = 0,
    this.isNested = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final controller = ref.read(commentControllerProvider.notifier);

    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = context.palette.textPrimary;
    final subtitleColor = context.palette.textSecondary;

    final isAuthor =
        currentUser != null && comment.authorUid == currentUser.uid;
    final hasLiked =
        currentUser != null && comment.likedByUids.contains(currentUser.uid);

    // Calculate time ago
    final now = DateTime.now();
    final duration = now.difference(comment.createdAt);
    String timeAgo;
    if (duration.inHours < 1) {
      timeAgo = '${duration.inMinutes}m';
    } else if (duration.inDays < 1) {
      timeAgo = '${duration.inHours}h';
    } else {
      timeAgo = '${duration.inDays}d';
    }

    return Padding(
      padding: EdgeInsets.only(left: isNested ? PostgramSpacing.space8 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Author avatar
              AvatarWidget(
                photoUrl: comment.authorPhotoUrl,
                name: comment.authorDisplayName,
                radius: 18,
              ),
              const SizedBox(width: PostgramSpacing.space2),

              // Comment content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Author info row
                    Row(
                      children: [
                        Text(
                          comment.displayNameOrUsername,
                          style: TextStyle(
                            fontFamily: PostgramTypography.fontFamily,
                            fontSize: PostgramTypography.body,
                            fontWeight: PostgramTypography.weightSemiBold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(width: PostgramSpacing.space2),
                        Text(
                          timeAgo,
                          style: TextStyle(
                            fontFamily: PostgramTypography.fontFamily,
                            fontSize: PostgramTypography.caption,
                            color: subtitleColor,
                          ),
                        ),
                        const Spacer(),
                        // More options
                        IconButton(
                          icon: Icon(
                            Icons.more_horiz_rounded,
                            color: subtitleColor,
                            size: 18,
                          ),
                          onPressed: () => _showCommentMenu(
                            context,
                            controller: controller,
                            comment: comment,
                            postId: postId,
                            currentUid: currentUser?.uid,
                            onReply: onReply,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: PostgramSpacing.space1),

                    // Comment content with emoji support
                    Text(
                      comment.content,
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.body,
                        color: textColor,
                        height: PostgramTypography.lineHeightRelaxed,
                      ),
                    ),
                    const SizedBox(height: PostgramSpacing.space2),

                    // Comment actions
                    Row(
                      children: [
                        // Like button
                        GestureDetector(
                          onTap: () => controller.toggleLikeComment(
                            postId: postId,
                            commentId: comment.id,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                hasLiked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_outline_rounded,
                                size: 16,
                                color: hasLiked
                                    ? context.palette.negative
                                    : subtitleColor,
                              ),
                              const SizedBox(width: PostgramSpacing.space1),
                              Text(
                                comment.likesCount.toString(),
                                style: TextStyle(
                                  fontFamily: PostgramTypography.fontFamily,
                                  fontSize: PostgramTypography.caption,
                                  color: hasLiked
                                      ? context.palette.negative
                                      : subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: PostgramSpacing.space3),

                        // Reply button
                        GestureDetector(
                          onTap: onReply,
                          child: Row(
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 16,
                                color: subtitleColor,
                              ),
                              const SizedBox(width: PostgramSpacing.space1),
                              Text(
                                'Reply',
                                style: TextStyle(
                                  fontFamily: PostgramTypography.fontFamily,
                                  fontSize: PostgramTypography.caption,
                                  color: subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: PostgramSpacing.space2),

                        // Reply count (if this comment has replies)
                        if (showReplies && repliesCount > 0) ...[
                          GestureDetector(
                            onTap: onReply,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.reply_rounded,
                                  size: 14,
                                  color: subtitleColor,
                                ),
                                const SizedBox(width: PostgramSpacing.space1),
                                Text(
                                  '$repliesCount ${repliesCount == 1 ? 'reply' : 'replies'}',
                                  style: TextStyle(
                                    fontFamily: PostgramTypography.fontFamily,
                                    fontSize: PostgramTypography.caption,
                                    color: subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Delete button (for author)
                        if (isAuthor) ...[
                          const SizedBox(width: PostgramSpacing.space2),
                          GestureDetector(
                            onTap: () {
                              // Show delete confirmation
                            },
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: context.palette.negative,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space3),

          // Divider between comments
          Divider(
            height: 1,
            color: isDarkMode ? context.palette.border : context.palette.border,
          ),
        ],
      ),
    );
  }
}

/// Comment header for nested replies
class CommentHeader extends StatelessWidget {
  final String authorUsername;
  final String timeAgo;

  const CommentHeader({
    super.key,
    required this.authorUsername,
    required this.timeAgo,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Row(
      children: [
        Text(
          authorUsername,
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.body,
            fontWeight: PostgramTypography.weightSemiBold,
            color: textColor,
          ),
        ),
        const SizedBox(width: PostgramSpacing.space2),
        Text(
          timeAgo,
          style: TextStyle(
            fontFamily: PostgramTypography.fontFamily,
            fontSize: PostgramTypography.caption,
            color: subtitleColor,
          ),
        ),
      ],
    );
  }
}

void _showCommentMenu(
  BuildContext context, {
  required CommentController controller,
  required CommentModel comment,
  required String postId,
  required String? currentUid,
  required VoidCallback? onReply,
}) {
  final isOwn = currentUid != null && currentUid == comment.authorUid;
  showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onReply != null)
            ListTile(
              leading: const Icon(Icons.reply_rounded, size: 20),
              title: const Text('Reply'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onReply();
              },
            ),
          ListTile(
            leading: const Icon(Icons.copy_rounded, size: 20),
            title: const Text('Copy text'),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              await Clipboard.setData(ClipboardData(text: comment.content));
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Copied')));
              }
            },
          ),
          if (isOwn)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, size: 20),
              title: const Text('Delete comment'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await controller.deleteComment(
                  postId: postId,
                  commentId: comment.id,
                  authorUid: comment.authorUid,
                  deleteForEveryone: true,
                );
              },
            ),
        ],
      ),
    ),
  );
}
