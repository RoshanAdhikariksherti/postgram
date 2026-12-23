import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/effects/reaction_burst.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';
import 'package:postgram/features/comments/repositories/comment_repository.dart';
import 'package:postgram/features/feed/providers/feed_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:video_player/video_player.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';

import '../../../core/widgets/avatar_widget.dart';

const Color _ink = Color(0xFF181233);
const Color _sub = Color(0xFF8C86A3);
const Color _line = Color(0xFFEAE4F6);
const Color _page = Color(0xFFF7F5FC);

final _postBookmarkStateProvider = StreamProvider.family<bool, String>((
  ref,
  postId,
) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null) return Stream<bool>.value(false);
  return ref.watch(bookmarkRepositoryProvider).streamIsBookmarked(uid, postId);
});

/// Live post document so likes / comments / views / reposts stay current across
/// devices instead of being frozen at navigation time.
final _livePostProvider = StreamProvider.family<PostModel?, String>((ref, id) {
  return ref.watch(postRepositoryProvider).watchPost(id);
});

/// Real post detail: the post document plus its live comment thread.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.post});

  final PostModel post;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  late int _likes;
  late bool _liked;
  late bool _reposted;
  bool _saved = false;
  bool _liking = false;
  bool _sending = false;
  bool _saving = false;
  bool _reposting = false;
  int _mediaIndex = 0;

  PostModel get _post => widget.post;

  /// Live counters (likes / comments / views / reposts / saves) from Firestore;
  /// falls back to the static seed until the first snapshot arrives.
  PostModel? _live;
  PostModel get _data => _live ?? widget.post;

  @override
  void initState() {
    super.initState();
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final seed = widget.post;
    _likes = seed.likesCount;
    _liked = uid != null && seed.likedByUids.contains(uid);
    _reposted = uid != null && seed.repostedByUids.contains(uid);
    // Count this view once (best-effort, never blocks the screen).
    if (uid != null && uid != seed.authorUid) {
      unawaited(
        ref.read(postRepositoryProvider).incrementView(seed.id).catchError(
          (_) {},
        ),
      );
      // Feed-ranking event: a post open (spec §3). Counts toward CTR.
      ref.read(eventTrackerProvider).logAndFlush(
            FeedEventType.open,
            seed.id,
            'post',
          );
    }
  }

  /// Re-sync the optimistic like/repost flags and like count from a live
  /// snapshot, but never while a write is mid-flight (avoid clobbering the
  /// user's own pending action).
  void _syncFromLive(PostModel? live) {
    if (live == null || (!mounted)) return;
    setState(() => _live = live);
    if (_liking || _reposting) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final liked = uid != null && live.likedByUids.contains(uid);
    final reposted = uid != null && live.repostedByUids.contains(uid);
    if (liked != _liked || reposted != _reposted || live.likesCount != _likes) {
      setState(() {
        _liked = liked;
        _reposted = reposted;
        _likes = live.likesCount;
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  /// Double-tap on media always *likes* (never unlikes), matching Reels.
  Future<void> _doubleTapLike() async {
    unawaited(HapticFeedback.lightImpact());
    if (_liked) return;
    await _toggleLike();
  }

  Future<void> _toggleLike() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _liking) return;
    final wasLiked = _liked;
    final previousLikes = _likes;
    setState(() {
      _liking = true;
      _liked = !wasLiked;
      _likes += wasLiked ? -1 : 1;
    });
    try {
      final liked = await ref
          .read(postRepositoryProvider)
          .toggleLike(postId: _post.id, userId: uid);
      if (!mounted) return;
      final countDelta = liked == wasLiked
          ? 0
          : liked
          ? 1
          : -1;
      setState(() {
        _liked = liked;
        _likes = (previousLikes + countDelta).clamp(0, 1 << 31).toInt();
      });
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(_post.id, isLiked: liked);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _liked = wasLiked;
        _likes = previousLikes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the like')),
      );
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _sending) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(commentRepositoryProvider)
          .addComment(
            postId: _post.id,
            authorUid: user.uid,
            authorUsername: user.email?.split('@').first ?? 'user',
            authorDisplayName: user.displayName ?? 'User',
            authorPhotoUrl: user.photoURL,
            content: text,
          );
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(_post.id, commentCountDelta: 1);
      _commentController.clear();
      _commentFocus.unfocus();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comment could not be posted')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  List<String> get _images =>
      _post.mediaUrls.where((u) => u.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final isSaved =
        ref.watch(_postBookmarkStateProvider(_post.id)).valueOrNull ?? _saved;
    // Seed live counters directly for the current frame (no setState during
    // build), then stream subsequent changes through the listener.
    final liveNow = ref.read(_livePostProvider(_post.id)).valueOrNull;
    if (liveNow != null && !_liking && !_reposting) {
      _live = liveNow;
      final uid = ref.read(authRepositoryProvider).currentUser?.uid;
      _liked = uid != null && liveNow.likedByUids.contains(uid);
      _reposted = uid != null && liveNow.repostedByUids.contains(uid);
      _likes = liveNow.likesCount;
    }
    ref.listen(
      _livePostProvider(_post.id),
      (_, next) => _syncFromLive(next.valueOrNull),
    );
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink, size: 24),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const AppBarTitleWithLogo(
          child: Text(
            'Post',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _line),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                _header(),
                if (_post.videoUrl?.isNotEmpty ?? false)
                  _videoTile()
                else if (_images.isNotEmpty)
                  _imageCarousel(),
                _body(),
                _actions(isSaved: isSaved),
                const Divider(height: 1, color: _line),
                _comments(),
              ],
            ),
          ),
          _composer(),
        ],
      ),
    );
  }

  Widget _header() {
    final photo = _post.authorPhotoUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push('/profile/${_post.authorUid}'),
            child: AvatarWidget(
              photoUrl: photo,
              name: _post.displayNameOrUsername,
              radius: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/profile/${_post.authorUid}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _post.displayNameOrUsername,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                      if (_post.authorIsVerified) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: context.palette.brand,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    timeago.format(_post.createdAt, locale: 'en_short'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: _sub),
                  ),
                ],
              ),
            ),
          ),
          if (_post.location?.isNotEmpty ?? false)
            const Icon(Icons.place_outlined, size: 18, color: _sub),
        ],
      ),
    );
  }

  Widget _imageCarousel() {
    final images = _images;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: MediaQuery.sizeOf(context).width < 600 ? 4 / 5 : 1,
          child: GestureDetector(
            onDoubleTap: _doubleTapLike,
            child: ReactionBurst(
              active: _liked,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    itemCount: images.length,
                    onPageChanged: (index) =>
                        setState(() => _mediaIndex = index),
                    itemBuilder: (context, index) => CachedNetworkImage(
                      imageUrl: images[index],
                      fit: BoxFit.cover,
                      placeholder: (_, __) =>
                          Container(color: const Color(0xFFF2EEFB)),
                      errorWidget: (_, __, ___) => Container(
                        color: const Color(0xFFF2EEFB),
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: Color(0xFFB4A9CF),
                        ),
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_mediaIndex + 1}/${images.length}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoTile() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      child: GestureDetector(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.black,
          builder: (_) => _VideoSheet(url: _post.videoUrl!),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 9 / 16,
            child: Container(
              color: const Color(0xFF1B1526),
              child: const Center(
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 56,
                  color: Colors.white70,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_post.content.trim().isNotEmpty)
            Text(
              _post.content,
              style: const TextStyle(fontSize: 13.5, color: _ink, height: 1.45),
            ),
          if (_post.hashtags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _post.hashtags
                  .map(
                    (tag) => GestureDetector(
                      onTap: () => context.push(
                        '/hashtag/${Uri.encodeComponent(tag.replaceFirst('#', ''))}',
                      ),
                      child: Text(
                        tag.startsWith('#') ? tag : '#$tag',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.palette.brand,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (_post.location?.isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.place_outlined, size: 13, color: _sub),
                const SizedBox(width: 3),
                Text(
                  _post.location!,
                  style: const TextStyle(fontSize: 11.5, color: _sub),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            '$_likes likes · ${_data.commentsCount} comments · ${_data.viewsCount} views',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _sub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions({required bool isSaved}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: _liked ? 'Unlike' : 'Like',
            onPressed: _liking ? null : _toggleLike,
            icon: Icon(
              _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _liked ? const Color(0xFFE5484D) : _ink,
              size: 22,
            ),
          ),
          IconButton(
            tooltip: 'Comment',
            onPressed: () => _commentFocus.requestFocus(),
            icon: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: _ink,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: _reposted ? 'Undo repost' : 'Repost',
            onPressed: _toggleRepost,
            icon: Icon(
              Icons.repeat_rounded,
              color: _reposted ? context.palette.brand : _ink,
              size: 22,
            ),
          ),
          IconButton(
            tooltip: 'Share',
            onPressed: _sharePost,
            icon: const Icon(Icons.ios_share_rounded, color: _ink, size: 21),
          ),
          const Spacer(),
          IconButton(
            tooltip: isSaved ? 'Remove bookmark' : 'Bookmark',
            onPressed: _saving ? null : _toggleSave,
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isSaved ? const Color(0xFFFFC107) : _ink,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleSave() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(postRepositoryProvider)
          .toggleSave(postId: _post.id, userId: uid);
      if (!mounted) return;
      setState(() => _saved = saved);
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(_post.id, isSaved: saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Saved to your collection' : 'Bookmark removed',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save this post')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleRepost() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _reposting) return;
    setState(() => _reposting = true);
    try {
      final reposted = await ref
          .read(postRepositoryProvider)
          .toggleRepost(
            postId: _post.id,
            userId: user.uid,
            actorUsername: user.email?.split('@').first ?? '',
            actorDisplayName: user.displayName ?? 'User',
            actorPhotoUrl: user.photoURL,
          );
      if (!mounted) return;
      setState(() => _reposted = reposted);
      ref
          .read(latestPostsProvider.notifier)
          .updatePostActionState(_post.id, isReposted: reposted);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reposted ? 'Post reposted' : 'Repost removed')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not update repost')));
    } finally {
      if (mounted) setState(() => _reposting = false);
    }
  }

  Future<void> _sharePost() async {
    final postUrl =
        'https://postgram.app/post/${Uri.encodeComponent(_post.id)}';
    final text = _post.content.trim().isEmpty
        ? 'Check out this post on Postgram:\n$postUrl'
        : '${_post.content.trim()}\n\n$postUrl';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, title: 'Share Postgram post'),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the share sheet')),
      );
    }
  }

  Widget _comments() {
    return StreamBuilder<List<CommentModel>>(
      stream: ref
          .read(commentRepositoryProvider)
          .streamTopLevelComments(_post.id),
      builder: (context, snapshot) {
        final comments = snapshot.data ?? <CommentModel>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Text(
                'Comments (${comments.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            if (snapshot.connectionState == ConnectionState.waiting)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.brand,
                    ),
                  ),
                ),
              )
            else if (snapshot.hasError)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: Text(
                  'Comments load हुन सकेन।',
                  style: TextStyle(fontSize: 12, color: _sub),
                ),
              )
            else if (comments.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 22),
                child: Text(
                  'No comments yet. Be the first to comment.',
                  style: TextStyle(fontSize: 12.5, color: _sub),
                ),
              )
            else
              ...comments.map(_commentTile),
          ],
        );
      },
    );
  }

  Widget _commentTile(CommentModel comment) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarWidget(
            photoUrl: comment.authorPhotoUrl,
            name: comment.displayNameOrUsername,
            radius: 14,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        comment.displayNameOrUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      timeago.format(comment.createdAt, locale: 'en_short'),
                      style: const TextStyle(fontSize: 10.5, color: _sub),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  comment.content,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF3B3550),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    final photo = ref.watch(authRepositoryProvider).currentUser?.photoURL;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        border: const Border(top: BorderSide(color: _line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            AvatarWidget(photoUrl: photo, name: 'You', radius: 14),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _commentController,
                focusNode: _commentFocus,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendComment(),
                style: const TextStyle(fontSize: 12.5, color: _ink),
                decoration: InputDecoration(
                  hintText: 'Add a comment…',
                  hintStyle: const TextStyle(fontSize: 12.5, color: _sub),
                  filled: true,
                  fillColor: _page,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: _sending ? null : _sendComment,
              icon: _sending
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.palette.brand,
                      ),
                    )
                  : Icon(
                      Icons.send_rounded,
                      size: 20,
                      color: context.palette.brand,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoSheet extends StatefulWidget {
  const _VideoSheet({required this.url});

  final String url;

  @override
  State<_VideoSheet> createState() => _VideoSheetState();
}

class _VideoSheetState extends State<_VideoSheet> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          controller.play();
          controller.setLooping(true);
          setState(() {});
        })
        .catchError((Object _) {
          if (mounted) setState(() => _error = 'Video play हुन सकेन');
        });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return SafeArea(
      child: Container(
        color: context.palette.textPrimary,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_error != null)
              Text(
                _error!,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              )
            else if (controller == null || !controller.value.isInitialized)
              const CircularProgressIndicator(color: Colors.white)
            else
              AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
            if (controller != null && controller.value.isInitialized)
              Positioned(
                bottom: 16,
                child: GestureDetector(
                  onTap: () {
                    if (controller.value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }
                    setState(() {});
                  },
                  child: Icon(
                    controller.value.isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                    size: 44,
                    color: Colors.white70,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
