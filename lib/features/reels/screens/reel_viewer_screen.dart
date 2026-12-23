import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/responsive_layout.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';
import 'package:share_plus/share_plus.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Real single-reel viewer backed by [reelByIdProvider] +
/// [relatedReelsProvider], with live like/save/follow/comment actions.
class ReelViewerScreen extends ConsumerStatefulWidget {
  final String reelId;

  const ReelViewerScreen({super.key, required this.reelId});

  @override
  ConsumerState<ReelViewerScreen> createState() => _ReelViewerScreenState();
}

class _ReelViewerScreenState extends ConsumerState<ReelViewerScreen> {
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      // Count a view against the real counter.
      ref.read(reelRepositoryProvider).incrementViewCount(widget.reelId);
    });
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  Future<void> _toggleFollow(ReelModel reel, bool currentlyFollowing) async {
    final uid = reel.creatorId;
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (_followBusy || uid.isEmpty || currentUid.isEmpty) return;
    setState(() => _followBusy = true);
    try {
      final repo = ref.read(followRepositoryProvider);
      if (currentlyFollowing) {
        await repo.unfollowUser(currentUid: currentUid, targetUid: uid);
      } else {
        final isPrivate = reel.creator?.isPrivate ?? false;
        await repo.followUser(
          currentUid: currentUid,
          targetUid: uid,
          isTargetPrivate: isPrivate,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update follow. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  void _openComments(ReelModel reel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReelCommentsSheet(reelId: reel.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reelAsync = ref.watch(reelByIdProvider(widget.reelId));

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: context.palette.textPrimary,
            size: 24,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/reels'),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Reel',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.more_horiz,
              color: context.palette.textPrimary,
              size: 22,
            ),
            onPressed: _showReelMenu,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: context.palette.border),
        ),
      ),
      body: ResponsiveLayout(
        mobile: reelAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _ErrorRetry(
            message: 'Could not load this reel.',
            onRetry: () => ref.invalidate(reelByIdProvider(widget.reelId)),
          ),
          data: (reel) {
            if (reel == null) {
              return _ErrorRetry(
                message: 'This reel is no longer available.',
                onRetry: () => ref.invalidate(reelByIdProvider(widget.reelId)),
              );
            }
            return _ReelBody(
              reel: reel,
              fmt: _fmt,
              onFollow: (currentlyFollowing) =>
                  _toggleFollow(reel, currentlyFollowing),
              onComment: () => _openComments(reel),
            );
          },
        ),
      ),
    );
  }

  void _showReelMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.flag_outlined, color: context.palette.brand),
              title: const Text('Report reel'),
              onTap: () {
                Navigator.pop(ctx);
                _reportReel();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reportReel() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Report reel'),
        children:
            [
                  'Spam',
                  'Harassment or bullying',
                  'Hate speech',
                  'Nudity or sexual content',
                  'Misinformation',
                  'Something else',
                ]
                .map(
                  (reason) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialogContext, reason),
                    child: Text(reason),
                  ),
                )
                .toList(),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await ref
          .read(reelRepositoryProvider)
          .reportReel(reelId: widget.reelId, reason: reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted for review.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not submit report. Try again.')),
        );
      }
    }
  }
}

final _reelViewerFollowingProvider = StreamProvider.autoDispose
    .family<bool, ({String currentUid, String targetUid})>((ref, key) {
  if (key.currentUid.isEmpty ||
      key.targetUid.isEmpty ||
      key.currentUid == key.targetUid) {
    return Stream.value(false);
  }
  return ref
      .watch(followRepositoryProvider)
      .isFollowingStream(key.currentUid, key.targetUid);
});

class _ReelBody extends ConsumerWidget {
  final ReelModel reel;
  final String Function(int) fmt;
  final void Function(bool currentlyFollowing) onFollow;
  final VoidCallback onComment;

  const _ReelBody({
    required this.reel,
    required this.fmt,
    required this.onFollow,
    required this.onComment,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final isMine = myUid == reel.creatorId;
    final related = ref.watch(relatedReelsProvider(reel.id));
    // Live bookmark state from reel_saves — the same source the reels feed and
    // bookmarks screen use, so the save button stays in sync in real time.
    final liveSavedIds =
        ref.watch(savedReelIdsProvider).valueOrNull ?? const <String>{};
    final isSaved = liveSavedIds.isEmpty
        ? reel.isSaved
        : liveSavedIds.contains(reel.id);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Reel Card Container
          Container(
            decoration: BoxDecoration(
              color: context.palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.palette.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Video Thumbnail / Player Preview (side-by-side for duets)
                _ReelHeroVideo(
                  url: reel.videoUrl,
                  thumbnailUrl: reel.thumbnailUrl ?? reel.coverImageUrl,
                  fallbackDuration: reel.duration,
                  duetSourceUrl: reel.isDuet
                      ? ref
                            .watch(duetSourceReelProvider(reel.duetOfReelId!))
                            .valueOrNull
                            ?.videoUrl
                      : null,
                ),

                // Creator Info & Caption Details
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // User Profile Row
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundImage:
                                reel.creator?.profileImageUrl != null
                                ? NetworkImage(reel.creator!.profileImageUrl!)
                                : null,
                            child: reel.creator?.profileImageUrl == null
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
                                        reel.creator?.displayNameOrUsername ??
                                            reel.creatorId,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.verified,
                                      color: Colors.blueAccent,
                                      size: 14,
                                    ),
                                  ],
                                ),
                                if (reel.location != null &&
                                    reel.location!.isNotEmpty)
                                  Text(
                                    reel.location!,
                                    style: TextStyle(
                                      color: context.palette.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (!isMine && myUid != null)
                            Builder(
                              builder: (context) {
                                final isFollowing = ref
                                        .watch(
                                          _reelViewerFollowingProvider((
                                            currentUid: myUid,
                                            targetUid: reel.creatorId,
                                          )),
                                        )
                                        .valueOrNull ??
                                    false;
                                return GestureDetector(
                                  onTap: () => onFollow(isFollowing),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isFollowing
                                          ? context.palette.surface
                                          : context.palette.brand,
                                      borderRadius: BorderRadius.circular(16),
                                      border: isFollowing
                                          ? Border.all(
                                              color: context.palette.border,
                                            )
                                          : null,
                                    ),
                                    child: Text(
                                      isFollowing ? 'Following' : 'Follow',
                                      style: TextStyle(
                                        color: isFollowing
                                            ? context.palette.textPrimary
                                            : Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Caption with Hashtags
                      RichText(
                        text: TextSpan(
                          style: TextStyle(
                            fontSize: 13.5,
                            color: context.palette.textPrimary,
                          ),
                          children: [
                            TextSpan(text: '${reel.caption} '),
                            if (reel.hashtags.isNotEmpty)
                              TextSpan(
                                text: reel.hashtags
                                    .map((h) => h.startsWith('#') ? h : '#$h')
                                    .join(' '),
                                style: TextStyle(
                                  color: context.palette.brand,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Social Stats Counters Row (Like, Comment, Share, Bookmark)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatButton(
                            icon: reel.isLiked
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: reel.isLiked
                                ? Colors.red
                                : context.palette.textMuted,
                            label: fmt(reel.likes),
                            onTap: () async {
                              await ref
                                  .read(reelRepositoryProvider)
                                  .likeReel(reel.id);
                              ref.invalidate(reelByIdProvider(reel.id));
                            },
                          ),
                          _StatButton(
                            icon: Icons.chat_bubble_outline,
                            color: context.palette.textMuted,
                            label: fmt(reel.comments),
                            onTap: onComment,
                          ),
                          _StatButton(
                            icon: Icons.share_outlined,
                            color: context.palette.textMuted,
                            label: fmt(reel.shares),
                            onTap: () async {
                              final url =
                                  'https://postgram.app/reels/${Uri.encodeComponent(reel.id)}';
                              final shareText = reel.caption.trim().isEmpty
                                  ? 'Watch this reel on Postgram:\n$url'
                                  : '${reel.caption.trim()}\n\n$url';
                              try {
                                await SharePlus.instance.share(
                                  ShareParams(
                                    text: shareText,
                                    title: 'Share reel',
                                  ),
                                );
                              } catch (_) {
                                // Share sheet unavailable; still count intent.
                              }
                              await ref
                                  .read(reelRepositoryProvider)
                                  .incrementShareCount(reel.id);
                              ref.invalidate(reelByIdProvider(reel.id));
                            },
                          ),
                          _StatButton(
                            icon: isSaved
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                            color: isSaved
                                ? context.palette.brand
                                : context.palette.textMuted,
                            label: fmt(reel.saves),
                            onTap: () async {
                              await ref
                                  .read(reelRepositoryProvider)
                                  .saveReel(reel.id);
                              ref.invalidate(reelByIdProvider(reel.id));
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Audio Track Card Tile
                      if (reel.musicName != null && reel.musicName!.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            final sound = ReelSound.fromReel(reel);
                            context.push(
                              '/reels/sound/${Uri.encodeComponent(sound.id)}',
                              extra: sound,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: context.palette.subtle,
                              borderRadius: BorderRadius.circular(14),
                            ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  color: context.palette.brand.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: reel.thumbnailUrl?.isNotEmpty == true
                                      ? Image.network(
                                          reel.thumbnailUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                                Icons.music_note,
                                                size: 20,
                                              ),
                                        )
                                      : const Icon(Icons.music_note, size: 20),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reel.musicName!,
                                      style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      reel.musicArtist ?? 'Original audio',
                                      style: TextStyle(
                                        color: context.palette.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: context.palette.textMuted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // More Reels Section Header
          Row(
            children: [
              Text(
                'More Reels',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => context.go('/reels'),
                child: Text(
                  'See All >',
                  style: TextStyle(
                    color: context.palette.brand,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Horizontal More Reels Grid List (real related reels)
          related.when(
            loading: () => const SizedBox(
              height: 140,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            error: (e, _) => SizedBox(
              height: 80,
              child: Center(
                child: Text(
                  'Could not load more reels',
                  style: TextStyle(
                    color: context.palette.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            data: (reels) {
              final more = reels.where((r) => r.id != reel.id).toList();
              if (more.isEmpty) {
                return SizedBox(
                  height: 80,
                  child: Center(
                    child: Text(
                      'No more reels right now',
                      style: TextStyle(
                        color: context.palette.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              }
              return SizedBox(
                height: 140,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: more.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final r = more[index];
                    final thumbnailUrl = r.thumbnailUrl ?? r.coverImageUrl;
                    return GestureDetector(
                      onTap: () => context.push('/reels/${r.id}'),
                      child: Container(
                        width: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: context.palette.elevated,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (thumbnailUrl?.isNotEmpty == true)
                                Image.network(
                                  thumbnailUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(
                                      Icons.videocam_outlined,
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              else
                                const Center(
                                  child: Icon(
                                    Icons.videocam_outlined,
                                    color: Colors.white70,
                                  ),
                                ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.75),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Spacer(),
                                    Text(
                                      r.caption.length > 28
                                          ? '${r.caption.substring(0, 28)}…'
                                          : r.caption,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${r.duration ~/ 60}:${(r.duration % 60).toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ReelHeroVideo extends StatefulWidget {
  const _ReelHeroVideo({
    required this.url,
    required this.fallbackDuration,
    this.thumbnailUrl,
    this.duetSourceUrl,
  });

  final String url;
  final String? thumbnailUrl;
  final int fallbackDuration;

  /// Duet: video URL of the source reel rendered side-by-side with this one.
  final String? duetSourceUrl;

  @override
  State<_ReelHeroVideo> createState() => _ReelHeroVideoState();
}

class _ReelHeroVideoState extends State<_ReelHeroVideo> {
  VideoPlayerController? _controller;
  int _requestId = 0;
  bool _failed = false;

  /// Duet source controller (left pane of a TikTok-style duet layout).
  VideoPlayerController? _duetSourceController;

  @override
  void initState() {
    super.initState();
    _initialize();
    _syncDuetSource();
  }

  @override
  void didUpdateWidget(covariant _ReelHeroVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _failed = false;
      _initialize();
    }
    if (oldWidget.duetSourceUrl != widget.duetSourceUrl) {
      _syncDuetSource();
    }
  }

  @override
  void dispose() {
    _requestId++;
    _controller?.dispose();
    _duetSourceController?.dispose();
    super.dispose();
  }

  Future<void> _syncDuetSource() async {
    final url = widget.duetSourceUrl?.trim() ?? '';
    if (url.isEmpty) {
      final old = _duetSourceController;
      _duetSourceController = null;
      await old?.dispose();
      if (mounted) setState(() {});
      return;
    }
    final requestId = _requestId;
    final old = _duetSourceController;
    _duetSourceController = null;
    await old?.dispose();
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(1);
      if (!mounted || requestId != _requestId) {
        await controller.dispose();
        return;
      }
      // Only auto-play alongside the main video when it is already playing.
      if (_controller?.value.isPlaying ?? false) {
        await controller.play();
      }
      _duetSourceController = controller;
      setState(() {});
    } catch (_) {
      // Fall back to the solo layout.
    }
  }

  Future<void> _initialize() async {
    if (widget.url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    final requestId = ++_requestId;
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || requestId != _requestId) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      setState(() {});
    } catch (_) {
      if (mounted && requestId == _requestId) setState(() => _failed = true);
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
      await _duetSourceController?.pause();
    } else {
      await controller.play();
      await _duetSourceController?.play();
    }
    if (mounted) setState(() {});
  }

  /// Full-bleed solo video, or the side-by-side duet layout (source left).
  Widget _videoStage(VideoPlayerController controller) {
    Widget solo = FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: controller.value.size.width,
        height: controller.value.size.height,
        child: VideoPlayer(controller),
      ),
    );
    final duetController = _duetSourceController;
    if (duetController == null || !duetController.value.isInitialized) {
      return solo;
    }
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: duetController.value.size.width,
              height: duetController.value.size.height,
              child: VideoPlayer(duetController),
            ),
          ),
        ),
        Expanded(
          child: Padding(padding: const EdgeInsets.only(left: 2), child: solo),
        ),
      ],
    );
  }

  Future<void> _retry() async {
    await _controller?.dispose();
    _controller = null;
    if (mounted) setState(() => _failed = false);
    await _initialize();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller?.value.isInitialized == true;
    final duration = ready
        ? controller!.value.duration.inSeconds
        : widget.fallbackDuration;
    final video = ready
        ? _videoStage(controller!)
        : widget.thumbnailUrl?.isNotEmpty == true
        ? Image.network(
            widget.thumbnailUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => ColoredBox(
              color: Colors.black12,
              child: Icon(
                Icons.videocam,
                size: 56,
                color: context.palette.textMuted,
              ),
            ),
          )
        : ColoredBox(
            color: Colors.black12,
            child: Icon(
              Icons.videocam,
              size: 56,
              color: context.palette.textMuted,
            ),
          );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: SizedBox(
        width: double.infinity,
        height: (MediaQuery.sizeOf(context).height * 0.38).clamp(280.0, 400.0),
        child: GestureDetector(
          onTap: ready ? _togglePlayback : (_failed ? _retry : null),
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              video,
              if (!ready && !_failed)
                const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              if (_failed)
                const Center(
                  child: Text(
                    'Video unavailable · tap to retry',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              if (ready && !controller!.value.isPlaying)
                Center(
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                ),
              if (duration > 0)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.textSecondary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${duration ~/ 60}:${(duration % 60).toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),
              if (ready)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: VideoProgressIndicator(
                    controller!,
                    allowScrubbing: true,
                    colors: VideoProgressColors(
                      playedColor: context.palette.brand,
                      bufferedColor: Colors.white54,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorRetry({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.videocam_off, size: 56, color: context.palette.textMuted),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(color: context.palette.textPrimary, fontSize: 14),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// Opens the reel comments sheet (shared by the viewer and the feed rail).
void showReelCommentsSheet(BuildContext context, String reelId) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReelCommentsSheet(reelId: reelId),
  );
}

/// Real comments sheet for a reel (list + composer).
class _ReelCommentsSheet extends ConsumerStatefulWidget {
  final String reelId;

  const _ReelCommentsSheet({required this.reelId});

  @override
  ConsumerState<_ReelCommentsSheet> createState() => _ReelCommentsSheetState();
}

class _ReelCommentsSheetState extends ConsumerState<_ReelCommentsSheet> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(reelRepositoryProvider)
          .addComment(reelId: widget.reelId, text: text);
      _controller.clear();
      ref.invalidate(reelCommentsProvider(widget.reelId));
      ref.invalidate(reelByIdProvider(widget.reelId));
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

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(reelCommentsProvider(widget.reelId));
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.62,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Comments',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: comments.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                error: (e, _) => Center(
                  child: Text(
                    'Could not load comments',
                    style: TextStyle(color: context.palette.textMuted),
                  ),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return Center(
                      child: Text(
                        'No comments yet. Be the first!',
                        style: TextStyle(color: context.palette.textMuted),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const Divider(height: 16),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return Row(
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
                                Text(
                                  c.userId,
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  c.text,
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            children: [
                              Icon(
                                Icons.favorite_border,
                                size: 15,
                                color: context.palette.textMuted,
                              ),
                              Text(
                                '${c.likes}',
                                style: TextStyle(
                                  color: context.palette.textMuted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Add a comment…',
                          hintStyle: TextStyle(
                            color: context.palette.textMuted,
                          ),
                          filled: true,
                          fillColor: context.palette.background,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(
                              color: context.palette.border,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                              color: context.palette.brand,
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

class _StatButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _StatButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: context.palette.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
