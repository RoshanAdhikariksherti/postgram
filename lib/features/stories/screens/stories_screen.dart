import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/stories/models/story_group.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/features/stories/services/story_chat_message.dart';
import 'package:postgram/shared/models/story_model.dart';
import 'package:postgram/shared/models/story_question_sticker.dart';
import 'package:video_player/video_player.dart';

/// Immersive, timed story viewer driven by the live active-stories stream.
class StoriesScreen extends ConsumerStatefulWidget {
  const StoriesScreen({super.key, this.initialStoryId, this.initialStory});

  final String? initialStoryId;
  final StoryModel? initialStory;

  @override
  ConsumerState<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends ConsumerState<StoriesScreen> {
  int _index = 0;
  String? _activeStoryId;
  String? _routeStoryId;
  bool _didReadRoute = false;
  final Set<String> _viewedStoryIds = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReadRoute) return;

    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is Map && arguments['storyId'] is String) {
      _routeStoryId = arguments['storyId'] as String;
    }
    _didReadRoute = true;
  }

  @override
  void didUpdateWidget(covariant StoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialStoryId != widget.initialStoryId ||
        oldWidget.initialStory?.id != widget.initialStory?.id) {
      _activeStoryId = widget.initialStoryId;
      _index = 0;
    }
  }

  void _showIndex(int index, List<StoryModel> stories) {
    if (index < 0 || index >= stories.length) return;
    setState(() {
      _index = index;
      _activeStoryId = stories[index].id;
    });
  }

  int _resolveIndex(List<StoryModel> stories) {
    final activeIndex = stories.indexWhere(
      (story) => story.id == _activeStoryId,
    );
    if (activeIndex >= 0) return activeIndex;

    final requestedStoryId = widget.initialStoryId ?? _routeStoryId;
    if (requestedStoryId != null) {
      return stories.indexWhere((story) => story.id == requestedStoryId);
    }

    return _index.clamp(0, stories.length - 1);
  }

  void _handleViewed(StoryModel story) {
    _activeStoryId ??= story.id;
    final viewerUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (viewerUid == null ||
        viewerUid == story.authorUid ||
        story.viewerUids.contains(viewerUid) ||
        !_viewedStoryIds.add(story.id)) {
      return;
    }

    unawaited(
      ref
          .read(storiesRepositoryProvider)
          .markStoryAsViewed(story.id, viewerUid)
          .then<void>((_) {}, onError: (Object _, StackTrace __) {}),
    );
  }

  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    GoRouter.maybeOf(context)?.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final storiesAsync = ref.watch(activeStoriesProvider);
    final currentUserId = ref.read(authRepositoryProvider).currentUser?.uid;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: storiesAsync.when(
          loading: () => widget.initialStory != null
              ? _buildStories(
                  storiesAsync.valueOrNull ?? [widget.initialStory!],
                  currentUserId,
                )
              : _ViewerStatus(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Loading stories',
                  message: 'Fetching the latest live moments...',
                  isLoading: true,
                  onClose: _close,
                ),
          error: (error, stack) => widget.initialStory != null
              ? _buildStories(
                  storiesAsync.valueOrNull ?? [widget.initialStory!],
                  currentUserId,
                )
              : _ViewerStatus(
                  icon: Icons.cloud_off_outlined,
                  title: "Stories couldn't load",
                  message: 'Check your connection and try again.',
                  actionLabel: 'Try again',
                  actionIcon: Icons.refresh_rounded,
                  onAction: () => ref.invalidate(activeStoriesProvider),
                  onClose: _close,
                ),
          data: (activeStories) => _buildStories(activeStories, currentUserId),
        ),
      ),
    );
  }

  Widget _buildStories(List<StoryModel> activeStories, String? currentUserId) {
    final storiesToShow = List<StoryModel>.of(activeStories)
      ..removeWhere((story) => !story.expiresAt.isAfter(DateTime.now()));
    final initialStory = widget.initialStory;
    if (initialStory != null &&
        initialStory.expiresAt.isAfter(DateTime.now()) &&
        !storiesToShow.any((story) => story.id == initialStory.id)) {
      storiesToShow.add(initialStory);
    }

    final groups = orderStoryGroups(
      groupStoriesByAuthor(storiesToShow),
      currentUserId,
    );
    final stories = <StoryModel>[for (final group in groups) ...group.stories];

    if (stories.isEmpty) {
      return _ViewerStatus(
        icon: Icons.auto_awesome_outlined,
        title: 'No active stories',
        message: 'Stories you create stay live for 24 hours.',
        actionLabel: 'Create a story',
        onAction: () => context.push('/stories/create'),
        onClose: _close,
      );
    }

    final index = _resolveIndex(stories);
    if (index < 0) {
      return _ViewerStatus(
        icon: Icons.history_toggle_off_outlined,
        title: 'This story is no longer available',
        message: 'It may have expired or been removed.',
        onClose: _close,
      );
    }

    final story = stories[index];
    return _StoryPage(
      key: ValueKey<String>(story.id),
      story: story,
      position: index,
      total: stories.length,
      onViewed: _handleViewed,
      onPrevious: index > 0 ? () => _showIndex(index - 1, stories) : null,
      onNext: index < stories.length - 1
          ? () => _showIndex(index + 1, stories)
          : _close,
      onClose: _close,
    );
  }
}

class _StoryPage extends ConsumerStatefulWidget {
  const _StoryPage({
    super.key,
    required this.story,
    required this.position,
    required this.total,
    required this.onViewed,
    required this.onNext,
    required this.onClose,
    this.onPrevious,
  });

  final StoryModel story;
  final int position;
  final int total;
  final ValueChanged<StoryModel> onViewed;
  final VoidCallback onNext;
  final VoidCallback onClose;
  final VoidCallback? onPrevious;

  @override
  ConsumerState<_StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends ConsumerState<_StoryPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progressController;
  VideoPlayerController? _videoController;
  bool _isPaused = false;
  bool _isVideoInitialized = false;
  bool _videoFailed = false;
  bool _isMuted = kIsWeb;
  bool _videoCompletionHandled = false;
  bool _lastVideoPlaying = false;
  bool _lastVideoBuffering = false;
  bool _sendingQuestionResponse = false;
  bool _sendingStoryMessage = false;
  bool _hasSentLove = false;

  Future<bool> _sendStoryMessage(String content) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to reply to this story.')),
      );
      return false;
    }
    if (currentUser.uid == widget.story.authorUid) return false;

    setState(() => _sendingStoryMessage = true);
    try {
      final chatRepository = ref.read(chatRepositoryProvider);
      final conversationId = chatRepository.getConversationId(
        currentUser.uid,
        widget.story.authorUid,
      );
      await chatRepository.ensureDirectConversation(
        firstUid: currentUser.uid,
        secondUid: widget.story.authorUid,
      );
      await chatRepository.sendMessage(
        conversationId: conversationId,
        recipientUid: widget.story.authorUid,
        message: createStoryChatMessage(
          sender: currentUser,
          story: widget.story,
          conversationId: conversationId,
          content: content,
        ),
      );
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sent to messages with the story.')),
      );
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send your story reply.')),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _sendingStoryMessage = false);
    }
  }

  Future<void> _sendLoveReaction() async {
    if (_hasSentLove || _sendingStoryMessage) return;
    final sent = await _sendStoryMessage('❤️');
    if (sent && mounted) setState(() => _hasSentLove = true);
  }

  Future<void> _commentOnStory() async {
    if (_sendingStoryMessage) return;
    _pause();
    final controller = TextEditingController();
    final comment = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reply to story'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 1000,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Write a comment…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted) return;

    final cleanedComment = comment?.trim() ?? '';
    if (cleanedComment.isNotEmpty) {
      await _sendStoryMessage(cleanedComment);
    }
    _resume();
  }

  void _shareStory() {
    context.push(
      '/messaging/new-chat',
      extra: <String, Object>{'story': widget.story},
    );
  }

  Future<void> _respondToQuestion() async {
    final sticker = widget.story.questionSticker;
    if (sticker == null || _sendingQuestionResponse) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to answer this question.')),
      );
      return;
    }
    if (user.uid == widget.story.authorUid) {
      context.push(
        '/stories/insights?storyId=${Uri.encodeComponent(widget.story.id)}',
      );
      return;
    }

    _pause();
    final controller = TextEditingController();
    final answer = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(sticker.prompt),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 500,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Write a private response',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (mounted) _resume();
    if (answer == null || answer.trim().isEmpty || !mounted) return;

    setState(() => _sendingQuestionResponse = true);
    try {
      await ref
          .read(storiesRepositoryProvider)
          .submitQuestionResponse(
            storyId: widget.story.id,
            viewerUid: user.uid,
            answer: answer,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your response was sent privately.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send your response. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingQuestionResponse = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _progressController.addStatusListener(_handleProgressStatus);
    widget.onViewed(widget.story);

    if (widget.story.mediaType == StoryMediaType.video) {
      _initializeVideo();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _progressController.forward();
      });
    }
  }

  Future<void> _initializeVideo() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.story.mediaUrl),
    );
    _videoController = controller;
    controller.addListener(_handleVideoUpdate);

    try {
      await controller.initialize();
      await controller.setVolume(_isMuted ? 0 : 1);
      if (!mounted) return;

      final duration = controller.value.duration;
      if (duration > Duration.zero) {
        _progressController.duration = duration;
      }
      setState(() {
        _isVideoInitialized = true;
        _lastVideoPlaying = controller.value.isPlaying;
        _lastVideoBuffering = controller.value.isBuffering;
      });
      _handleVideoUpdate();

      if (!_isPaused) {
        try {
          await controller.play();
        } catch (_) {
          // Some browsers require an explicit tap before allowing playback.
          if (mounted) setState(() {});
        }
      }
    } catch (_) {
      if (!mounted) return;
      _progressController.stop();
      setState(() => _videoFailed = true);
    }
  }

  void _handleVideoUpdate() {
    final controller = _videoController;
    if (!mounted || controller == null) return;

    final value = controller.value;
    if (value.errorDescription != null) {
      _progressController.stop();
      if (!_videoFailed) setState(() => _videoFailed = true);
      return;
    }

    if (_isVideoInitialized && value.duration > Duration.zero) {
      final progress =
          value.position.inMilliseconds / value.duration.inMilliseconds;
      _progressController.value = progress.clamp(0.0, 1.0);
    }

    if (value.isPlaying != _lastVideoPlaying ||
        value.isBuffering != _lastVideoBuffering) {
      setState(() {
        _lastVideoPlaying = value.isPlaying;
        _lastVideoBuffering = value.isBuffering;
      });
    }

    if (value.isCompleted && !_videoCompletionHandled) {
      _videoCompletionHandled = true;
      widget.onNext();
    }
  }

  void _handleProgressStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        mounted &&
        widget.story.mediaType == StoryMediaType.image) {
      widget.onNext();
    }
  }

  void _pause() {
    if (_isPaused) return;
    _progressController.stop();
    final controller = _videoController;
    if (controller != null && _isVideoInitialized) {
      unawaited(controller.pause());
    }
    setState(() => _isPaused = true);
  }

  void _resume() {
    if (!_isPaused) return;
    setState(() => _isPaused = false);
    if (widget.story.mediaType == StoryMediaType.image) {
      _progressController.forward();
    } else if (_isVideoInitialized) {
      unawaited(_videoController!.play());
    }
  }

  Future<void> _toggleVideoPlayback() async {
    final controller = _videoController;
    if (!_isVideoInitialized || controller == null || _videoFailed) return;

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    final controller = _videoController;
    if (!_isVideoInitialized || controller == null) return;

    setState(() => _isMuted = !_isMuted);
    await controller.setVolume(_isMuted ? 0 : 1);
  }

  void _handleTap(TapUpDetails details) {
    final width = MediaQuery.sizeOf(context).width;
    if (details.localPosition.dx < width * 0.34) {
      widget.onPrevious?.call();
    } else {
      widget.onNext();
    }
  }

  @override
  void dispose() {
    _progressController.removeStatusListener(_handleProgressStatus);
    _progressController.dispose();
    final controller = _videoController;
    if (controller != null) {
      controller.removeListener(_handleVideoUpdate);
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final caption = story.caption?.trim();

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Hero(
            tag: 'story-media-${story.id}',
            child: Semantics(
              image: true,
              label: 'Story from ${story.authorDisplayName}',
              child: story.mediaUrl.isEmpty
                  ? story.mediaType == StoryMediaType.video
                        ? const _ViewerVideoFallback()
                        : const _ViewerImageFallback()
                  : story.mediaType == StoryMediaType.video
                  ? _buildVideoMedia()
                  : CachedNetworkImage(
                      imageUrl: story.mediaUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const _ViewerImageFallback(showProgress: true),
                      errorWidget: (context, url, error) =>
                          const _ViewerImageFallback(),
                    ),
            ),
          ),
        ),
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black87,
                    Colors.transparent,
                    Colors.transparent,
                  ],
                  stops: [0, 0.32, 0.58],
                ),
              ),
            ),
          ),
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
                    Colors.transparent,
                    Colors.black87,
                  ],
                  stops: [0.45, 0.72, 1],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _handleTap,
              onLongPressStart: (_) => _pause(),
              onLongPressEnd: (_) => _resume(),
              onLongPressCancel: _resume,
            ),
          ),
        ),
        if (story.mediaType == StoryMediaType.video &&
            _isVideoInitialized &&
            !_videoFailed) ...[
          Positioned(
            top: 96,
            right: DesignTokens.space2,
            child: IconButton(
              tooltip: _isMuted ? 'Unmute video' : 'Mute video',
              color: Colors.white,
              icon: Icon(
                _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              ),
              onPressed: _toggleMute,
            ),
          ),
          if (_videoController!.value.isBuffering)
            const Center(
              child: IgnorePointer(
                child: SizedBox.square(
                  dimension: 36,
                  child: CircularProgressIndicator(
                    color: Colors.white70,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ),
          if (!_isPaused && !_videoController!.value.isPlaying)
            Center(
              child: IconButton(
                tooltip: 'Play video',
                icon: const Icon(
                  Icons.play_circle_outline,
                  color: Colors.white70,
                  size: 72,
                ),
                onPressed: _toggleVideoPlayback,
              ),
            ),
        ],
        SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              const Spacer(),
              _buildStoryActions(context),
              _buildFooter(context),
            ],
          ),
        ),
        if (story.questionSticker case final sticker?)
          Positioned(
            top: MediaQuery.sizeOf(context).height * .31,
            left: 22,
            right: MediaQuery.sizeOf(context).width * .24,
            child: _questionStickerCard(sticker),
          ),
        if (caption != null && caption.isNotEmpty)
          Positioned(
            left: DesignTokens.space5,
            right: DesignTokens.space5,
            bottom: 148,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(DesignTokens.space4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.34),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  caption,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white,
                    height: 1.4,
                    shadows: [
                      Shadow(
                        blurRadius: 8,
                        color: context.palette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_isPaused)
          const Center(
            child: IgnorePointer(
              child: Icon(
                Icons.pause_circle_filled,
                color: Colors.white70,
                size: 72,
              ),
            ),
          ),
      ],
    );
  }

  Widget _questionStickerCard(StoryQuestionSticker sticker) {
    final radius = switch (sticker.shape) {
      1 => 32.0,
      2 => 44.0,
      3 => 12.0,
      _ => 20.0,
    };
    final background = switch (sticker.style) {
      0 => Colors.black.withValues(alpha: .42),
      3 => sticker.backgroundColorValue.withValues(alpha: .46),
      _ => sticker.backgroundColorValue,
    };
    Widget card = Container(
      decoration: BoxDecoration(
        color: background,
        gradient: sticker.style == 1
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  sticker.backgroundColorValue,
                  sticker.backgroundColorValue.withValues(alpha: .58),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white38),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: _respondToQuestion,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sticker.prompt,
                  textAlign: sticker.textAlign,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sticker.textColorValue,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    shadows: const [
                      Shadow(blurRadius: 5, color: Colors.black38),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .2),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.person_outline,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Type your question here...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                      if (_sendingQuestionResponse)
                        const SizedBox.square(
                          dimension: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (sticker.style == 3) {
      card = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: card,
        ),
      );
    }
    return card;
  }

  Widget _buildVideoMedia() {
    final controller = _videoController;
    if (_videoFailed || controller == null) {
      return const _ViewerVideoFallback();
    }
    if (!_isVideoInitialized) {
      return const _ViewerVideoFallback(showProgress: true);
    }

    return Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : 1,
        child: VideoPlayer(controller),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final story = widget.story;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space4,
        DesignTokens.space2,
        DesignTokens.space2,
        DesignTokens.space2,
      ),
      child: Column(
        children: [
          ExcludeSemantics(child: _buildProgress(context)),
          const SizedBox(height: DesignTokens.space3),
          Row(
            children: [
              AvatarWidget(
                photoUrl: story.authorPhotoUrl,
                name: story.authorDisplayName,
                radius: 18,
              ),
              const SizedBox(width: DesignTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      story.displayNameOrUsername,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _timeAgo(story.createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              if (story.mediaType == StoryMediaType.video)
                const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: DesignTokens.space1,
                  ),
                  child: Icon(Icons.videocam_outlined, color: Colors.white70),
                ),
              IconButton(
                tooltip: 'Close story',
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgress(BuildContext context) {
    return AnimatedBuilder(
      animation: _progressController,
      builder: (context, _) => Row(
        children: List.generate(widget.total, (index) {
          final value = index < widget.position
              ? 1.0
              : index > widget.position
              ? 0.0
              : _progressController.value;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 3,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStoryActions(BuildContext context) {
    final isOwnStory =
        ref.read(authRepositoryProvider).currentUser?.uid ==
        widget.story.authorUid;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space1,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (!isOwnStory)
            IconButton(
              tooltip: _hasSentLove ? 'Love sent' : 'Love story',
              onPressed: _sendingStoryMessage || _hasSentLove
                  ? null
                  : _sendLoveReaction,
              icon: _sendingStoryMessage
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(
                      _hasSentLove
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _hasSentLove ? Colors.pinkAccent : Colors.white,
                    ),
            ),
          if (!isOwnStory)
            IconButton(
              tooltip: 'Comment on story',
              color: Colors.white,
              icon: const Icon(Icons.mode_comment_outlined),
              onPressed: _sendingStoryMessage ? null : _commentOnStory,
            ),
          IconButton(
            tooltip: 'Share story in a message',
            color: Colors.white,
            icon: const Icon(Icons.send_outlined),
            onPressed: _shareStory,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space2,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous story',
            color: widget.onPrevious == null ? Colors.white38 : Colors.white,
            icon: const Icon(Icons.chevron_left_rounded, size: 30),
            onPressed: widget.onPrevious,
          ),
          Expanded(
            child: Semantics(
              label: 'Story ${widget.position + 1} of ${widget.total}',
              child: Text(
                '${widget.position + 1} of ${widget.total}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: widget.onNext,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: Icon(
              widget.position == widget.total - 1
                  ? Icons.check_rounded
                  : Icons.chevron_right_rounded,
            ),
            label: Text(widget.position == widget.total - 1 ? 'Done' : 'Next'),
          ),
        ],
      ),
    );
  }
}

class _ViewerStatus extends StatelessWidget {
  const _ViewerStatus({
    required this.icon,
    required this.title,
    required this.message,
    required this.onClose,
    this.isLoading = false,
    this.actionLabel,
    this.actionIcon = Icons.add_rounded,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onClose;
  final bool isLoading;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    const SizedBox.square(
                      dimension: 52,
                      child: CircularProgressIndicator(
                        color: Colors.white70,
                        strokeWidth: 2,
                      ),
                    )
                  else
                    Icon(icon, color: Colors.white54, size: 56),
                  const SizedBox(height: DesignTokens.space5),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white60),
                  ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(height: DesignTokens.space6),
                    FilledButton.icon(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        backgroundColor: context.palette.brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(160, 48),
                      ),
                      icon: Icon(actionIcon),
                      label: Text(actionLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: DesignTokens.space2,
            right: DesignTokens.space2,
            child: IconButton(
              tooltip: 'Close story',
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: onClose,
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerImageFallback extends StatelessWidget {
  const _ViewerImageFallback({this.showProgress = false});

  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: PostgramColors.primaryGradient),
      child: Center(
        child: showProgress
            ? const SizedBox.square(
                dimension: 40,
                child: CircularProgressIndicator(
                  color: Colors.white70,
                  strokeWidth: 2,
                ),
              )
            : const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
                size: 48,
              ),
      ),
    );
  }
}

class _ViewerVideoFallback extends StatelessWidget {
  const _ViewerVideoFallback({this.showProgress = false});

  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.textPrimary,
        gradient: PostgramColors.primaryGradient,
      ),
      child: Center(
        child: showProgress
            ? const SizedBox.square(
                dimension: 40,
                child: CircularProgressIndicator(
                  color: Colors.white70,
                  strokeWidth: 2,
                ),
              )
            : const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.videocam_off_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                  SizedBox(height: DesignTokens.space3),
                  Text(
                    'Video unavailable',
                    style: TextStyle(color: Colors.white70),
                  ),
                  SizedBox(height: DesignTokens.space1),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: DesignTokens.space8,
                    ),
                    child: Text(
                      'The format may not be supported on this device or browser.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                ],
              ),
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
