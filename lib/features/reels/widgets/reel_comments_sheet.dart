import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/widgets/reel_sound_widgets.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Opens the TikTok-style comments sheet. The returned future completes when
/// the sheet closes so callers can refresh the reel's comment count.
Future<void> showReelCommentsSheet(
  BuildContext context,
  String reelId, {
  bool allowComments = true,
  Future<void> Function(String route)? onNavigate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ReelCommentsSheet(
      reelId: reelId,
      allowComments: allowComments,
      onNavigate: onNavigate,
    ),
  );
}

class ReelCommentsSheet extends ConsumerStatefulWidget {
  const ReelCommentsSheet({
    super.key,
    required this.reelId,
    this.allowComments = true,
    this.onNavigate,
  });

  final String reelId;
  final bool allowComments;

  /// Optional pause-aware navigation supplied by the host screen (the feed
  /// pauses its video while another page is on top).
  final Future<void> Function(String route)? onNavigate;

  @override
  ConsumerState<ReelCommentsSheet> createState() => _ReelCommentsSheetState();
}

class _ReelCommentsSheetState extends ConsumerState<ReelCommentsSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  final Map<String, UserProfile> _profiles = {};
  final Set<String> _missingProfiles = {};
  final Set<String> _likedIds = {};
  final Set<String> _pendingLikes = {};
  final Set<String> _expandedReplies = {};
  final Set<String> _deleting = {};

  bool _enriching = false;
  bool _likesRequested = false;
  bool _reelLikeRequested = false;
  bool _reelLiked = false;
  bool _sending = false;

  String? _replyToId;
  String? _replyToUsername;

  String get _myUid => ref.read(authRepositoryProvider).currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _loadReelLike();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadReelLike() async {
    if (_reelLikeRequested) return;
    _reelLikeRequested = true;
    try {
      final liked = await ref
          .read(reelRepositoryProvider)
          .isLiked(widget.reelId);
      if (mounted) setState(() => _reelLiked = liked);
    } catch (_) {
      _reelLikeRequested = false;
    }
  }

  /// Resolves avatars/usernames for commenters, one fetch per user.
  Future<void> _enrich(List<ReelCommentModel> all) async {
    if (_enriching) return;
    final missing = <String>{};
    for (final comment in all) {
      final uid = comment.userId;
      if (uid.isEmpty ||
          _profiles.containsKey(uid) ||
          _missingProfiles.contains(uid)) {
        continue;
      }
      missing.add(uid);
    }
    if (missing.isEmpty) return;

    _enriching = true;
    try {
      final repo = ref.read(profileRepositoryProvider);
      final loaded = <String, UserProfile>{};
      final notFound = <String>{};
      for (final uid in missing) {
        try {
          final profile = await repo.getUserProfile(uid);
          if (profile == null) {
            notFound.add(uid);
          } else {
            loaded[uid] = profile;
          }
        } catch (_) {
          // Transient failure: keep the uid fallback and retry next build.
        }
      }
      if (!mounted || (loaded.isEmpty && notFound.isEmpty)) return;
      setState(() {
        _profiles.addAll(loaded);
        _missingProfiles.addAll(notFound);
      });
    } finally {
      _enriching = false;
    }
  }

  Future<void> _loadLikedIds(List<ReelCommentModel> all) async {
    if (_likesRequested) return;
    _likesRequested = true;
    try {
      final ids = await ref
          .read(reelRepositoryProvider)
          .getLikedCommentIds(all.map((c) => c.id));
      if (!mounted) return;
      setState(() => _likedIds.addAll(ids));
    } catch (_) {
      _likesRequested = false;
    }
  }

  String _usernameFor(String uid) {
    final name = _profiles[uid]?.username.trim() ?? '';
    if (name.isNotEmpty) return name;
    if (_missingProfiles.contains(uid)) return 'deleted_user';
    return 'user';
  }

  bool _isLiked(String commentId) =>
      _likedIds.contains(commentId) != _pendingLikes.contains(commentId);

  int _likeCount(ReelCommentModel comment) {
    final serverLiked = _likedIds.contains(comment.id);
    final shownLiked = _isLiked(comment.id);
    final delta = serverLiked == shownLiked ? 0 : (shownLiked ? 1 : -1);
    return math.max(0, comment.likes + delta);
  }

  Future<void> _openProfile(String uid) async {
    if (uid.trim().isEmpty) return;
    final route = '/profile/${Uri.encodeComponent(uid.trim())}';
    final navigate = widget.onNavigate;
    if (navigate != null) {
      await navigate(route);
    } else if (mounted) {
      context.push(route);
    }
  }

  void _startReply(ReelCommentModel comment) {
    setState(() {
      _replyToId = comment.id;
      _replyToUsername = _usernameFor(comment.userId);
    });
    _focusNode.requestFocus();
  }

  /// Opens the reel camera in video-reply mode: the reel plays side-by-side
  /// with a sticker of the comment, and the published reel links back here.
  Future<void> _startVideoReply(ReelCommentModel comment) async {
    if (_myUid.isEmpty) {
      _toast('Sign in to reply with a video.');
      return;
    }
    try {
      final reel = await ref
          .read(reelRepositoryProvider)
          .getReel(widget.reelId);
      if (reel == null || reel.videoUrl.trim().isEmpty) {
        _toast('This reel is no longer available.');
        return;
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      await context.push(
        '/reels/camera',
        extra: {
          'duetOfReelId': reel.id,
          'duetVideoUrl': reel.videoUrl,
          'replyToCommentId': comment.id,
          'replyCommentText': comment.text,
        },
      );
    } catch (_) {
      _toast('Could not open the video reply camera.');
    }
  }

  Future<void> _toggleCommentLike(ReelCommentModel comment) async {
    if (_pendingLikes.contains(comment.id) || _myUid.isEmpty) return;
    setState(() => _pendingLikes.add(comment.id));
    try {
      final liked = await ref
          .read(reelRepositoryProvider)
          .likeComment(comment.id);
      if (!mounted) return;
      setState(() {
        if (liked) {
          _likedIds.add(comment.id);
        } else {
          _likedIds.remove(comment.id);
        }
      });
    } catch (_) {
      _toast('Could not update like.');
    } finally {
      if (mounted) setState(() => _pendingLikes.remove(comment.id));
    }
  }

  Future<void> _toggleReelLike() async {
    if (_myUid.isEmpty) {
      _toast('Sign in to like reels.');
      return;
    }
    try {
      final liked = await ref
          .read(reelRepositoryProvider)
          .likeReel(widget.reelId);
      if (!mounted) return;
      setState(() => _reelLiked = liked);
      ref.read(reelFeedProvider.notifier).syncReel(widget.reelId);
      ref.invalidate(reelByIdProvider(widget.reelId));
    } catch (_) {
      _toast('Could not update like.');
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    if (_myUid.isEmpty) {
      _toast('Sign in to comment.');
      return;
    }
    setState(() => _sending = true);
    try {
      await ref
          .read(reelRepositoryProvider)
          .addComment(
            reelId: widget.reelId,
            text: text,
            parentCommentId: _replyToId,
          );
      final parentId = _replyToId;
      _controller.clear();
      if (!mounted) return;
      setState(() {
        _replyToId = null;
        _replyToUsername = null;
        if (parentId != null) _expandedReplies.add(parentId);
      });
      ref.invalidate(reelAllCommentsProvider(widget.reelId));
      ref.invalidate(reelCommentsProvider(widget.reelId));
      ref.read(reelFeedProvider.notifier).syncReel(widget.reelId);
      ref.invalidate(reelByIdProvider(widget.reelId));
    } catch (_) {
      _toast('Could not post comment.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmDelete(ReelCommentModel comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete comment?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting.add(comment.id));
    try {
      await ref.read(reelRepositoryProvider).deleteComment(comment.id);
      ref.invalidate(reelAllCommentsProvider(widget.reelId));
      ref.invalidate(reelCommentsProvider(widget.reelId));
      ref.read(reelFeedProvider.notifier).syncReel(widget.reelId);
      ref.invalidate(reelByIdProvider(widget.reelId));
      _toast('Comment deleted');
    } catch (_) {
      _toast('Could not delete comment.');
    } finally {
      if (mounted) setState(() => _deleting.remove(comment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final sheetHeight = math.min(
      screenHeight * 0.68,
      math.max(240.0, screenHeight - bottomInset - 48),
    );
    final commentsAsync = ref.watch(reelAllCommentsProvider(widget.reelId));

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: sheetHeight,
        child: Column(
          children: [
            const SizedBox(height: 9),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: commentsAsync.when(
                loading: () => _scaffold(
                  title: 'Comments',
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                error: (_, __) => _scaffold(
                  title: 'Comments',
                  child: _message(
                    icon: Icons.cloud_off_outlined,
                    text: 'Could not load comments',
                    actionLabel: 'Retry',
                    onAction: () =>
                        ref.invalidate(reelAllCommentsProvider(widget.reelId)),
                  ),
                ),
                data: (all) {
                  // Side effects: resolve commenter profiles + liked state.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _enrich(all);
                      _loadLikedIds(all);
                    }
                  });
                  final parents = all.where((c) => !c.isReply).toList();
                  final repliesByParent = <String, List<ReelCommentModel>>{};
                  for (final comment in all) {
                    if (!comment.isReply) continue;
                    final parentId = comment.parentCommentId;
                    if (parentId == null || parentId.isEmpty) continue;
                    (repliesByParent[parentId] ??= <ReelCommentModel>[]).add(
                      comment,
                    );
                  }
                  for (final replies in repliesByParent.values) {
                    replies.sort((a, b) => a.createdAt.compareTo(b.createdAt));
                  }
                  return _scaffold(
                    title: 'Comments · ${all.length}',
                    child: parents.isEmpty
                        ? _message(
                            icon: Icons.chat_bubble_outline_rounded,
                            text: 'No comments yet',
                            subtitle: 'Be the first to comment.',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            itemCount: parents.length,
                            itemBuilder: (context, index) {
                              final comment = parents[index];
                              return _commentTile(
                                comment,
                                replies:
                                    repliesByParent[comment.id] ??
                                    const <ReelCommentModel>[],
                              );
                            },
                          ),
                  );
                },
              ),
            ),
            if (widget.allowComments)
              _composer(palette)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Text(
                  'Comments are turned off for this reel.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textMuted, fontSize: 12.5),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _scaffold({required String title, required Widget child}) {
    final palette = context.palette;
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: Row(
            children: [
              const SizedBox(width: 48),
              Expanded(
                child: Center(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(
                  Icons.close_rounded,
                  color: palette.textSecondary,
                  size: 20,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Divider(height: 1, color: palette.border),
        Expanded(child: child),
      ],
    );
  }

  Widget _message({
    required IconData icon,
    required String text,
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: palette.textMuted),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textMuted, fontSize: 12.5),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _commentTile(
    ReelCommentModel comment, {
    required List<ReelCommentModel> replies,
  }) {
    final palette = context.palette;
    final profile = _profiles[comment.userId];
    final username = _usernameFor(comment.userId);
    final isMine = _myUid.isNotEmpty && comment.userId == _myUid;
    final expanded = _expandedReplies.contains(comment.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _openProfile(comment.userId),
            child: AvatarWidget(
              photoUrl: profile?.photoUrl,
              name: profile?.displayName ?? username,
              radius: 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: () => _openProfile(comment.userId),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (profile?.isVerified == true) ...[
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.verified_rounded,
                                size: 12,
                                color: Color(0xFF3EA6FF),
                              ),
                            ],
                            if (isMine) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.brandSoft,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  'You',
                                  style: TextStyle(
                                    color: palette.brand,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (isMine && !_deleting.contains(comment.id))
                      InkWell(
                        onTap: () => _confirmDelete(comment),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                GestureDetector(
                  onLongPress: isMine ? () => _confirmDelete(comment) : null,
                  child: Text(
                    comment.text,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 13.5,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      timeago.format(comment.createdAt, locale: 'en_short'),
                      style: TextStyle(color: palette.textMuted, fontSize: 11),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () => _startReply(comment),
                      child: Text(
                        'Reply',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    if (comment.videoReplyReelId != null)
                      GestureDetector(
                        onTap: () {
                          final route =
                              '/reels/${comment.videoReplyReelId}';
                          if (widget.onNavigate != null) {
                            widget.onNavigate!(route);
                          } else {
                            context.push(route);
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.videocam_rounded,
                              size: 13,
                              color: palette.brand,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Video reply',
                              style: TextStyle(
                                color: palette.brand,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      GestureDetector(
                        onTap: () => _startVideoReply(comment),
                        child: Icon(
                          Icons.videocam_outlined,
                          size: 14,
                          color: palette.textMuted,
                        ),
                      ),
                  ],
                ),
                if (replies.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => setState(() {
                      if (expanded) {
                        _expandedReplies.remove(comment.id);
                      } else {
                        _expandedReplies.add(comment.id);
                      }
                    }),
                    child: Text(
                      expanded
                          ? 'Hide replies'
                          : 'View ${replies.length} '
                                '${replies.length == 1 ? 'reply' : 'replies'}',
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (expanded) ...[
                    const SizedBox(height: 6),
                    for (final reply in replies) _replyTile(reply),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _likeButton(
            liked: _isLiked(comment.id),
            count: _likeCount(comment),
            onTap: () => _toggleCommentLike(comment),
            compact: false,
          ),
        ],
      ),
    );
  }

  Widget _replyTile(ReelCommentModel reply) {
    final palette = context.palette;
    final profile = _profiles[reply.userId];
    final username = _usernameFor(reply.userId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarWidget(
            photoUrl: profile?.photoUrl,
            name: profile?.displayName ?? username,
            radius: 12,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '@$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeago.format(reply.createdAt, locale: 'en_short'),
                      style: TextStyle(color: palette.textMuted, fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  reply.text,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _likeButton(
            liked: _isLiked(reply.id),
            count: _likeCount(reply),
            onTap: () => _toggleCommentLike(reply),
            compact: true,
          ),
        ],
      ),
    );
  }

  Widget _likeButton({
    required bool liked,
    required int count,
    required VoidCallback onTap,
    required bool compact,
  }) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          key: ValueKey('$liked-$count'),
          tween: Tween(begin: liked ? 0.7 : 1.0, end: 1.0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(
                liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: compact ? 14 : 17,
                color: liked ? const Color(0xFFFF4D6D) : palette.textMuted,
              ),
            ),
          ),
        ),
        Text(
          formatReelCount(count),
          style: TextStyle(
            color: palette.textMuted,
            fontSize: compact ? 9.5 : 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _composer(Palette palette) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyToId != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: palette.subtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Replying to @${_replyToUsername ?? 'user'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() {
                      _replyToId = null;
                      _replyToUsername = null;
                    }),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          Divider(height: 1, color: palette.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      hintText: _replyToId == null
                          ? 'Add a comment…'
                          : 'Reply to @${_replyToUsername ?? 'user'}…',
                      hintStyle: TextStyle(
                        color: palette.textMuted,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: palette.subtle,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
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
                  onPressed: _toggleReelLike,
                  icon: Icon(
                    _reelLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _reelLiked
                        ? const Color(0xFFFF4D6D)
                        : palette.textSecondary,
                    size: 22,
                  ),
                  tooltip: 'Like reel',
                ),
                IconButton(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.send_rounded,
                          color: palette.brand,
                          size: 22,
                        ),
                  tooltip: 'Send comment',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
