import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Quote Post Screen precisely matching crosscheck a (94).png
/// Real data: the quote post, its embedded original, and live discussion.
class QuotePostScreen extends ConsumerStatefulWidget {
  final String postId;

  const QuotePostScreen({super.key, this.postId = ''});

  @override
  ConsumerState<QuotePostScreen> createState() => _QuotePostScreenState();
}

final _postByIdProvider = FutureProvider.family<PostModel?, String>((
  ref,
  postId,
) {
  if (postId.isEmpty) return Future.value(null);
  try {
    return ref.watch(postRepositoryProvider).getSharedPost(postId);
  } catch (_) {
    // The screen stays readable when the backend is not reachable.
    return Future.value(null);
  }
});

class _QuotePostScreenState extends ConsumerState<QuotePostScreen> {
  final TextEditingController _commentController = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.postId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(commentControllerProvider.notifier)
            .loadComments(widget.postId);
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || widget.postId.isEmpty || _sending) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      context.go('/login');
      return;
    }
    setState(() => _sending = true);
    try {
      // A quote post is a new post that points at the original one.
      await ref
          .read(postRepositoryProvider)
          .createPost(
            authorUid: user.uid,
            authorUsername: user.email?.split('@').first ?? 'user',
            authorDisplayName: user.displayName ?? 'Postgram User',
            authorPhotoUrl: user.photoURL,
            content: text,
            originalPostId: widget.postId,
          );
      _commentController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Quote posted!')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not post the quote.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);

    final postAsync = ref.watch(_postByIdProvider(widget.postId));
    final commentsAsync = ref.watch(commentControllerProvider);
    String currentUserPhoto = '';
    try {
      currentUserPhoto =
          ref.read(authRepositoryProvider).currentUser?.photoURL ?? '';
    } catch (_) {
      // The screen stays readable before Firebase is ready.
    }

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Color(0xFF0F172A),
                      size: 20,
                    ),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) context.pop();
                    },
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Quote Post',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.more_horiz, color: Color(0xFF0F172A)),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: postAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(
                      child: CircularProgressIndicator(color: purplePrimary),
                    ),
                  ),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(48),
                    child: Center(
                      child: Text(
                        'Could not load post.',
                        style: TextStyle(color: context.palette.textSecondary),
                      ),
                    ),
                  ),
                  data: (post) {
                    if (post == null) {
                      return Padding(
                        padding: const EdgeInsets.all(48),
                        child: Center(
                          child: Text(
                            'Post not found.',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _quoterRow(post, purplePrimary),
                        const SizedBox(height: 8),

                        // Quoter Commentary
                        if (post.content.isNotEmpty) ...[
                          Text(
                            post.content,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Replying Note
                        Text(
                          '→ Quoting ${post.displayNameOrUsername}',
                          style: const TextStyle(
                            color: Color(0xFF7C3AED),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Embedded Original Post Card (real)
                        _originalPostCard(post, purplePrimary),
                        const SizedBox(height: 16),

                        // Discussion Header
                        Text(
                          'Discussion (${commentsAsync.value?.length ?? 0})',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Real comments list
                        ..._commentWidgets(commentsAsync),
                        const SizedBox(height: 14),
                      ],
                    );
                  },
                ),
              ),
            ),

            // Bottom Comment Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: context.palette.surface,
                border: const Border(
                  top: BorderSide(color: Color(0xFFF1F5F9), width: 1),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFE2E8F0),
                    backgroundImage: currentUserPhoto.isNotEmpty
                        ? NetworkImage(currentUserPhoto)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: context.palette.background,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: TextField(
                        controller: _commentController,
                        decoration: InputDecoration(
                          hintText: 'Add a comment...',
                          hintStyle: TextStyle(
                            color: context.palette.textMuted,
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sendComment,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _sending
                            ? context.palette.textMuted
                            : purplePrimary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Navigation Bar
            const PostgramNavHost(activeIndex: 0),
          ],
        ),
      ),
    );
  }

  Widget _quoterRow(PostModel post, Color purplePrimary) {
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFFE2E8F0),
          backgroundImage: (post.authorPhotoUrl ?? '').isNotEmpty
              ? NetworkImage(post.authorPhotoUrl!)
              : null,
        ),
        const SizedBox(width: 10),
        Text(
          post.authorDisplayName,
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (post.authorIsVerified) ...[
          const SizedBox(width: 4),
          const Icon(Icons.verified, color: Color(0xFF6D28D9), size: 14),
        ],
        const SizedBox(width: 6),
        Text(
          '${post.displayNameOrUsername} • ${_relTime(post.createdAt)}',
          style: TextStyle(color: context.palette.textSecondary, fontSize: 13),
        ),
        const Spacer(),
        Icon(Icons.more_horiz, color: context.palette.textMuted),
      ],
    );
  }

  Widget _originalPostCard(PostModel quote, Color purplePrimary) {
    // Prefer the embedded original; fall back to loading it by id.
    final original = quote.originalPost;
    if (original == null && (quote.originalPostId ?? '').isEmpty) {
      return const SizedBox.shrink();
    }
    final originalAsync = ref.watch(
      _postByIdProvider(quote.originalPostId ?? ''),
    );
    final post = original ?? originalAsync.value;
    if (post == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'View original post',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Original Author
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFE2E8F0),
                backgroundImage: (post.authorPhotoUrl ?? '').isNotEmpty
                    ? NetworkImage(post.authorPhotoUrl!)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                post.authorDisplayName,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (post.authorIsVerified) ...[
                const SizedBox(width: 4),
                const Icon(Icons.verified, color: Color(0xFF6D28D9), size: 14),
              ],
              const SizedBox(width: 6),
              Text(
                '${post.displayNameOrUsername} • ${_relTime(post.createdAt)}',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Original Content
          if (post.content.isNotEmpty) ...[
            Text(
              post.content,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 14,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Image (real)
          if (post.mediaUrls.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                post.mediaUrls.first,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 160,
                  color: const Color(0xFFE2E8F0),
                  child: Icon(
                    Icons.image_rounded,
                    size: 48,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Location
          if ((post.location ?? '').isNotEmpty) ...[
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: context.palette.textSecondary,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  post.location!,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],

          // Stats (real counts)
          Row(
            children: [
              Icon(
                Icons.favorite_border,
                color: context.palette.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 4),
              Text(
                '${post.likesCount}',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 16),
              Icon(
                Icons.chat_bubble_outline,
                color: context.palette.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 4),
              Text(
                '${post.commentsCount}',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 16),
              Icon(
                Icons.repeat_rounded,
                color: context.palette.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 4),
              Text(
                '${post.repostsCount}',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _commentWidgets(AsyncValue<List<CommentModel>> async) {
    final comments = async.value ?? <CommentModel>[];
    if (comments.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'No comments yet. Be the first!',
            style: TextStyle(color: context.palette.textMuted, fontSize: 13),
          ),
        ),
      ];
    }
    return comments.map((comment) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFFE2E8F0),
              backgroundImage: (comment.authorPhotoUrl ?? '').isNotEmpty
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
                      Text(
                        comment.authorDisplayName,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${comment.displayNameOrUsername} • ${_relTime(comment.createdAt)}',
                        style: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.more_horiz,
                        color: context.palette.textMuted,
                        size: 16,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    comment.content,
                    style: const TextStyle(
                      color: Color(0xFF334155),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.favorite_border,
                        color: context.palette.textMuted,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${comment.likesCount}',
                        style: TextStyle(
                          color: context.palette.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        'Reply',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
    }).toList();
  }
}
