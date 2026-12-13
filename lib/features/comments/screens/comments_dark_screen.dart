import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Comments screen with a card-style layout. Loads the post and its comments
/// from the real repositories and submits through [CommentController].
/// Colours come from the active theme palette, so light and dark both work.
class CommentsDarkScreen extends ConsumerStatefulWidget {
  const CommentsDarkScreen({super.key, this.postId});
  final String? postId;

  @override
  ConsumerState<CommentsDarkScreen> createState() => _CommentsDarkScreenState();
}

final _commentsDarkPostProvider =
    FutureProvider.family<PostModel?, String>((ref, postId) {
  return ref.watch(postRepositoryProvider).getSharedPost(postId);
});

enum _CommentSort { relevant, newest, oldest }

class _CommentsDarkScreenState extends ConsumerState<CommentsDarkScreen> {
  final TextEditingController _commentController = TextEditingController();
  _CommentSort _sort = _CommentSort.relevant;
  bool _sending = false;

  String get _postId => widget.postId?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_postId.isNotEmpty) {
        ref.read(commentControllerProvider.notifier).loadComments(_postId);
      }
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  List<CommentModel> _sorted(List<CommentModel> source) {
    final items = source.where((c) => c.parentCommentId == null).toList();
    switch (_sort) {
      case _CommentSort.relevant:
        items.sort((a, b) {
          final byLikes = b.likesCount.compareTo(a.likesCount);
          return byLikes != 0 ? byLikes : b.createdAt.compareTo(a.createdAt);
        });
      case _CommentSort.newest:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case _CommentSort.oldest:
        items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    return items;
  }

  Future<void> _submit() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _postId.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(commentControllerProvider.notifier)
          .addComment(postId: _postId, content: text);
      if (!mounted) return;
      _commentController.clear();
      FocusScope.of(context).unfocus();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not post comment. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleLike(CommentModel comment) async {
    try {
      await ref.read(commentControllerProvider.notifier).toggleLikeComment(
            postId: _postId,
            commentId: comment.id,
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update like.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final commentsState = ref.watch(commentControllerProvider);
    final postAsync = _postId.isEmpty
        ? null
        : ref.watch(_commentsDarkPostProvider(_postId));
    final uid = currentUser?.uid;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: p.textPrimary),
          onPressed: () {
            if (context.canPop()) context.pop();
          },
        ),
        title: Text(
          'Comments',
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: commentsState.when(
                loading: () => _buildList(
                  context,
                  const <CommentModel>[],
                  postAsync,
                  loading: true,
                ),
                error: (e, _) => _buildList(
                  context,
                  const <CommentModel>[],
                  postAsync,
                  errorText: 'Could not load comments.',
                ),
                data: (all) => _buildList(
                  context,
                  _sorted(all),
                  postAsync,
                  uid: uid,
                ),
              ),
            ),
            _buildInputBar(context, currentUser?.photoURL),
          ],
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<CommentModel> comments,
    AsyncValue<PostModel?>? postAsync, {
    String? uid,
    bool loading = false,
    String? errorText,
  }) {
    final p = context.palette;
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(child: _buildPostCard(context, postAsync)),
        ),
        SliverToBoxAdapter(child: _buildSortChips(context)),
        if (loading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: CircularProgressIndicator(color: p.brand),
            ),
          )
        else if (errorText != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(message: errorText, icon: Icons.error_outline),
          )
        else if (comments.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(
              message: 'No comments yet. Be the first to comment.',
              icon: Icons.chat_bubble_outline,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            sliver: SliverList.separated(
              itemCount: comments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final c = comments[index];
                return _CommentTile(
                  comment: c,
                  index: index + 1,
                  timeLabel: _relTime(c.createdAt),
                  liked: uid != null && c.likedByUids.contains(uid),
                  onLike: () => _toggleLike(c),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildPostCard(
      BuildContext context, AsyncValue<PostModel?>? postAsync) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: postAsync == null
          ? Text('Post not found',
              style: TextStyle(color: p.textSecondary, fontSize: 13))
          : postAsync.when(
              loading: () => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: CircularProgressIndicator(color: p.brand),
                ),
              ),
              error: (_, __) => Text('Could not load post',
                  style: TextStyle(color: p.textSecondary, fontSize: 13)),
              data: (post) {
                if (post == null) {
                  return Text('Post not found',
                      style: TextStyle(color: p.textSecondary, fontSize: 13));
                }
                final name = post.authorDisplayName.isNotEmpty
                    ? post.authorDisplayName
                    : post.authorUsername;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: p.brandSoft,
                          backgroundImage: post.authorPhotoUrl != null &&
                                  post.authorPhotoUrl!.isNotEmpty
                              ? NetworkImage(post.authorPhotoUrl!)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          _relTime(post.createdAt),
                          style: TextStyle(
                              color: p.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                    if (post.content.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        post.content,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (post.mediaUrls.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          post.mediaUrls.first,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 140,
                            color: p.brandContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.favorite, color: p.brand, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          _fmtCount(post.likesCount),
                          style: TextStyle(
                              color: p.textSecondary, fontSize: 11),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${_fmtCount(post.commentsCount)} comments',
                          style: TextStyle(
                              color: p.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildSortChips(BuildContext context) {
    final p = context.palette;
    const labels = {
      _CommentSort.relevant: 'Relevant',
      _CommentSort.newest: 'Newest',
      _CommentSort.oldest: 'Oldest',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(
        spacing: 8,
        children: _CommentSort.values.map((s) {
          final selected = _sort == s;
          return ChoiceChip(
            label: Text(labels[s]!),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => setState(() => _sort = s),
            selectedColor: p.brandContainer,
            backgroundColor: p.surface,
            side: BorderSide(color: selected ? p.brand : p.border),
            labelStyle: TextStyle(
              color: selected ? p.brand : p.textSecondary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildInputBar(BuildContext context, String? photoUrl) {
    final p = context.palette;
    final canPost = _postId.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: p.brandSoft,
            backgroundImage: photoUrl != null && photoUrl.isNotEmpty
                ? NetworkImage(photoUrl)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: _commentController,
                enabled: canPost,
                minLines: 1,
                maxLines: 4,
                style: TextStyle(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Write a comment...',
                  hintStyle: TextStyle(color: p.textMuted, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: canPost && !_sending ? _submit : null,
            style: TextButton.styleFrom(
              foregroundColor: p.brand,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            child: _sending
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: p.brand),
                  )
                : const Text(
                    'Post',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.index,
    required this.timeLabel,
    required this.liked,
    required this.onLike,
  });

  final CommentModel comment;
  final int index;
  final String timeLabel;
  final bool liked;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = comment.authorDisplayName.isNotEmpty
        ? comment.authorDisplayName
        : comment.authorUsername;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: p.brandSoft,
          backgroundImage: comment.authorPhotoUrl != null &&
                  comment.authorPhotoUrl!.isNotEmpty
              ? NetworkImage(comment.authorPhotoUrl!)
              : null,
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
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    timeLabel,
                    style: TextStyle(color: p.textSecondary, fontSize: 11),
                  ),
                  const Spacer(),
                  Text(
                    '$index',
                    style: TextStyle(color: p.textMuted, fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                comment.content,
                style: TextStyle(color: p.textPrimary, fontSize: 13),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: onLike,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        liked ? Icons.favorite : Icons.favorite_border,
                        color: liked ? p.negative : p.textMuted,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${comment.likesCount}',
                        style: TextStyle(
                          color: liked ? p.negative : p.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.icon});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: p.textMuted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
