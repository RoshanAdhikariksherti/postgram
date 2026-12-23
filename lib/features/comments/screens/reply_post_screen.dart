import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/post_model.dart' as shared;
import 'package:postgram/core/theme/design_tokens.dart';

/// Reply Post Screen — reply to a real post / comment.
///
/// The original post loads through [PostRepository]; submitting sends the
/// reply through the real [CommentController] (threaded via parentCommentId).
class ReplyPostScreen extends ConsumerStatefulWidget {
  final String? postId;
  final String? parentCommentId;
  final String? replyToUsername;

  const ReplyPostScreen({
    super.key,
    this.postId,
    this.parentCommentId,
    this.replyToUsername,
  });

  @override
  ConsumerState<ReplyPostScreen> createState() => _ReplyPostScreenState();
}

final _replyPostProvider = FutureProvider.family<shared.PostModel?, String>((
  ref,
  postId,
) {
  return ref.watch(postRepositoryProvider).getSharedPost(postId);
});

class _ReplyPostScreenState extends ConsumerState<ReplyPostScreen> {
  late final TextEditingController _replyController;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _replyController = TextEditingController(
      text: widget.replyToUsername != null ? '@${widget.replyToUsername} ' : '',
    );
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }

  void _insertMention() {
    final c = _replyController;
    final sel = c.selection;
    final pos = sel.isValid ? sel.start : c.text.length;
    final text = c.text.replaceRange(pos, pos < 0 ? 0 : pos, '@');
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: pos + 1),
    );
  }

  Future<void> _submitReply() async {
    final text = _replyController.text.trim();
    final postId = widget.postId;
    if (text.isEmpty || postId == null || _sending) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(commentControllerProvider.notifier)
          .addComment(
            postId: postId,
            content: text,
            parentCommentId: widget.parentCommentId,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reply posted')));
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not post reply. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final purplePrimary = context.palette.brand;

    final postId = widget.postId;
    final postAsync = postId == null
        ? null
        : ref.watch(_replyPostProvider(postId));

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new,
                      color: context.palette.textPrimary,
                      size: 20,
                    ),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        context.pop();
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Postgram',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.palette.brand,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Original Post Card (real)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        border: Border(
                          bottom: BorderSide(
                            color: context.palette.border,
                            width: 1,
                          ),
                        ),
                      ),
                      child: postAsync == null
                          ? const _ReplyPostMissing()
                          : postAsync.when(
                              loading: () => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 40,
                                ),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: purplePrimary,
                                  ),
                                ),
                              ),
                              error: (e, _) => const _ReplyPostMissing(),
                              data: (post) {
                                if (post == null) {
                                  return const _ReplyPostMissing();
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Author
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 20,
                                          backgroundImage:
                                              post.authorPhotoUrl != null
                                              ? NetworkImage(
                                                  post.authorPhotoUrl!,
                                                )
                                              : null,
                                          child: post.authorPhotoUrl == null
                                              ? const Icon(
                                                  Icons.person,
                                                  size: 20,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                post.displayNameOrUsername,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: context
                                                      .palette
                                                      .textPrimary,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.more_horiz,
                                          color: context.palette.textMuted,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // Post Content
                                    Text(
                                      post.content,
                                      style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 12),

                                    // Media
                                    if (post.mediaUrls.isNotEmpty)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: Image.network(
                                          post.mediaUrls.first,
                                          height: 120,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                                height: 120,
                                                color: context
                                                    .palette
                                                    .brandContainer,
                                              ),
                                        ),
                                      ),
                                    const SizedBox(height: 10),

                                    // Timestamp & Metrics
                                    Text(
                                      '${_timeAgo(post.createdAt)} • ${post.likesCount} likes • ${post.commentsCount} comments',
                                      style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Divider(
                                      color: context.palette.border,
                                      height: 20,
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 16),

                    // Reply Composer
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your reply',
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: context.palette.border),
                            ),
                            child: TextField(
                              controller: _replyController,
                              maxLines: 5,
                              minLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Write your reply…',
                                hintStyle: TextStyle(
                                  color: context.palette.textMuted,
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Mention chips
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ActionChip(
                                label: Text(
                                  '@ Mention',
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                backgroundColor: context.palette.border,
                                side: BorderSide.none,
                                onPressed: () => _insertMention(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _sending ? null : _submitReply,
                              child: _sending
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Reply'),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReplyPostMissing extends StatelessWidget {
  const _ReplyPostMissing();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.article_outlined,
              size: 48,
              color: context.palette.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'Post not found',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'It may have been deleted or made private.',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
