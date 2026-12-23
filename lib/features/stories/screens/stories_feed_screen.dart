import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:video_player/video_player.dart';

/// Stories Feed and Discovery Screen — real data via [activeStoriesProvider].
///
/// Story rail groups active stories by author; the featured card and the
/// 3-column grid use the latest active stories. Viewing a story marks it as
/// viewed against the real repository.
class StoriesFeedScreen extends ConsumerStatefulWidget {
  const StoriesFeedScreen({super.key});

  @override
  ConsumerState<StoriesFeedScreen> createState() => _StoriesFeedScreenState();
}

class _StoriesFeedScreenState extends ConsumerState<StoriesFeedScreen> {
  @override
  Widget build(BuildContext context) {
    final storiesAsync = ref.watch(activeStoriesProvider);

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
                  Flexible(
                    child: Text(
                      'Postgram',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.palette.brand,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.eco, color: context.palette.brandSoft, size: 16),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.camera_alt_outlined,
                      color: context.palette.textPrimary,
                      size: 24,
                    ),
                    onPressed: () => context.push('/stories/create'),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.notifications_none_outlined,
                      color: context.palette.textPrimary,
                      size: 24,
                    ),
                    onPressed: () => context.push('/notifications'),
                  ),
                ],
              ),
            ),

            // Stories Header (always visible)

            // Scrollable Content
            Expanded(
              child: storiesAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                    color: context.palette.brand,
                  ),
                ),
                error: (e, _) => _FeedError(
                  onRetry: () => ref.invalidate(activeStoriesProvider),
                ),
                data: (stories) {
                  final active = stories.where((s) => !s.isExpired).toList()
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                  if (active.isEmpty) return const _EmptyFeed();

                  final myUid = ref
                      .watch(authRepositoryProvider)
                      .currentUser
                      ?.uid;
                  final mine = active
                      .where((s) => s.authorUid == myUid)
                      .toList();
                  final others = active
                      .where((s) => s.authorUid != myUid)
                      .toList();

                  // Group others' stories by author for the rail.
                  final seen = <String>{};
                  final railAuthors = <StoryModel>[];
                  for (final s in others) {
                    if (seen.add(s.authorUid)) railAuthors.add(s);
                  }

                  final featured = active.first;
                  final gridStories = active.take(3).toList();

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Stories Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Stories',
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.push('/stories/discovery'),
                              child: Row(
                                children: [
                                  Text(
                                    'See All',
                                    style: TextStyle(
                                      color: context.palette.brand,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: context.palette.brand,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Story Avatars Horizontal Bar (real)
                        SizedBox(
                          height: 90,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: railAuthors.length + 1,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final isUser = index == 0;
                              final StoryModel? s = isUser
                                  ? null
                                  : railAuthors[index - 1];
                              final name = isUser
                                  ? 'Your Story'
                                  : s!.displayNameOrUsername;
                              final avatar = isUser
                                  ? null
                                  : (s!.authorPhotoUrl);

                              return GestureDetector(
                                onTap: () {
                                  if (isUser) {
                                    if (mine.isNotEmpty) {
                                      _openViewer(mine.first, mine);
                                    } else {
                                      context.push('/stories/new');
                                    }
                                  } else {
                                    final authorStories = others
                                        .where(
                                          (x) => x.authorUid == s!.authorUid,
                                        )
                                        .toList();
                                    _openViewer(
                                      authorStories.first,
                                      authorStories,
                                    );
                                  }
                                },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      alignment: Alignment.bottomRight,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(2.5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: isUser
                                                ? null
                                                : LinearGradient(
                                                    colors: [
                                                      context.palette.brand,
                                                      context.palette.brandSoft,
                                                    ],
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  ),
                                            border: isUser
                                                ? Border.all(
                                                    color:
                                                        context.palette.border,
                                                    width: 2,
                                                  )
                                                : null,
                                          ),
                                          child: CircleAvatar(
                                            radius: 26,
                                            backgroundImage: avatar != null
                                                ? NetworkImage(avatar)
                                                : null,
                                            child: avatar == null
                                                ? const Icon(
                                                    Icons.person,
                                                    size: 24,
                                                  )
                                                : null,
                                          ),
                                        ),
                                        if (isUser && mine.isEmpty)
                                          Positioned(
                                            bottom: 0,
                                            right: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: context.palette.brand,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.add,
                                                color: context.palette.onBrand,
                                                size: 14,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    SizedBox(
                                      width: 62,
                                      child: Text(
                                        name,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.textPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),

                        // "Stories For You" Header
                        Text(
                          'Stories For You',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Featured Big Story Card (real latest story)
                        _FeaturedStoryCard(
                          story: featured,
                          onTap: () => _openViewer(featured, active),
                        ),
                        const SizedBox(height: 16),

                        // 3-Column Stories Grid (real)
                        Row(
                          children: gridStories.map((story) {
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => _openViewer(story, active),
                                child: Container(
                                  height: 200,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    image:
                                        story.mediaType == StoryMediaType.video
                                        ? null
                                        : DecorationImage(
                                            image: NetworkImage(story.mediaUrl),
                                            fit: BoxFit.cover,
                                          ),
                                    color: context.palette.brandContainer,
                                  ),
                                  child: Stack(
                                    children: [
                                      Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.black.withValues(
                                                alpha: 0.4,
                                              ),
                                              Colors.transparent,
                                              Colors.black.withValues(
                                                alpha: 0.75,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(
                                                1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: context.palette.brand,
                                                shape: BoxShape.circle,
                                              ),
                                              child: CircleAvatar(
                                                radius: 12,
                                                backgroundImage:
                                                    story.authorPhotoUrl != null
                                                    ? NetworkImage(
                                                        story.authorPhotoUrl!,
                                                      )
                                                    : null,
                                                child:
                                                    story.authorPhotoUrl == null
                                                    ? const Icon(
                                                        Icons.person,
                                                        size: 12,
                                                      )
                                                    : null,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    story.displayNameOrUsername,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                  Text(
                                                    _timeAgo(story.createdAt),
                                                    style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 8,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (story.caption != null &&
                                          story.caption!.isNotEmpty)
                                        Positioned(
                                          left: 8,
                                          right: 8,
                                          bottom: 8,
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  story.caption!,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                width: 24,
                                                height: 24,
                                                decoration: BoxDecoration(
                                                  color: context.palette.brand,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.play_arrow_rounded,
                                                  color: Colors.white,
                                                  size: 16,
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
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Bottom Navigation Bar
            const PostgramNavHost(activeIndex: 0),
          ],
        ),
      ),
    );
  }

  void _openViewer(StoryModel story, List<StoryModel> all) {
    // Mark viewed against the real repository.
    final myUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (myUid != null) {
      ref.read(storiesRepositoryProvider).markStoryAsViewed(story.id, myUid);
    }
    showDialog(
      context: context,
      builder: (_) => _StoryViewerDialog(story: story),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}

class _FeaturedStoryCard extends StatelessWidget {
  final StoryModel story;
  final VoidCallback onTap;

  const _FeaturedStoryCard({required this.story, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 290,
          width: double.infinity,
          decoration: BoxDecoration(
            color: context.palette.brandContainer,
            image: story.mediaType == StoryMediaType.video
                ? null
                : DecorationImage(
                    image: NetworkImage(story.mediaUrl),
                    fit: BoxFit.cover,
                  ),
          ),
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.transparent,
                      context.palette.brand.withValues(alpha: 0.8),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.palette.surface,
                      ),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundImage: story.authorPhotoUrl != null
                            ? NetworkImage(story.authorPhotoUrl!)
                            : null,
                        child: story.authorPhotoUrl == null
                            ? const Icon(Icons.person, size: 18)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            story.displayNameOrUsername,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            story.caption ?? 'Story',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.more_horiz, color: Colors.white),
                  ],
                ),
              ),
              if (story.mediaType == StoryMediaType.video)
                Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.palette.brand,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 28,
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

/// Full-screen story viewer supporting both images and video playback.
class _StoryViewerDialog extends StatefulWidget {
  final StoryModel story;

  const _StoryViewerDialog({required this.story});

  @override
  State<_StoryViewerDialog> createState() => _StoryViewerDialogState();
}

class _StoryViewerDialogState extends State<_StoryViewerDialog> {
  VideoPlayerController? _videoController;
  bool _videoReady = false;
  bool _videoError = false;

  @override
  void initState() {
    super.initState();
    if (widget.story.mediaType == StoryMediaType.video &&
        widget.story.mediaUrl.isNotEmpty) {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(widget.story.mediaUrl));
      _videoController = controller;
      controller.setLooping(true);
      controller.initialize().then((_) {
        if (!mounted) return;
        setState(() => _videoReady = true);
        controller.play();
      }).catchError((_) {
        if (mounted) setState(() => _videoError = true);
      });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Widget _buildVideoBody() {
    if (_videoError) {
      return const Center(
        child: Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 64),
      );
    }
    final controller = _videoController;
    if (controller == null || !_videoReady) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return GestureDetector(
      onTap: () {
        setState(() {
          controller.value.isPlaying ? controller.pause() : controller.play();
        });
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          if (!controller.value.isPlaying)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Colors.black45,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  color: Colors.white, size: 42),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned.fill(
            child: story.mediaType == StoryMediaType.video
                ? _buildVideoBody()
                : CachedNetworkImage(
                    imageUrl: story.mediaUrl,
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => const Center(
                      child: Icon(
                        Icons.broken_image,
                        color: Colors.white54,
                        size: 64,
                      ),
                    ),
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Back arrow (top-left) for easy exit.
                  IconButton(
                    onPressed: () => Navigator.of(context).canPop()
                        ? Navigator.of(context).pop()
                        : context.go('/home'),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.35),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, size: 24),
                  ),
                  const SizedBox(width: 4),
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: story.authorPhotoUrl != null
                        ? NetworkImage(story.authorPhotoUrl!)
                        : null,
                    child: story.authorPhotoUrl == null
                        ? const Icon(Icons.person, size: 18)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          story.displayNameOrUsername,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _timeAgo(story.createdAt),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                       ],
                     ),
                   ),
                 ],
               ),
             ),
           ),
          if (story.caption != null && story.caption!.isNotEmpty)
            Positioned(
              left: 16,
              right: 16,
              bottom: 32,
              child: Text(
                story.caption!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
        ],
      ),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}

class _FeedError extends StatelessWidget {
  final VoidCallback onRetry;

  const _FeedError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off, size: 56, color: context.palette.textMuted),
          const SizedBox(height: 12),
          Text(
            'Could not load stories',
            style: TextStyle(color: context.palette.textPrimary),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: context.palette.onBrand,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, size: 56, color: context.palette.brandSoft),
          const SizedBox(height: 12),
          Text(
            'No stories yet',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Share your first moment with friends',
            style: TextStyle(color: context.palette.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => context.push('/stories/create'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: context.palette.onBrand,
            ),
            icon: const Icon(Icons.add_a_photo, size: 18),
            label: const Text('Create Story'),
          ),
        ],
      ),
    );
  }
}
