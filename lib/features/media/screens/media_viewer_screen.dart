import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/design_system/spacing.dart';

import '../models/media_item_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/bookmarks/repositories/bookmark_repository.dart';


/// ============================================================================
/// MEDIA VIEWER SCREEN
/// ============================================================================
///
/// Full-screen media viewer with zoom, share, save options.
/// Shows user info, caption, location, and action buttons.
///
/// ============================================================================

class MediaViewerScreen extends ConsumerStatefulWidget {
  final MediaItem mediaItem;
  final int? initialIndex;
  final List<MediaItem>? mediaItems;
  final VoidCallback? onClose;
  final ValueChanged<bool>? onLike;
  final ValueChanged<bool>? onSave;
  final VoidCallback? onShare;

  const MediaViewerScreen({
    super.key,
    required this.mediaItem,
    this.initialIndex,
    this.mediaItems,
    this.onClose,
    this.onLike,
    this.onSave,
    this.onShare,
  });

  @override
  ConsumerState<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends ConsumerState<MediaViewerScreen> {
  late PageController _pageController;
  int _currentIndex = 0;
  late MediaItem _currentMedia;
  bool _isLiked = false;
  bool _isSaved = false;
  double _zoomScale = 1.0;
  VideoPlayerController? _videoController;
  bool _videoLoading = false;
  bool _videoError = false;
  int _videoRequest = 0;

  @override
  void initState() {
    super.initState();
    _currentMedia = widget.mediaItem;
    _isSaved = widget.mediaItem.isSaved;

    if (widget.mediaItems != null && widget.mediaItems!.isNotEmpty) {
      final index = widget.initialIndex ?? 0;
      _currentIndex = index;
      _currentMedia = widget.mediaItems![index];
      _isSaved = _currentMedia.isSaved;
      _pageController = PageController(initialPage: index);
    } else {
      _pageController = PageController();
    }
    if (_currentMedia.isVideo) {
      _loadVideo(_currentMedia);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _loadVideo(MediaItem media) async {
    final request = ++_videoRequest;
    final oldController = _videoController;
    _videoController = null;
    await oldController?.dispose();
    if (!mounted || request != _videoRequest) return;
    setState(() {
      _videoLoading = true;
      _videoError = false;
    });
    final controller =
        VideoPlayerController.networkUrl(Uri.parse(media.mediaUrl));
    _videoController = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted ||
          request != _videoRequest ||
          !identical(_videoController, controller)) {
        await controller.dispose();
        return;
      }
      setState(() => _videoLoading = false);
    } catch (_) {
      if (!mounted ||
          request != _videoRequest ||
          !identical(_videoController, controller)) {
        return;
      }
      setState(() {
        _videoLoading = false;
        _videoError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          // Media content
          Positioned.fill(
            child: _buildMediaContent(),
          ),

          // User info and caption overlay
          Positioned(
            bottom: 150,
            left: 0,
            right: 0,
            child: _buildInfoOverlay(),
          ),

          // Action buttons + thumbnail strip
          Positioned(
            bottom: 36,
            left: 0,
            right: 0,
            child: _buildActionButtons(),
          ),

          // Bottom indicator
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Center(child: _buildBottomIndicator()),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final theme = Theme.of(context);

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(
          Icons.close_rounded,
          color: Colors.white,
          size: 28,
        ),
        onPressed: () {
          if (widget.onClose != null) {
            widget.onClose!();
          }
          Navigator.of(context).pop();
        },
      ),
      title: AppBarTitleWithLogo(child: Text(
        _currentMedia.username,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      )),
      centerTitle: true,
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
          onSelected: (value) async {
            if (value == 'copy') {
              await Clipboard.setData(
                  ClipboardData(text: _currentMedia.mediaUrl));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Media link copied to clipboard.')));
              }
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'copy', child: Text('Copy media link')),
          ],
        ),
      ],
    );
  }

  Widget _buildMediaContent() {
    final mediaItems = widget.mediaItems;
    if (mediaItems != null && mediaItems.length > 1) {
      return PageView.builder(
        controller: _pageController,
        itemCount: mediaItems.length,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
            _currentMedia = mediaItems[index];
            _isLiked = _currentMedia.isLiked;
            _isSaved = _currentMedia.isSaved;
          });
          if (_currentMedia.isVideo) {
            _loadVideo(_currentMedia);
          } else {
            final old = _videoController;
            _videoController = null;
            _videoLoading = false;
            old?.dispose();
          }
        },
        itemBuilder: (context, index) {
          final media = mediaItems[index];
          if (index == _currentIndex) return _buildCurrentMedia(media);
          if (media.isVideo) {
            return const Center(
                child: Icon(Icons.play_circle_outline,
                    color: Colors.white70, size: 64));
          }
          return Image.network(media.mediaUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined,
                      color: Colors.white70, size: 54)));
        },
      );
    }
    return _buildCurrentMedia(_currentMedia);
  }

  Widget _buildCurrentMedia(MediaItem media) {
    if (media.isVideo) {
      final controller = _videoController;
      if (_videoError) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.video_file_outlined,
                color: Colors.white70, size: 48),
            const SizedBox(height: 8),
            const Text('Video could not be played.',
                style: TextStyle(color: Colors.white70)),
            TextButton(
                onPressed: () => _loadVideo(media), child: const Text('Retry')),
          ]),
        );
      }
      if (_videoLoading ||
          controller == null ||
          !controller.value.isInitialized) {
        return const Center(
            child: CircularProgressIndicator(color: Colors.white));
      }
      return Center(
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: Stack(fit: StackFit.expand, children: [
            ClipRect(
              child: Transform.scale(
                scale: _zoomScale,
                child: VideoPlayer(controller),
              ),
            ),
            Center(
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, _) => IconButton.filledTonal(
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white),
                  iconSize: 44,
                  onPressed: () =>
                      value.isPlaying ? controller.pause() : controller.play(),
                  icon: Icon(value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 8,
              child: VideoProgressIndicator(controller, allowScrubbing: true),
            ),
          ]),
        ),
      );
    }

    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 4.0,
      child: Transform.scale(
        scale: _zoomScale,
        child: media.mediaUrl.startsWith('http')
            ? Image.network(
                media.mediaUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: context.palette.textPrimary,
                    child: Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: context.palette.brand,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: context.palette.textPrimary,
                  child: const Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white,
                      size: 64,
                    ),
                  ),
                ),
              )
            : Container(
                color: context.palette.textPrimary,
                child: const Center(
                  child: Icon(
                    Icons.image,
                    color: Colors.white,
                    size: 64,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildInfoOverlay() {
    final theme = Theme.of(context);
    final hasLocation =
        _currentMedia.location != null && _currentMedia.location!.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Caption
        if (_currentMedia.caption != null && _currentMedia.caption!.isNotEmpty)
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: PostgramSpacing.xLarge),
            child: Text(
              _currentMedia.caption!,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

        // Location
        if (hasLocation)
          Padding(
            padding: const EdgeInsets.only(top: PostgramSpacing.small),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.location_on_rounded,
                  color: context.palette.brand,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  _currentMedia.location!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.mediaItems != null && widget.mediaItems!.length >= 2) ...[
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: widget.mediaItems!.length,
              itemBuilder: (context, index) {
                final media = widget.mediaItems![index];
                final isSelected = index == _currentIndex;
                return Container(
                  width: 44,
                  height: 44,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF8B5CF6)
                          : Colors.white24,
                      width: isSelected ? 2.5 : 1.5,
                    ),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF6366F1),
                        Color(0xFF8B5CF6),
                      ],
                    ),
                  ),
                  child: ClipOval(
                    child: InkWell(
                      onTap: () => _pageController.animateToPage(index,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut),
                      child: media.isVideo
                          ? const ColoredBox(
                              color: Color(0xFF26233D),
                              child: Icon(Icons.play_arrow_rounded,
                                  size: 18, color: Colors.white70))
                          : Image.network(
                              media.thumbnailUrl ?? media.mediaUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.image_not_supported_outlined,
                                  size: 18,
                                  color: Colors.white54),
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (widget.onLike != null)
          _buildActionButton(
            icon: _isLiked
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            label: 'Like',
            isActive: _isLiked,
            onTap: () {
              setState(() => _isLiked = !_isLiked);
              widget.onLike!(_isLiked);
            },
          ),

        // Zoom
        _buildActionButton(
          icon: Icons.zoom_in_rounded,
          label: 'Zoom',
          onTap: () =>
              setState(() => _zoomScale = _zoomScale == 1.0 ? 1.5 : 1.0),
        ),

        // Share
        _buildActionButton(
          icon: Icons.share_rounded,
          label: 'Share',
          onTap: () {
            if (widget.onShare != null) {
              widget.onShare!();
            } else {
              Clipboard.setData(ClipboardData(text: _currentMedia.mediaUrl));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Media link copied to clipboard.')));
            }
          },
        ),

        // Save
        _buildActionButton(
          icon: _isSaved
              ? Icons.bookmark_rounded
              : Icons.bookmark_outline_rounded,
          label: 'Save',
          isActive: _isSaved,
          onTap: () => _toggleSave(),
        ),
          ],
        ),
      ],
    );
  }

  /// Toggles the saved state of the current media's post.
  ///
  /// When the caller supplied [MediaViewerScreen.onSave] it stays in charge
  /// (e.g. showcase flows); otherwise the post is (un)bookmarked directly in
  /// the user's private bookmarks collection.
  Future<void> _toggleSave() async {
    final wasSaved = _isSaved;
    setState(() => _isSaved = !wasSaved);
    widget.onSave?.call(_isSaved);

    if (widget.onSave != null) return;

    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final postId = _currentMedia.id;
    if (uid == null || postId.isEmpty) return;
    try {
      final repository = ref.read(bookmarkRepositoryProvider);
      if (wasSaved) {
        await repository.unsavePost(uid, postId);
      } else {
        await repository.savePost(uid, postId);
      }
    } catch (_) {
      if (mounted) setState(() => _isSaved = wasSaved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not update your saved posts.')));
      }
    }
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    bool isActive = false,
    VoidCallback? onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomIndicator() {
    final hasMultiple =
        widget.mediaItems != null && widget.mediaItems!.length > 1;

    if (!hasMultiple) return const SizedBox.shrink();

    return Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
