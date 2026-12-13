import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:postgram/features/profiles/models/profile_media_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// PROFILE MEDIA GRID ITEM
/// ============================================================================
///
/// A grid item displaying a media post (image, video, or audio)
/// Matches the design from the profile media screen screenshot
///
/// ============================================================================

class ProfileMediaGridItem extends StatelessWidget {
  final ProfileMedia media;
  final bool showDuration;
  final bool showItemCount;
  final VoidCallback? onTap;

  const ProfileMediaGridItem({
    super.key,
    required this.media,
    this.showDuration = true,
    this.showItemCount = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          color:
              context.palette.surface,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Media content
            _buildMediaContent(context),

            // Play button for videos
            if (media.type == ProfileMediaType.video && showDuration)
              Positioned.fill(
                child: Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),

            // Duration for videos
            if (media.type == ProfileMediaType.video &&
                media.duration != null &&
                showDuration)
              Positioned(
                bottom: DesignTokens.space2,
                right: DesignTokens.space2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space2,
                    vertical: DesignTokens.space1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(
                      DesignTokens.radiusSm,
                    ),
                  ),
                  child: Text(
                    media.formattedDuration,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

            // Audio icon for audio posts
            if (media.type == ProfileMediaType.audio)
              Positioned(
                bottom: DesignTokens.space2,
                right: DesignTokens.space2,
                child: Container(
                  padding: const EdgeInsets.all(DesignTokens.space1),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(
                      DesignTokens.radiusSm,
                    ),
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),

            // Item count badge for carousel posts
            if (media.isPartOfCarousel &&
                media.displayCount > 1 &&
                showItemCount)
              Positioned(
                top: DesignTokens.space2,
                right: DesignTokens.space2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space2,
                    vertical: DesignTokens.space1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(
                      DesignTokens.radiusSm,
                    ),
                  ),
                  child: Text(
                    '${media.displayCount}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaContent(BuildContext context) {
    switch (media.type) {
      case ProfileMediaType.video:
        return _buildVideoContent(context);
      case ProfileMediaType.audio:
        return _buildAudioContent(context);
      default:
        return _buildImageContent(context);
    }
  }

  /// Tile fill: elevated in dark modes, surface in light.
  Color _tileBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? context.palette.elevated : context.palette.surface;
  }

  Widget _buildImageContent(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      child: CachedNetworkImage(
        imageUrl: media.url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        placeholder: (context, url) => Container(
          color: _tileBg(context),
          child: Center(
            child: CircularProgressIndicator(
              color: context.palette.brand,
              strokeWidth: 2,
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: _tileBg(context),
          child: Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: context.palette.textMuted,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoContent(BuildContext context) {
    if (media.thumbnailUrl == null || media.thumbnailUrl!.isEmpty) {
      return Container(
        color:
            _tileBg(context),
        child: Center(
          child: Icon(
            Icons.videocam_outlined,
            color: context.palette.brand,
            size: 32,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      child: CachedNetworkImage(
        imageUrl: media.thumbnailUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        placeholder: (context, url) => Container(
          color: _tileBg(context),
          child: Center(
            child: CircularProgressIndicator(
              color: context.palette.brand,
              strokeWidth: 2,
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: _tileBg(context),
          child: Center(
            child: Icon(
              Icons.videocam_off_outlined,
              color: context.palette.textMuted,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAudioContent(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      child: CachedNetworkImage(
        imageUrl: media.thumbnailUrl ?? media.url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        placeholder: (context, url) => Container(
          color: _tileBg(context),
          child: Center(
            child: CircularProgressIndicator(
              color: context.palette.brand,
              strokeWidth: 2,
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: _tileBg(context),
          child: Center(
            child: Icon(
              Icons.music_note_outlined,
              color: context.palette.brand,
              size: 32,
            ),
          ),
        ),
      ),
    );
  }
}
