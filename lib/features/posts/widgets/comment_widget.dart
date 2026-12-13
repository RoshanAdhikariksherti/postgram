import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/spacing.dart';

import '../models/comment_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// COMMENT WIDGET
/// ============================================================================
///
/// A widget displaying a single comment with optional replies.
///
/// ============================================================================

class CommentWidget extends StatelessWidget {
  final Comment comment;
  final VoidCallback? onLike;
  final VoidCallback? onReply;
  final VoidCallback? onUserTap;
  final bool showReplies;
  final int maxReplies;
  final VoidCallback? onViewMoreReplies;

  const CommentWidget({
    super.key,
    required this.comment,
    this.onLike,
    this.onReply,
    this.onUserTap,
    this.showReplies = true,
    this.maxReplies = 2,
    this.onViewMoreReplies,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main comment
        _buildCommentContent(context),

        // Replies
        if (showReplies &&
            comment.replies != null &&
            comment.replies!.isNotEmpty)
          _buildReplies(context),
      ],
    );
  }

  Widget _buildCommentContent(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.medium,
        vertical: PostgramSpacing.small,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // User avatar
          GestureDetector(
            onTap: onUserTap,
            child: CircleAvatar(
              radius: 16,
              backgroundImage: comment.userAvatar != null
                  ? NetworkImage(comment.userAvatar!)
                  : null,
              child: comment.userAvatar == null
                  ? Text(
                      comment.username.isNotEmpty
                          ? comment.username[0].toUpperCase()
                          : 'U',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: PostgramSpacing.small),

          // Comment content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User info
                Row(
                  children: [
                    GestureDetector(
                      onTap: onUserTap,
                      child: Text(
                        comment.displayNameOrUsername,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      ' • ${comment.formattedTimeAgo}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Comment text
                Text(
                  comment.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.small),

                // Like and reply buttons
                Row(
                  children: [
                    // Like button
                    InkWell(
                      onTap: onLike,
                      child: Row(
                        children: [
                          Icon(
                            comment.isLiked
                                ? Icons.favorite
                                : Icons.favorite_outline,
                            color: comment.isLiked
                                ? PostgramColors.heart
                                : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${comment.likeCount > 0 ? comment.likeCount : ''}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: comment.isLiked
                                  ? PostgramColors.heart
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.6,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: PostgramSpacing.medium),

                    // Reply button
                    InkWell(
                      onTap: onReply,
                      child: Text(
                        'Reply',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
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

  Widget _buildReplies(BuildContext context) {
    final theme = Theme.of(context);
    final replies = comment.replies!;
    final totalReplies = comment.totalReplies;
    final visibleReplies = replies.take(maxReplies).toList();
    final hasMoreReplies = totalReplies > maxReplies;

    return Column(
      children: [
        // Visible replies
        ...visibleReplies.map(
          (reply) => Padding(
            padding: const EdgeInsets.only(
              left: PostgramSpacing.xLarge,
              right: PostgramSpacing.medium,
              top: PostgramSpacing.small,
            ),
            child: _buildReplyItem(context, reply),
          ),
        ),

        // View more replies button
        if (hasMoreReplies && onViewMoreReplies != null)
          Padding(
            padding: const EdgeInsets.only(
              left: PostgramSpacing.xLarge,
              right: PostgramSpacing.medium,
              top: PostgramSpacing.small,
            ),
            child: InkWell(
              onTap: onViewMoreReplies,
              child: Text(
                'View ${totalReplies - maxReplies} more replies',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: context.palette.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReplyItem(BuildContext context, Comment reply) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // User avatar
        GestureDetector(
          onTap: onUserTap,
          child: CircleAvatar(
            radius: 14,
            backgroundImage: reply.userAvatar != null
                ? NetworkImage(reply.userAvatar!)
                : null,
            child: reply.userAvatar == null
                ? Text(
                    reply.username.isNotEmpty
                        ? reply.username[0].toUpperCase()
                        : 'U',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: PostgramSpacing.small),

        // Reply content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: onUserTap,
                    child: Text(
                      reply.displayNameOrUsername,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    ' • ${reply.formattedTimeAgo}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                reply.text,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ============================================================================
/// COMMENT INPUT
/// ============================================================================
///
/// A widget for entering a new comment.
///
/// ============================================================================

class CommentInput extends StatefulWidget {
  final String? hintText;
  final String? initialText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final bool isLoading;
  final Widget? leading;

  const CommentInput({
    super.key,
    this.hintText = 'Add a comment...',
    this.initialText,
    this.onChanged,
    this.onSubmitted,
    this.isLoading = false,
    this.leading,
  });

  @override
  State<CommentInput> createState() => _CommentInputState();
}

class _CommentInputState extends State<CommentInput> {
  final TextEditingController _controller = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null) {
      _controller.text = widget.initialText!;
    }
  }

  @override
  void didUpdateWidget(CommentInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != null && widget.initialText != _controller.text) {
      _controller.text = widget.initialText!;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.palette.card : Colors.grey[100],
        borderRadius: BorderRadius.circular(PostgramSpacing.xLarge),
      ),
      child: Row(
        children: [
          // Leading widget (e.g., user avatar)
          if (widget.leading != null)
            Padding(
              padding: const EdgeInsets.only(left: PostgramSpacing.small),
              child: widget.leading,
            ),

          // Text field
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.leading != null ? 0 : PostgramSpacing.medium,
              ),
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: PostgramSpacing.small,
                    vertical: PostgramSpacing.medium,
                  ),
                ),
                style: theme.textTheme.bodyMedium,
                maxLines: null,
                onChanged: widget.onChanged,
                onSubmitted: (value) {
                  if (value.trim().isNotEmpty) {
                    _submit();
                  }
                },
              ),
            ),
          ),

          // Submit button
          if (_controller.text.trim().isNotEmpty || widget.isLoading)
            Padding(
              padding: const EdgeInsets.only(right: PostgramSpacing.small),
              child: _isSubmitting || widget.isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.palette.brand,
                      ),
                    )
                  : IconButton(
                      icon: Icon(
                        Icons.send_rounded,
                        color: context.palette.brand,
                        size: 20,
                      ),
                      onPressed: _submit,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
            ),
        ],
      ),
    );
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty && !_isSubmitting) {
      setState(() => _isSubmitting = true);
      if (widget.onSubmitted != null) {
        widget.onSubmitted!();
      }
      setState(() => _isSubmitting = false);
    }
  }
}
