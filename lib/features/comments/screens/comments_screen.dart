import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/widgets/custom_button.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/features/comments/widgets/comment_input_widget.dart';
import 'package:postgram/features/comments/widgets/comment_widget.dart';
import 'package:postgram/features/comments/widgets/link_preview_widget.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/utils/share_utils.dart';

/// Enum for comment sorting options
enum CommentSortOrder { relevant, newest, oldest }

class CommentsScreen extends ConsumerStatefulWidget {
  final String postId;
  final PostModel? post; // Optional post data for preview

  const CommentsScreen({super.key, required this.postId, this.post});

  @override
  ConsumerState<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends ConsumerState<CommentsScreen> {
  String? _replyToCommentId;
  String? _replyToUsername;
  CommentSortOrder _sortOrder = CommentSortOrder.relevant;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(commentControllerProvider.notifier)
            .loadComments(widget.postId);
      }
    });
  }

  void _setReply(String commentId, String username) {
    setState(() {
      _replyToCommentId = commentId;
      _replyToUsername = username;
    });
  }

  void _clearReply() {
    setState(() {
      _replyToCommentId = null;
      _replyToUsername = null;
    });
  }

  void _setSortOrder(CommentSortOrder order) {
    setState(() => _sortOrder = order);
  }

  /// Sorts [comments] by the selected order. Relevance = likes + real reply count.
  List<CommentModel> _sortComments(
    List<CommentModel> comments,
    Map<String, int> replyCounts,
  ) {
    final sorted = List<CommentModel>.from(comments);
    switch (_sortOrder) {
      case CommentSortOrder.newest:
        sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case CommentSortOrder.oldest:
        sorted.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case CommentSortOrder.relevant:
        int score(CommentModel c) => c.likesCount + (replyCounts[c.id] ?? 0);
        sorted.sort((a, b) => score(b).compareTo(score(a)));
    }
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final commentsState = ref.watch(commentControllerProvider);
    final controller = ref.read(commentControllerProvider.notifier);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Comments',
            style: PostgramTypography.heading3Style(
              context,
              color: palette.textPrimary,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: palette.textPrimary),
            onPressed: () => controller.loadComments(widget.postId),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (widget.post != null) _buildPostPreview(context, widget.post!),
            _buildSortTabs(context),
            Expanded(
              child: commentsState.when(
                loading: () => Center(
                  child: CircularProgressIndicator(color: palette.brand),
                ),
                error: (error, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(PostgramSpacing.space4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 48,
                          color: palette.negative,
                        ),
                        const SizedBox(height: PostgramSpacing.space3),
                        Text(
                          'Error loading comments',
                          style: PostgramTypography.bodyStyle(context),
                        ),
                        const SizedBox(height: PostgramSpacing.space2),
                        Text(
                          error.toString(),
                          style: PostgramTypography.captionStyle(context),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: PostgramSpacing.space4),
                        CustomButton(
                          text: 'Retry',
                          onPressed: () =>
                              controller.loadComments(widget.postId),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (comments) => _buildCommentList(context, comments),
              ),
            ),
            if (currentUser != null)
              CommentInputWidget(
                postId: widget.postId,
                replyToCommentId: _replyToCommentId,
                replyToUsername: _replyToUsername,
                onCommentPosted: _clearReply,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentList(BuildContext context, List<CommentModel> comments) {
    final palette = context.palette;
    if (comments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(PostgramSpacing.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.comment_outlined, size: 48, color: palette.textMuted),
              const SizedBox(height: PostgramSpacing.space3),
              Text(
                'No comments yet',
                style: PostgramTypography.heading4Style(context),
              ),
              const SizedBox(height: PostgramSpacing.space2),
              Text(
                'Be the first to comment on this post',
                style: PostgramTypography.captionStyle(context),
              ),
            ],
          ),
        ),
      );
    }

    // Real reply counts per parent comment.
    final repliesByParent = <String, List<CommentModel>>{};
    for (final c in comments) {
      final parent = c.parentCommentId;
      if (parent != null) {
        repliesByParent.putIfAbsent(parent, () => []).add(c);
      }
    }
    final replyCounts = {
      for (final e in repliesByParent.entries) e.key: e.value.length,
    };

    final topLevel = _sortComments(
      comments.where((c) => c.parentCommentId == null).toList(),
      replyCounts,
    );

    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: topLevel.length,
      itemBuilder: (context, index) {
        final comment = topLevel[index];
        final replies = _sortComments(
          repliesByParent[comment.id] ?? const [],
          replyCounts,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommentWidget(
              comment: comment,
              postId: widget.postId,
              onReply: () => _setReply(comment.id, comment.authorUsername),
              showReplies: replies.isNotEmpty,
              repliesCount: replies.length,
              isNested: false,
            ),
            for (final reply in replies)
              CommentWidget(
                comment: reply,
                postId: widget.postId,
                onReply: () => _setReply(reply.id, reply.authorUsername),
                showReplies: false,
                repliesCount: replyCounts[reply.id] ?? 0,
                isNested: true,
              ),
          ],
        );
      },
    );
  }

  Widget _buildPostPreview(BuildContext context, PostModel post) {
    final palette = context.palette;
    final url = RegExp(r'https?://\S+').firstMatch(post.content)?.group(0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarWidget(
                photoUrl: post.authorPhotoUrl,
                name: post.authorDisplayName,
                radius: 20,
              ),
              const SizedBox(width: PostgramSpacing.space2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.authorDisplayName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: PostgramTypography.fontFamily,
                              fontSize: PostgramTypography.body,
                              fontWeight: PostgramTypography.weightSemiBold,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (post.authorIsVerified) ...[
                          const SizedBox(width: PostgramSpacing.space1),
                          Icon(
                            Icons.verified_rounded,
                            color: palette.info,
                            size: 16,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: palette.textSecondary,
                  size: 20,
                ),
                onPressed: () => copyShareLink(context, '/post/${post.id}'),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space2),
          Text(
            post.content,
            style: TextStyle(
              fontFamily: PostgramTypography.fontFamily,
              fontSize: PostgramTypography.body,
              color: palette.textPrimary,
              height: PostgramTypography.lineHeightRelaxed,
            ),
          ),
          if (url != null) ...[
            const SizedBox(height: PostgramSpacing.space3),
            LinkPreviewWidget(url: url),
          ],
          const SizedBox(height: PostgramSpacing.space3),
          Row(
            children: [
              Icon(Icons.favorite_rounded, color: palette.negative, size: 16),
              const SizedBox(width: PostgramSpacing.space1),
              Text(
                '${post.likesCount}',
                style: TextStyle(
                  fontFamily: PostgramTypography.fontFamily,
                  fontSize: PostgramTypography.caption,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: PostgramSpacing.space3),
              Text(
                _timeAgo(post.createdAt),
                style: TextStyle(
                  fontFamily: PostgramTypography.fontFamily,
                  fontSize: PostgramTypography.caption,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSortTabs(BuildContext context) {
    final palette = context.palette;

    Widget tab(CommentSortOrder order, String label) {
      final selected = _sortOrder == order;
      final isRelevant = order == CommentSortOrder.relevant;
      return GestureDetector(
        onTap: () => _setSortOrder(order),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: PostgramSpacing.space4,
            vertical: PostgramSpacing.space2,
          ),
          decoration: isRelevant
              ? BoxDecoration(
                  color: selected ? palette.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                )
              : null,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: PostgramTypography.fontFamily,
              fontSize: PostgramTypography.label,
              fontWeight: selected
                  ? PostgramTypography.weightSemiBold
                  : PostgramTypography.weightRegular,
              color: isRelevant
                  ? (selected ? palette.onBrand : palette.textPrimary)
                  : (selected ? palette.brand : palette.textSecondary),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: PostgramSpacing.space2),
      child: Row(
        children: [
          tab(CommentSortOrder.relevant, 'Relevant'),
          tab(CommentSortOrder.newest, 'Newest'),
          tab(CommentSortOrder.oldest, 'Oldest'),
        ],
      ),
    );
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }
}
