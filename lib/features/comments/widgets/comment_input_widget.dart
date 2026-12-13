import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';

/// Widget for inputting a new comment with emoji support
class CommentInputWidget extends ConsumerStatefulWidget {
  final String postId;
  final String? replyToCommentId;
  final String? replyToUsername;
  final VoidCallback? onCommentPosted;

  const CommentInputWidget({
    super.key,
    required this.postId,
    this.replyToCommentId,
    this.replyToUsername,
    this.onCommentPosted,
  });

  @override
  ConsumerState<CommentInputWidget> createState() => _CommentInputWidgetState();
}

class _CommentInputWidgetState extends ConsumerState<CommentInputWidget> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill with reply mention if replying
    if (widget.replyToUsername != null) {
      _commentController.text = '@${widget.replyToUsername} ';
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _postComment() async {
    if (_isPosting) return;

    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isPosting = true);

    try {
      await ref.read(commentControllerProvider.notifier).addComment(
            postId: widget.postId,
            content: content,
            parentCommentId: widget.replyToCommentId,
          );

      _commentController.clear();

      if (widget.onCommentPosted != null) {
        widget.onCommentPosted!();
      }

      // Clear focus
      if (mounted) {
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error posting comment: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPosting = false);
      }
    }
  }

  void _insertEmoji(String emoji) {
    final text = _commentController.text;
    final selection = _commentController.selection;

    // Insert emoji at cursor position
    _commentController.text = text.replaceRange(
      selection.start,
      selection.end,
      emoji,
    );

    // Move cursor to after the emoji
    _commentController.selection = TextSelection.collapsed(
      offset: selection.start + emoji.length,
    );

    // Focus the field if it wasn't focused
    if (!_focusNode.hasFocus) {
      _focusNode.requestFocus();
    }
  }

  void _showEmojiPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? context.palette.surface
          : context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(DesignTokens.radiusXl),
        ),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(PostgramSpacing.space3),
              child: Text(
                'Select an emoji',
              ),
            ),
            // Emoji grid
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * 0.32).clamp(180.0, 300.0),
              child: GridView.count(
                crossAxisCount: 8,
                padding: const EdgeInsets.all(PostgramSpacing.space2),
                childAspectRatio: 1,
                children: _buildEmojiList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEmojiList() {
    // Common emojis for quick selection
    const emojis = [
      '😀',
      '😂',
      '😍',
      '😎',
      '😢',
      '😠',
      '🤔',
      '🤗',
      '❤️',
      '🔥',
      '🌟',
      '✨',
      '😊',
      '😁',
      '😃',
      '😄',
      '👍',
      '👌',
      '👏',
      '💪',
      '🙏',
      '🚀',
      '🎉',
      '🎊',
      '💯',
      '🔥',
      '😭',
      '😱',
      '🤯',
      '🥳',
      '🎯',
      '🏆',
      '💬',
      '📢',
      '🔗',
      '📸',
      '🎥',
      '🎵',
      '📖',
      '🎮',
      '🌍',
      '🌎',
      '🌏',
      '✈️',
      '🚗',
      '🚀',
      '💻',
      '⚡',
    ];

    return emojis
        .map((emoji) => GestureDetector(
              onTap: () {
                _insertEmoji(emoji);
                Navigator.pop(context);
              },
              child: Center(
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final isDarkMode = theme.brightness == Brightness.dark;
    final backgroundColor =
        isDarkMode ? context.palette.surface : context.palette.card;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(
          color: isDarkMode
              ? context.palette.border
              : context.palette.border,
          width: 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // User avatar
          AvatarWidget(
            photoUrl: currentUser?.photoURL,
            name: currentUser?.displayName ?? 'User',
            radius: 20,
          ),
          const SizedBox(width: PostgramSpacing.space2),

          // Comment input field
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: PostgramSpacing.space3,
                vertical: PostgramSpacing.space2,
              ),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? context.palette.elevated
                    : context.palette.surface,
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                border: Border.all(
                  color: isDarkMode
                      ? context.palette.border
                      : context.palette.border,
                  width: 1.0,
                ),
              ),
              child: TextField(
                controller: _commentController,
                focusNode: _focusNode,
                decoration: InputDecoration(
                  hintText: 'Write a comment...',
                  hintStyle: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.body,
                    color: isDarkMode
                        ? context.palette.textMuted
                        : context.palette.textMuted,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
                style: TextStyle(
                  fontFamily: PostgramTypography.fontFamily,
                  fontSize: PostgramTypography.body,
                  color: isDarkMode
                      ? context.palette.textPrimary
                      : context.palette.textPrimary,
                ),
                maxLines: 5,
                minLines: 1,
                onSubmitted: (_) => _postComment(),
              ),
            ),
          ),
          const SizedBox(width: PostgramSpacing.space2),

          // Action buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Emoji button
              IconButton(
                icon: Icon(
                  Icons.emoji_emotions_outlined,
                  color: context.palette.brand,
                  size: 24,
                ),
                onPressed: _showEmojiPicker,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: PostgramSpacing.space1),

              // Post button
              _isPosting
                  ? SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.palette.brand,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PostgramSpacing.space3,
                        vertical: PostgramSpacing.space2,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.brand,
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusFull),
                      ),
                      child: Text(
                        'Post',
                        style: TextStyle(
                          fontFamily: PostgramTypography.fontFamily,
                          fontSize: PostgramTypography.label,
                          fontWeight: PostgramTypography.weightSemiBold,
                          color: context.palette.onBrand,
                        ),
                      ),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reply indicator widget
class ReplyIndicator extends StatelessWidget {
  final String username;
  final VoidCallback onCancel;

  const ReplyIndicator({
    super.key,
    required this.username,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitleColor = context.palette.textSecondary;
    final isDarkMode = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.space2,
        vertical: PostgramSpacing.space1,
      ),
      decoration: BoxDecoration(
        color: isDarkMode
            ? context.palette.elevated
            : context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        border: Border.all(
          color: isDarkMode
              ? context.palette.border
              : context.palette.border,
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.reply_rounded,
            color: context.palette.brand,
            size: 16,
          ),
          const SizedBox(width: PostgramSpacing.space1),
          Text(
            'Replying to @$username',
            style: TextStyle(
              fontFamily: PostgramTypography.fontFamily,
              fontSize: PostgramTypography.caption,
              color: context.palette.brand,
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              color: subtitleColor,
              size: 16,
            ),
            onPressed: onCancel,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
