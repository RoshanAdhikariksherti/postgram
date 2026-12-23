import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:postgram/core/effects/reaction_burst.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';
import 'package:postgram/features/comments/providers/comment_controller.dart';
import 'package:postgram/features/feed/providers/feed_provider.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/features/polls/widgets/post_poll_preview.dart';
import 'package:postgram/features/posts/widgets/post_text.dart';
import 'package:postgram/shared/models/post_model.dart' as shared;
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Post Detail View Screen — real post, comments and suggested profiles.
///
/// Loads the post through [PostRepository], threads comments through the real
/// [CommentController], and shows suggested profiles from [ProfileRepository].
class PostDetailViewScreen extends ConsumerStatefulWidget {
  final String? postId;

  const PostDetailViewScreen({super.key, this.postId});

  @override
  ConsumerState<PostDetailViewScreen> createState() =>
      _PostDetailViewScreenState();
}

final _postByIdProvider = FutureProvider.family<shared.PostModel?, String>((
  ref,
  postId,
) {
  try {
    return ref.watch(postRepositoryProvider).getSharedPost(postId);
  } catch (_) {
    // The screen stays readable when the backend is not reachable.
    return Future.value(null);
  }
});

final _suggestedUsersProvider = FutureProvider<List<UserProfile>>((ref) {
  try {
    return ref.watch(profileRepositoryProvider).getSuggestedUsers(limit: 6);
  } catch (_) {
    return Future.value(<UserProfile>[]);
  }
});

final _postDetailBookmarkProvider = StreamProvider.family<bool, String>((
  ref,
  postId,
) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null) return Stream<bool>.value(false);
  return ref.watch(bookmarkRepositoryProvider).streamIsBookmarked(uid, postId);
});

final _postDetailFollowingProvider = StreamProvider.family<bool, String>((
  ref,
  targetUid,
) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null || targetUid.isEmpty || uid == targetUid) {
    return Stream<bool>.value(false);
  }
  return ref.watch(followRepositoryProvider).isFollowingStream(uid, targetUid);
});

class _PostDetailViewScreenState extends ConsumerState<PostDetailViewScreen> {
  final TextEditingController _commentController = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final postId = widget.postId;
    if (postId != null && postId.isNotEmpty) {
      Future.microtask(() {
        if (mounted) {
          ref.read(commentControllerProvider.notifier).loadComments(postId);
        }
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    final postId = widget.postId;
    if (text.isEmpty || postId == null || _sending) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(commentControllerProvider.notifier)
          .addComment(postId: postId, content: text);
      _commentController.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not post comment.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Double-tap on media always *likes* (never unlikes), matching Reels.
  Future<void> _doubleTapLikePost(shared.PostModel post) async {
    unawaited(HapticFeedback.lightImpact());
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (post.likedByUids.contains(uid)) return;
    await _toggleLikePost(post);
  }

  Future<void> _toggleLikePost(shared.PostModel post) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    try {
      final liked = await ref
          .read(postRepositoryProvider)
          .toggleLike(
            postId: post.id,
            userId: user.uid,
            actorUsername: user.email?.split('@').first ?? '',
            actorDisplayName: user.displayName ?? 'User',
            actorPhotoUrl: user.photoURL,
          );
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(post.id, isLiked: liked);
      ref.invalidate(_postByIdProvider(post.id));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this like.')),
        );
      }
    }
  }

  Future<void> _toggleSavePost(shared.PostModel post) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      final saved = await ref
          .read(postRepositoryProvider)
          .toggleSave(postId: post.id, userId: uid);
      if (!mounted) return;
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(post.id, isSaved: saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Saved to your collection' : 'Bookmark removed',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this bookmark.')),
        );
      }
    }
  }

  Future<void> _toggleRepostPost(shared.PostModel post) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    try {
      final reposted = await ref
          .read(postRepositoryProvider)
          .toggleRepost(
            postId: post.id,
            userId: user.uid,
            actorUsername: user.email?.split('@').first ?? '',
            actorDisplayName: user.displayName ?? 'User',
            actorPhotoUrl: user.photoURL,
          );
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(post.id, isReposted: reposted);
      ref.invalidate(_postByIdProvider(post.id));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this repost.')),
        );
      }
    }
  }

  Future<void> _sharePost(shared.PostModel post) async {
    final url = 'https://postgram.app/post/${Uri.encodeComponent(post.id)}';
    final text = post.content.trim().isEmpty
        ? 'Check out this post on Postgram:\n$url'
        : '${post.content.trim()}\n\n$url';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, title: 'Share Postgram post'),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the share sheet.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const purplePrimary = Color(0xFF6D28D9);

    final postId = widget.postId;
    final postAsync = postId == null
        ? null
        : ref.watch(_postByIdProvider(postId));
    final commentsAsync = ref.watch(commentControllerProvider);
    final suggestedAsync = ref.watch(_suggestedUsersProvider);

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
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Color(0xFF0F172A),
                      size: 20,
                    ),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        context.pop();
                      }
                    },
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Post',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.more_horiz, color: Color(0xFF0F172A)),
                    onPressed: () {
                      final post = postAsync?.valueOrNull;
                      if (post != null) {
                        context.push('/post-menu-sheet', extra: post);
                      }
                    },
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Main Post Card (real)
                    if (postAsync == null)
                      const _NoPostCard()
                    else
                      postAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 60),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: purplePrimary,
                            ),
                          ),
                        ),
                        error: (e, _) => const _NoPostCard(),
                        data: (post) {
                          if (post == null) return const _NoPostCard();
                          final uid = ref
                              .watch(authRepositoryProvider)
                              .currentUser
                              ?.uid;
                          return _PostCard(
                            post: post,
                            timeAgo: _timeAgo,
                            fmt: _fmt,
                            onLike: () => _toggleLikePost(post),
                            onDoubleTapLike: () => _doubleTapLikePost(post),
                            onSave: () => _toggleSavePost(post),
                            onRepost: () => _toggleRepostPost(post),
                            onShare: () => _sharePost(post),
                            isSaved: uid == null
                                ? false
                                : ref
                                          .watch(
                                            _postDetailBookmarkProvider(
                                              post.id,
                                            ),
                                          )
                                          .valueOrNull ??
                                      false,
                            onComment: _sendComment,
                            onOpenComments: () => context.push(
                              '/post/${Uri.encodeComponent(post.id)}/comments',
                            ),
                            commentController: _commentController,
                            sending: _sending,
                            commentsAsync: commentsAsync,
                          );
                        },
                      ),
                    const SizedBox(height: 16),

                    // "You might also like" Section (real suggested profiles)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'You might also like',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => context.push('/find-people'),
                          child: const Text(
                            'See all',
                            style: TextStyle(
                              color: purplePrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    suggestedAsync.when(
                      loading: () => const SizedBox(
                        height: 120,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: purplePrimary,
                          ),
                        ),
                      ),
                      error: (e, _) => SizedBox(
                        height: 80,
                        child: Center(
                          child: Text(
                            'Could not load suggestions',
                            style: TextStyle(
                              color: context.palette.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      data: (users) {
                        if (users.isEmpty) return const SizedBox.shrink();
                        final top = users.take(3).toList();
                        return Row(
                          children: top.map((u) {
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => context.push('/user/${u.uid}'),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: context.palette.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFF1F5F9),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 12,
                                            backgroundImage: u.photoUrl != null
                                                ? NetworkImage(u.photoUrl!)
                                                : null,
                                            child: u.photoUrl == null
                                                ? const Icon(
                                                    Icons.person,
                                                    size: 12,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  u.displayName.isNotEmpty
                                                      ? u.displayName
                                                      : u.username,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Color(0xFF0F172A),
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: purplePrimary,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: const Text(
                                          'Follow',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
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

class _PostCard extends ConsumerWidget {
  final shared.PostModel post;
  final String Function(DateTime) timeAgo;
  final String Function(int) fmt;
  final VoidCallback onComment;
  final VoidCallback onOpenComments;
  final VoidCallback onLike;
  final VoidCallback? onDoubleTapLike;
  final VoidCallback onSave;
  final VoidCallback onRepost;
  final VoidCallback onShare;
  final bool isSaved;
  final TextEditingController commentController;
  final bool sending;
  final AsyncValue<List<CommentModel>> commentsAsync;

  const _PostCard({
    required this.post,
    required this.timeAgo,
    required this.fmt,
    required this.onComment,
    required this.onOpenComments,
    required this.onLike,
    this.onDoubleTapLike,
    required this.onSave,
    required this.onRepost,
    required this.onShare,
    required this.isSaved,
    required this.commentController,
    required this.sending,
    required this.commentsAsync,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const purplePrimary = Color(0xFF6D28D9);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final isLiked = uid != null && post.likedByUids.contains(uid);
    final isReposted = uid != null && post.repostedByUids.contains(uid);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundImage: post.authorPhotoUrl != null
                    ? NetworkImage(post.authorPhotoUrl!)
                    : null,
                child: post.authorPhotoUrl == null
                    ? const Icon(Icons.person, size: 20)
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
                            post.displayNameOrUsername,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (post.authorIsVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified,
                            color: purplePrimary,
                            size: 14,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '${timeAgo(post.createdAt)}${post.location != null ? ' • ${post.location}' : ''}',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (uid != null && uid != post.authorUid)
                Consumer(
                  builder: (context, ref, _) {
                    final isFollowing = ref
                            .watch(_postDetailFollowingProvider(post.authorUid))
                            .valueOrNull ??
                        false;
                    return OutlinedButton(
                      onPressed: () async {
                        final repo = ref.read(followRepositoryProvider);
                        if (isFollowing) {
                          await repo.unfollowUser(
                            currentUid: uid,
                            targetUid: post.authorUid,
                          );
                        } else {
                          await repo.followUser(
                            currentUid: uid,
                            targetUid: post.authorUid,
                            isTargetPrivate: false,
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor:
                            isFollowing ? purplePrimary : Colors.transparent,
                        side: const BorderSide(color: purplePrimary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: Text(
                        isFollowing ? 'Following' : 'Follow',
                        style: TextStyle(
                          color: isFollowing ? Colors.white : purplePrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(Icons.more_horiz, color: context.palette.textMuted),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => context.push('/post-menu-sheet', extra: post),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Post Caption
          PostText(
            post.content,
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),

          // Poll attached to the post
          if (post.pollId?.isNotEmpty ?? false) ...[
            PostPollPreview(pollId: post.pollId!),
            const SizedBox(height: 12),
          ],

          // Tagged accounts
          if (post.taggedUsernames.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final username in post.taggedUsernames)
                  ActionChip(
                    avatar: const Icon(Icons.person_outline, size: 15),
                    label: Text(
                      '@$username',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => context.push('/u/$username'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // Post Image
          if (post.mediaUrls.isNotEmpty || post.videoUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: GestureDetector(
                onDoubleTap: onDoubleTapLike,
                child: ReactionBurst(
                  active: isLiked,
                  child: Image.network(
                    post.mediaUrls.isNotEmpty ? post.mediaUrls.first : '',
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 180,
                      width: double.infinity,
                      color: const Color(0xFFEDE9FE),
                      child: const Icon(
                        Icons.videocam,
                        size: 48,
                        color: purplePrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),

          // Interaction Toolbar (real counts)
          Row(
            children: [
              IconButton(
                tooltip: isLiked ? 'Unlike' : 'Like',
                onPressed: onLike,
                icon: Icon(
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isLiked
                      ? const Color(0xFFE53935)
                      : context.palette.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Comment',
                onPressed: onOpenComments,
                icon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: context.palette.textSecondary,
                ),
              ),
              IconButton(
                tooltip: isReposted ? 'Undo repost' : 'Repost',
                onPressed: onRepost,
                icon: Icon(
                  Icons.repeat_rounded,
                  color: isReposted
                      ? purplePrimary
                      : context.palette.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Share',
                onPressed: onShare,
                icon: Icon(
                  Icons.ios_share_rounded,
                  color: context.palette.textSecondary,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: isSaved ? 'Remove bookmark' : 'Bookmark',
                onPressed: onSave,
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isSaved
                      ? const Color(0xFFFFC107)
                      : context.palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Text(
            '${fmt(post.likesCount)} likes • ${fmt(post.commentsCount)} comments',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Divider(color: Color(0xFFF1F5F9), height: 20),

          // Comments (real)
          commentsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: purplePrimary,
                ),
              ),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Could not load comments',
                style: TextStyle(
                  color: context.palette.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
            data: (comments) {
              if (comments.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No comments yet. Be the first!',
                    style: TextStyle(
                      color: context.palette.textMuted,
                      fontSize: 12,
                    ),
                  ),
                );
              }
              final top = comments.take(3).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final c in top)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            radius: 16,
                            child: Icon(Icons.person, size: 16),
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
                                        c.displayNameOrUsername,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '• ${timeAgo(c.createdAt)}',
                                      style: TextStyle(
                                        color: context.palette.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  c.content,
                                  style: const TextStyle(
                                    color: Color(0xFF334155),
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      'Reply',
                                      style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    const Icon(
                                      Icons.favorite,
                                      color: purplePrimary,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${c.likesCount}',
                                      style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (comments.length > 3)
                    GestureDetector(
                      onTap: () => context.push('/post/${post.id}/comments'),
                      child: Text(
                        'View all ${fmt(post.commentsCount)} comments v',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Add Comment Input (real)
          Row(
            children: [
              const CircleAvatar(
                radius: 16,
                child: Icon(Icons.person, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: context.palette.background,
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: commentController,
                    onSubmitted: (_) => onComment(),
                    decoration: InputDecoration(
                      hintText: 'Add a comment...',
                      hintStyle: TextStyle(
                        color: context.palette.textMuted,
                        fontSize: 12,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: sending ? null : onComment,
                child: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: purplePrimary,
                        size: 22,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoPostCard extends StatelessWidget {
  const _NoPostCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.article_outlined,
              size: 48,
              color: context.palette.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'Post not found',
              style: TextStyle(
                color: Color(0xFF0F172A),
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
