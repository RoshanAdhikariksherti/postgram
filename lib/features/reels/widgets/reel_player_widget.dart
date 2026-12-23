import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:postgram/core/design_system/postgram_colors.dart';
import 'package:postgram/core/design_system/postgram_spacing.dart';
import 'package:postgram/core/design_system/postgram_typography.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Reel Player Widget - Video player for a single reel
class ReelPlayerWidget extends StatefulWidget {
  final ReelModel reel;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback onSave;

  const ReelPlayerWidget({
    super.key,
    required this.reel,
    required this.isPlaying,
    required this.onTap,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    required this.onSave,
  });

  @override
  State<ReelPlayerWidget> createState() => _ReelPlayerWidgetState();
}

class _ReelPlayerWidgetState extends State<ReelPlayerWidget> {
  late VideoPlayerController _videoController;
  bool _isInitialized = false;
  bool _isMuted = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _initializeVideoPlayer();
  }

  @override
  void didUpdateWidget(ReelPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _videoController.play();
      } else {
        _videoController.pause();
      }
    }
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  Future<void> _initializeVideoPlayer() async {
    try {
      _videoController =
          VideoPlayerController.networkUrl(Uri.parse(widget.reel.videoUrl));
      await _videoController.initialize();

      if (widget.isPlaying) {
        await _videoController.play();
      }

      _videoController.addListener(_onVideoControllerUpdate);

      setState(() {
        _isInitialized = true;
      });
    } catch (e) {
      // Video failed to initialize
      // Show error state
    }
  }

  void _onVideoControllerUpdate() {
    // Check if video completed
    if (_videoController.value.position >= _videoController.value.duration) {
      // Video completed - loop or move to next
      _videoController.seekTo(Duration.zero);
      if (widget.isPlaying) {
        _videoController.play();
      }
    }
  }

  void _togglePlayPause() {
    if (_isInitialized) {
      if (_videoController.value.isPlaying) {
        _videoController.pause();
      } else {
        _videoController.play();
      }
      setState(() {});
    }
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
    });
    _videoController.setVolume(_isMuted ? 0.0 : 1.0);
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (!_isInitialized) {
      return Container(
        color: context.palette.textPrimary,
        child: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        if (_showControls) {
          _togglePlayPause();
        } else {
          _toggleControls();
        }
        widget.onTap();
      },
      child: Stack(
        children: [
          // Video Player
          Center(
            child: AspectRatio(
              aspectRatio: _videoController.value.aspectRatio,
              child: VideoPlayer(_videoController),
            ),
          ),

          // Video Overlay (for controls and info)
          Positioned.fill(
            child: GestureDetector(
              onTap: _toggleControls,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black12,
                      Colors.black26,
                      Colors.black45,
                    ],
                    stops: [0.0, 0.4, 0.7, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Tap to show controls indicator
          if (!_showControls && _isInitialized)
            Center(
              child: Icon(
                Icons.tap_and_play,
                color: Colors.white.withValues(alpha: 0.7),
                size: 48,
              ),
            ),

          // Left Side - User Info
          Positioned(
            bottom: size.height * 0.25,
            left: PostgramSpacing.space4,
            child: ReelInfoWidget(reel: widget.reel, showFollowButton: true),
          ),

          // Right Side - Actions
          Positioned(
            bottom: size.height * 0.25,
            right: PostgramSpacing.space2,
            child: ReelActionsWidget(
              reel: widget.reel,
              onLike: widget.onLike,
              onComment: widget.onComment,
              onShare: widget.onShare,
              onSave: widget.onSave,
            ),
          ),

          // Bottom - Description and Music
          Positioned(
            bottom: size.height * 0.15,
            left: PostgramSpacing.space4,
            right: PostgramSpacing.space4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Caption
                Text(
                  widget.reel.caption,
                  style: PostgramTypography.bodyLarge.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: PostgramSpacing.space2),

                // Music Info
                if (widget.reel.musicName != null)
                  Row(
                    children: [
                      const Icon(
                        Icons.music_note,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: PostgramSpacing.space1),
                      Text(
                        '${widget.reel.musicName} - ${widget.reel.musicArtist ?? 'Unknown'}',
                        style: PostgramTypography.bodySmall.copyWith(
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Video Controls (Center)
          if (_showControls && !_videoController.value.isPlaying)
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),

          // Mute Button (Bottom Right)
          Positioned(
            bottom: size.height * 0.1,
            right: PostgramSpacing.space4,
            child: GestureDetector(
              onTap: _toggleMute,
              child: Container(
                padding: const EdgeInsets.all(PostgramSpacing.space2),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  _isMuted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),

          // Progress Bar
          Positioned(
            bottom: size.height * 0.05,
            left: PostgramSpacing.space4,
            right: PostgramSpacing.space4,
            child: VideoProgressIndicator(
              _videoController,
              allowScrubbing: true,
              colors: VideoProgressColors(
                playedColor: context.palette.brand,
                bufferedColor: Colors.white30,
                backgroundColor: Colors.white10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reel Info Widget - Shows creator info
class ReelInfoWidget extends StatelessWidget {
  final ReelModel reel;
  final bool showFollowButton;

  const ReelInfoWidget({
    super.key,
    required this.reel,
    this.showFollowButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            border: Border.all(color: context.palette.brand, width: 2),
            borderRadius: BorderRadius.circular(24),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: reel.creator?.profileImageUrl != null
                ? Image.network(
                    reel.creator!.profileImageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: PostgramColors.surfaceVariantLight,
                      child: const Icon(Icons.person, color: Colors.white),
                    ),
                  )
                : Container(
                    color: PostgramColors.surfaceVariantLight,
                    child: const Icon(Icons.person, color: Colors.white),
                  ),
          ),
        ),
        const SizedBox(height: PostgramSpacing.space2),

        // Username
        Text(
          reel.creator?.username ?? 'User',
          style: PostgramTypography.labelLarge.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: PostgramSpacing.space1),

        // Name
        Text(
          reel.creator?.displayName ?? 'Unknown',
          style: PostgramTypography.bodySmall.copyWith(color: Colors.white70),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PostgramSpacing.space2),

        // Follow Button
        if (showFollowButton)
          SizedBox(
            width: 100,
            child: ElevatedButton(
              onPressed: () {
                // Follow/unfollow user
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.brand,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  vertical: PostgramSpacing.space1,
                  horizontal: PostgramSpacing.space2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Text(
                'Follow',
                style: PostgramTypography.buttonTextSmall,
              ),
            ),
          ),
      ],
    );
  }
}

/// Reel Actions Widget - Like, Comment, Share, Save buttons
class ReelActionsWidget extends StatelessWidget {
  final ReelModel reel;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback onSave;

  const ReelActionsWidget({
    super.key,
    required this.reel,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Like
        _buildActionButton(
          icon: Icons.favorite_border,
          filledIcon: Icons.favorite,
          label: reel.likes.toString(),
          onTap: onLike,
        ),
        const SizedBox(height: PostgramSpacing.space3),

        // Comment
        _buildActionButton(
          icon: Icons.comment_outlined,
          filledIcon: Icons.comment,
          label: reel.comments.toString(),
          onTap: onComment,
        ),
        const SizedBox(height: PostgramSpacing.space3),

        // Share
        _buildActionButton(
          icon: Icons.send_outlined,
          filledIcon: Icons.send,
          label: reel.shares.toString(),
          onTap: onShare,
        ),
        const SizedBox(height: PostgramSpacing.space3),

        // Save
        _buildActionButton(
          icon: Icons.bookmark_border,
          filledIcon: Icons.bookmark,
          label: reel.saves.toString(),
          onTap: onSave,
        ),
        const SizedBox(height: PostgramSpacing.space3),

        // More (3 dots)
        IconButton(
          icon: const Icon(Icons.more_vert, color: Colors.white, size: 24),
          onPressed: () {
            // Show more options
          },
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required IconData filledIcon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 28),
          const SizedBox(height: PostgramSpacing.space1),
          Text(
            label,
            style: PostgramTypography.bodySmall.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
