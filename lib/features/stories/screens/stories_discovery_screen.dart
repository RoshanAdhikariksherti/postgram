import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/models/story_group.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/stories/story_navigation.dart';
import 'package:postgram/features/stories/widgets/story_rail.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:video_player/video_player.dart';

/// Live, author-grouped destination for discovering active stories.
class StoriesDiscoveryScreen extends ConsumerWidget {
  const StoriesDiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final storiesAsync = ref.watch(activeStoriesProvider);
    final user = ref.watch(authStateProvider).valueOrNull;
    final currentUserName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : (user?.email?.isNotEmpty == true
              ? user!.email!.split('@').first
              : 'Postgram User');

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Stories',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Live moments from your community',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Create a story',
            color: palette.textPrimary,
            icon: const Icon(Icons.add_box_outlined),
            onPressed: () => context.push('/stories/create'),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        color: context.palette.brand,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: DesignTokens.space8),
                    child: storiesAsync.when(
                      loading: () => _buildLoading(
                        context,
                        user?.uid,
                        currentUserName,
                        user?.photoURL,
                      ),
                      error: (error, stack) => _buildError(context, ref),
                      data: (stories) => _buildStories(
                        context,
                        ref,
                        stories,
                        user?.uid,
                        currentUserName,
                        user?.photoURL,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 0),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(activeStoriesProvider);
    try {
      await ref.read(activeStoriesProvider.future);
    } catch (_) {
      // The stream's error state provides inline feedback and a retry action.
    }
  }

  Widget _buildLoading(
    BuildContext context,
    String? currentUserId,
    String currentUserName,
    String? currentUserPhotoUrl,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeader(title: 'Live stories'),
        StoryRail(
          stories: const <StoryModel>[],
          currentUserId: currentUserId,
          currentUserName: currentUserName,
          currentUserPhotoUrl: currentUserPhotoUrl,
          isLoading: true,
          onCreateStory: () => context.push('/stories/create'),
          onOpenStory: (_) {},
        ),
        const _SectionHeader(title: 'Featured stories'),
        SizedBox(
          height: 330,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
            ),
            itemCount: 3,
            separatorBuilder: (context, index) =>
                const SizedBox(width: DesignTokens.space4),
            itemBuilder: (context, index) => const _FeaturedCardSkeleton(),
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: palette.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cloud_off_outlined,
              size: 34,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: DesignTokens.space5),
          Text(
            "Stories couldn't load",
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: DesignTokens.space2),
          Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: DesignTokens.space6),
          FilledButton.icon(
            onPressed: () => ref.invalidate(activeStoriesProvider),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
              minimumSize: const Size(140, 48),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
          const SizedBox(height: DesignTokens.space2),
          TextButton.icon(
            onPressed: () => context.push('/stories/create'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create a story'),
          ),
        ],
      ),
    );
  }

  Widget _buildStories(
    BuildContext context,
    WidgetRef ref,
    List<StoryModel> stories,
    String? currentUserId,
    String currentUserName,
    String? currentUserPhotoUrl,
  ) {
    final groups = orderStoryGroups(
      groupStoriesByAuthor(stories),
      currentUserId,
    );
    final featuredGroups = groups
        .where((group) => group.authorUid != currentUserId)
        .toList(growable: false);
    final cards = featuredGroups.isEmpty ? groups : featuredGroups;
    final cardWidth = (MediaQuery.sizeOf(context).width * 0.72).clamp(
      248.0,
      320.0,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Live stories',
          trailing: groups.isEmpty
              ? null
              : '${groups.length} ${groups.length == 1 ? 'author' : 'authors'}',
        ),
        StoryRail(
          stories: stories,
          currentUserId: currentUserId,
          currentUserName: currentUserName,
          currentUserPhotoUrl: currentUserPhotoUrl,
          onRetry: () => ref.invalidate(activeStoriesProvider),
          onCreateStory: () => context.push('/stories/create'),
          onOpenStory: (story) =>
              openStoryViewer(context, storyId: story.id, story: story),
        ),
        if (groups.isEmpty)
          _EmptyStories(onCreateStory: () => context.push('/stories/create'))
        else ...[
          const SizedBox(height: DesignTokens.space6),
          const _SectionHeader(title: 'Featured stories'),
          SizedBox(
            height: 330,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
              ),
              itemCount: cards.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(width: DesignTokens.space4),
              itemBuilder: (_, index) {
                final group = cards[index];
                return SizedBox(
                  width: cardWidth,
                  child: _FeaturedStoryCard(
                    group: group,
                    onTap: () => openStoryViewer(
                      context,
                      storyId: group.latest.id,
                      story: group.latest,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: DesignTokens.space6),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space4,
        DesignTokens.space5,
        DesignTokens.space4,
        DesignTokens.space3,
      ),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          if (trailing != null)
            Text(
              trailing!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
        ],
      ),
    );
  }
}

class _EmptyStories extends StatelessWidget {
  const _EmptyStories({required this.onCreateStory});

  final VoidCallback onCreateStory;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space6,
        DesignTokens.space10,
        DesignTokens.space6,
        DesignTokens.space8,
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              gradient: PostgramColors.primaryGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_outlined,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(height: DesignTokens.space6),
          Text(
            'No stories yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: DesignTokens.space2),
          Text(
            'Share a photo, a thought, or a little moment.\nYour story stays live for 24 hours.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: DesignTokens.space6),
          FilledButton.icon(
            onPressed: onCreateStory,
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
              minimumSize: const Size(176, 48),
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create your story'),
          ),
        ],
      ),
    );
  }
}

class _FeaturedStoryCard extends StatelessWidget {
  const _FeaturedStoryCard({required this.group, required this.onTap});

  final StoryGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final story = group.latest;
    final caption = story.caption?.trim();

    return Semantics(
      button: true,
      label: 'Open story from ${story.authorDisplayName}',
      child: Material(
        color: Palette.of(context).card,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 330,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (story.mediaType == StoryMediaType.video)
                  _StoryVideoThumbnail(story: story)
                else
                  Hero(
                    tag: 'story-media-${story.id}',
                    child: _StoryImage(story: story),
                  ),
                const Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black54,
                            Colors.black87,
                          ],
                          stops: [0.35, 0.65, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  top: DesignTokens.space4,
                  left: DesignTokens.space4,
                  child: _CardPill(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Featured',
                  ),
                ),
                Positioned(
                  top: DesignTokens.space4,
                  right: DesignTokens.space4,
                  child: _CardPill(
                    icon: Icons.layers_outlined,
                    label: '${group.stories.length}',
                  ),
                ),
                Positioned(
                  left: DesignTokens.space5,
                  right: DesignTokens.space5,
                  bottom: DesignTokens.space5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          AvatarWidget(
                            photoUrl: story.authorPhotoUrl,
                            name: story.authorDisplayName,
                            radius: 19,
                          ),
                          const SizedBox(width: DesignTokens.space3),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  story.displayNameOrUsername,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                Text(
                                  _timeAgo(story.createdAt),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (caption != null && caption.isNotEmpty) ...[
                        const SizedBox(height: DesignTokens.space3),
                        Text(
                          caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: Colors.white, height: 1.35),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryImage extends StatelessWidget {
  const _StoryImage({required this.story});

  final StoryModel story;

  @override
  Widget build(BuildContext context) {
    if (story.mediaUrl.isEmpty) return const _StoryImageFallback();

    return CachedNetworkImage(
      imageUrl: story.mediaUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) => const _StoryImageFallback(),
      errorWidget: (context, url, error) => const _StoryImageFallback(),
    );
  }
}

class _StoryVideoThumbnail extends StatefulWidget {
  const _StoryVideoThumbnail({required this.story});

  final StoryModel story;

  @override
  State<_StoryVideoThumbnail> createState() => _StoryVideoThumbnailState();
}

class _StoryVideoThumbnailState extends State<_StoryVideoThumbnail> {
  late final VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.story.mediaUrl),
    );
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.setVolume(0);
      await _controller.initialize();
      await _controller.seekTo(Duration.zero);
      if (!mounted) return;
      setState(() => _isInitialized = true);
    } catch (_) {
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.story.mediaUrl.isEmpty || _hasFailed) {
      return const DecoratedBox(
        decoration: BoxDecoration(gradient: PostgramColors.primaryGradient),
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: Colors.white70,
            size: 42,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_isInitialized)
          Center(
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio > 0
                  ? _controller.value.aspectRatio
                  : 1,
              child: VideoPlayer(_controller),
            ),
          )
        else
          const DecoratedBox(
            decoration: BoxDecoration(gradient: PostgramColors.primaryGradient),
            child: Center(
              child: CircularProgressIndicator(color: Colors.white70),
            ),
          ),
        const Center(
          child: IgnorePointer(
            child: Icon(
              Icons.play_circle_outline,
              color: Colors.white70,
              size: 52,
            ),
          ),
        ),
      ],
    );
  }
}

class _StoryImageFallback extends StatelessWidget {
  const _StoryImageFallback();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: PostgramColors.primaryGradient),
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: Colors.white70,
          size: 42,
        ),
      ),
    );
  }
}

class _CardPill extends StatelessWidget {
  const _CardPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space3,
        vertical: DesignTokens.space2,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: DesignTokens.space1),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedCardSkeleton extends StatelessWidget {
  const _FeaturedCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusXl),
      ),
    );
  }
}

String _timeAgo(DateTime createdAt) {
  final difference = DateTime.now().difference(createdAt);
  if (difference.inMinutes < 1) return 'just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m';
  if (difference.inHours < 24) return '${difference.inHours}h';
  return '${difference.inDays}d';
}
