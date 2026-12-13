import 'dart:async';

import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:postgram/core/design/app_spacing.dart';
import 'package:postgram/core/design/app_typography.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/story_highlights/cubits/cubits.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/features/story_highlights/repositories/story_highlight_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/features/story_highlights/screens/story_highlights_screen.dart';
import 'package:postgram/features/story_highlights/widgets/story_highlight_card.dart';
import 'package:postgram/shared/widgets/app_app_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Story Highlight Viewer Screen - Displays a single story highlight with all its stories
class StoryHighlightViewerScreen extends StatelessWidget {
  final String highlightId;
  final String userId;

  const StoryHighlightViewerScreen({
    super.key,
    required this.highlightId,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocProvider(
        create: (context) => StoryHighlightsCubit(),
        child: _StoryHighlightViewerContent(
          highlightId: highlightId,
          userId: userId,
        ),
      ),
    );
  }
}

class _StoryHighlightViewerContent extends ConsumerStatefulWidget {
  final String highlightId;
  final String userId;

  const _StoryHighlightViewerContent({
    required this.highlightId,
    required this.userId,
  });

  @override
  ConsumerState<_StoryHighlightViewerContent> createState() =>
      _StoryHighlightViewerContentState();
}

class _StoryHighlightViewerContentState
    extends ConsumerState<_StoryHighlightViewerContent> {
  late final PageController _pageController;
  int _currentIndex = 0;
  List<StoryModel> _stories = const [];
  bool _storiesLoading = true;
  bool _highlightViewRecorded = false;
  String? _storiesError;
  String? _requestedHighlightId;
  final Set<String> _viewedStoryIds = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    context.read<StoryHighlightsCubit>().loadHighlightsForUser(widget.userId);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
      builder: (context, state) {
        if (state.isLoading && !state.hasLoaded) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        final highlightIndex = state.highlights.indexWhere(
          (item) => item.id == widget.highlightId,
        );
        if (highlightIndex < 0) {
          return _ViewerMessage(
            message: state.hasError
                ? 'Could not load this highlight.'
                : 'This highlight is unavailable.',
            actionLabel: state.hasError ? 'Retry' : null,
            onAction: state.hasError
                ? () => context
                    .read<StoryHighlightsCubit>()
                    .loadHighlightsForUser(widget.userId)
                : null,
          );
        }

        final highlight = state.highlights[highlightIndex];
        _loadStoriesOnce(highlight);

        if (_storiesLoading) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        if (_storiesError != null) {
          return _ViewerMessage(
            message: _storiesError!,
            actionLabel: 'Retry',
            onAction: () {
              _requestedHighlightId = null;
              _loadStoriesOnce(highlight);
            },
          );
        }
        if (_stories.isEmpty) {
          return const _ViewerMessage(
            message: 'The stories in this highlight are no longer available.',
          );
        }

        final story = _stories[_currentIndex.clamp(0, _stories.length - 1)];
        return Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: _stories.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
                _markStoryViewed(_stories[index]);
              },
              itemBuilder: (context, index) => _HighlightStoryMedia(
                key: ValueKey(_stories[index].id),
                story: _stories[index],
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTapUp: (details) => _handleTap(details),
              ),
            ),
            Positioned(
              top: 12,
              left: AppSpacing.md,
              right: AppSpacing.md,
              child: Column(
                children: [
                  Row(
                    children: List.generate(_stories.length, (index) {
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: index <= _currentIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.38),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white24,
                        backgroundImage: story.authorPhotoUrl == null ||
                                story.authorPhotoUrl!.isEmpty
                            ? null
                            : CachedNetworkImageProvider(story.authorPhotoUrl!),
                        child: story.authorPhotoUrl == null ||
                                story.authorPhotoUrl!.isEmpty
                            ? const Icon(Icons.person,
                                color: Colors.white, size: 18)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              story.authorDisplayName.isEmpty
                                  ? highlight.displayTitle
                                  : story.authorDisplayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body1.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              highlight.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close highlight',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: AppSpacing.md,
              right: AppSpacing.md,
              bottom: 20,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      story.caption?.isNotEmpty == true
                          ? story.caption!
                          : '${_currentIndex + 1} of ${_stories.length} · ${highlight.displayTitle}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body1.copyWith(
                        color: story.caption?.isNotEmpty == true
                            ? Colors.white
                            : Colors.white70,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.visibility_outlined,
                      color: Colors.white70, size: 18),
                  const SizedBox(width: 5),
                  Text(
                    highlight.viewCount.toString(),
                    style:
                        AppTypography.caption.copyWith(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _loadStoriesOnce(StoryHighlightModel highlight) {
    if (_requestedHighlightId == highlight.id) return;
    _requestedHighlightId = highlight.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadStories(highlight);
    });
  }

  Future<void> _loadStories(StoryHighlightModel highlight) async {
    setState(() {
      _storiesLoading = true;
      _storiesError = null;
    });
    try {
      final ids = <String>{...highlight.storyIds};
      if (highlight.storyId.isNotEmpty) ids.add(highlight.storyId);
      final repository = ref.read(storiesRepositoryProvider);
      final results = await Future.wait(ids.map((id) async {
        try {
          return await repository.getStory(id);
        } catch (_) {
          return null;
        }
      }));
      final stories = results
          .whereType<StoryModel>()
          .where((story) =>
              story.authorUid == widget.userId && story.mediaUrl.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _stories = stories;
        _currentIndex = 0;
        _storiesLoading = false;
      });
      if (stories.isNotEmpty) {
        final viewerUid = ref.read(authRepositoryProvider).currentUser?.uid;
        if (viewerUid != null && viewerUid != widget.userId) {
          _recordHighlightView();
        }
        _markStoryViewed(stories.first);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _storiesError =
            'Could not load stories. Check your connection and retry.';
        _storiesLoading = false;
      });
    }
  }

  void _recordHighlightView() {
    if (_highlightViewRecorded) return;
    _highlightViewRecorded = true;
    unawaited(() async {
      try {
        final recorded =
            await ref.read(storyHighlightRepositoryProvider).recordView(
                  userId: widget.userId,
                  highlightId: widget.highlightId,
                );
        if (recorded && mounted) {
          await context
              .read<StoryHighlightsCubit>()
              .loadHighlightsForUser(widget.userId);
        }
      } catch (_) {
        // Playback remains available if aggregate analytics cannot be saved.
      }
    }());
  }

  void _markStoryViewed(StoryModel story) {
    if (story.isExpired || !_viewedStoryIds.add(story.id)) return;
    final viewerUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (viewerUid == null || viewerUid == story.authorUid) return;
    unawaited(() async {
      try {
        await ref.read(storiesRepositoryProvider).markStoryAsViewed(
              story.id,
              viewerUid,
            );
      } catch (_) {
        // Story playback should not be interrupted by view tracking.
      }
    }());
  }

  void _handleTap(TapUpDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    if (details.globalPosition.dx < width * 0.35 && _currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else if (_currentIndex < _stories.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      Navigator.of(context).maybePop();
    }
  }
}

class _ViewerMessage extends StatelessWidget {
  const _ViewerMessage(
      {required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.body1.copyWith(color: Colors.white70),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.md),
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      );
}

class _HighlightStoryMedia extends StatefulWidget {
  const _HighlightStoryMedia({super.key, required this.story});

  final StoryModel story;

  @override
  State<_HighlightStoryMedia> createState() => _HighlightStoryMediaState();
}

class _HighlightStoryMediaState extends State<_HighlightStoryMedia> {
  VideoPlayerController? _controller;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.story.mediaType == StoryMediaType.video) _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    final controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.story.mediaUrl));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _videoFailed = true);
      await controller.dispose();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.story.mediaType == StoryMediaType.image) {
      return SizedBox.expand(
        child: CachedNetworkImage(
          imageUrl: widget.story.mediaUrl,
          fit: BoxFit.cover,
          placeholder: (_, __) => const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
          errorWidget: (_, __, ___) => const _ViewerMessage(
            message: 'This story media could not be loaded.',
          ),
        ),
      );
    }
    final controller = _controller;
    if (_videoFailed) {
      return const _ViewerMessage(
          message: 'This video story could not be played.');
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white));
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

/// Story Highlight Category Screen - Displays highlights grouped by category
class StoryHighlightCategoryScreen extends StatelessWidget {
  final String category;
  final String userId;

  const StoryHighlightCategoryScreen({
    super.key,
    required this.category,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: PostgramAppBar(
        title: AppBarTitleWithLogo(child: Text(
          category,
          style: AppTypography.subtitle1,
        )),
      ),
      body: BlocProvider(
        create: (context) => StoryHighlightsCubit(),
        child: _StoryHighlightCategoryContent(
          category: category,
          userId: userId,
        ),
      ),
    );
  }
}

class _StoryHighlightCategoryContent extends StatefulWidget {
  final String category;
  final String userId;

  const _StoryHighlightCategoryContent({
    required this.category,
    required this.userId,
  });

  @override
  State<_StoryHighlightCategoryContent> createState() =>
      _StoryHighlightCategoryContentState();
}

class _StoryHighlightCategoryContentState
    extends State<_StoryHighlightCategoryContent> {
  @override
  void initState() {
    super.initState();
    context.read<StoryHighlightsCubit>().loadHighlightsForUser(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
      builder: (context, state) {
        // Filter highlights by category
        final categoryHighlights = state.highlights
            .where((h) => h.category == widget.category)
            .toList();

        if (categoryHighlights.isEmpty) {
          return const Center(
            child: Text(
              'No highlights in this category',
              style: AppTypography.body1,
            ),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(AppSpacing.md),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.9,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
          ),
          itemCount: categoryHighlights.length,
          itemBuilder: (context, index) {
            final highlight = categoryHighlights[index];
            return StoryHighlightCard(
              highlight: highlight,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => StoryHighlightViewerScreen(
                      highlightId: highlight.id,
                      userId: widget.userId,
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Story Highlights Preview - Used in profile screen
class StoryHighlightsPreview extends StatelessWidget {
  final String userId;
  final bool isCurrentUser;

  const StoryHighlightsPreview({
    super.key,
    required this.userId,
    this.isCurrentUser = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => StoryHighlightsCubit(),
      child: _StoryHighlightsPreviewContent(
        userId: userId,
        isCurrentUser: isCurrentUser,
      ),
    );
  }
}

class _StoryHighlightsPreviewContent extends StatefulWidget {
  final String userId;
  final bool isCurrentUser;

  const _StoryHighlightsPreviewContent({
    required this.userId,
    required this.isCurrentUser,
  });

  @override
  State<_StoryHighlightsPreviewContent> createState() =>
      _StoryHighlightsPreviewContentState();
}

class _StoryHighlightsPreviewContentState
    extends State<_StoryHighlightsPreviewContent> {
  @override
  void initState() {
    super.initState();
    if (widget.isCurrentUser) {
      context.read<StoryHighlightsCubit>().loadHighlights();
    } else {
      context.read<StoryHighlightsCubit>().loadHighlightsForUser(widget.userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StoryHighlightsCubit, StoryHighlightsState>(
      builder: (context, state) {
        if (state.isLoading && !state.hasLoaded) {
          return SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              itemBuilder: (context, index) => _buildHighlightPlaceholder(),
            ),
          );
        }

        if (!state.hasHighlights) return const SizedBox.shrink();

        return SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: state.highlights.length + 1,
            itemBuilder: (context, index) {
              if (index == 0 && widget.isCurrentUser) {
                return _buildAddHighlightButton(context);
              }

              if (index == 0 && !widget.isCurrentUser) {
                return _buildHighlightItem(state.highlights[index - 0]);
              }

              final highlight = widget.isCurrentUser
                  ? state.highlights[index - 1]
                  : state.highlights[index];

              return _buildHighlightItem(highlight);
            },
          ),
        );
      },
    );
  }

  Widget _buildAddHighlightButton(BuildContext context) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => const CreateHighlightDialog(),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              color: context.palette.card,
              shape: BoxShape.circle,
              border: Border.all(color: context.palette.border, width: 2),
            ),
            child: Icon(Icons.add, size: 30, color: context.palette.brand),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'New',
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightItem(StoryHighlightModel highlight) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StoryHighlightViewerScreen(
              highlightId: highlight.id,
              userId: widget.userId,
            ),
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Color(highlight.categoryColor),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: Image.network(
                highlight.displayImageUrl,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: context.palette.card,
                    child: const Icon(Icons.image, size: 24),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: context.palette.card,
                  child: Icon(
                    highlight.categoryIcon,
                    size: 24,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            highlight.displayTitle,
            style: AppTypography.caption.copyWith(
              color: context.palette.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightPlaceholder() {
    return Container(
      width: 60,
      height: 80,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: context.palette.card,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            width: 40,
            height: 10,
            decoration: BoxDecoration(
              color: context.palette.card,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}
