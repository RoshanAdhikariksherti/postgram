import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Bookmark Card for the Bookmarks Screen
/// Displays a saved post with user info, content, media, and engagement stats
class BookmarkCard extends StatelessWidget {
  final PostModel post;
  final String collectionName;
  final VoidCallback? onTap;
  final VoidCallback? onBookmarkTap;

  const BookmarkCard({
    super.key,
    required this.post,
    required this.collectionName,
    this.onTap,
    this.onBookmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: DesignTokens.space3),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: User info + timestamp + menu
              Row(
                children: [
                  // Avatar + username + verified badge + timestamp
                  Expanded(
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => context.go('/profile/${post.authorUid}'),
                          child: AvatarWidget(
                            photoUrl: post.authorPhotoUrl,
                            name: post.authorDisplayName,
                            radius: 18,
                          ),
                        ),
                        const SizedBox(width: DesignTokens.space2),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  post.displayNameOrUsername,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: cs.onSurface,
                                  ),
                                ),
                                if (post.authorIsVerified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified,
                                    size: 14,
                                    color: DesignTokens.brand,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              timeago.format(post.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // More options menu
                  IconButton(
                    icon: Icon(
                      Icons.more_vert,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                    onPressed: () =>
                        _showBookmarkMenu(context, post, onTap, onBookmarkTap),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              const SizedBox(height: DesignTokens.space2),

              // Post content text
              if (post.content.isNotEmpty) ...[
                Text(
                  post.content,
                  style: textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: DesignTokens.space2),
              ],

              // Media grid
              if (post.mediaUrls.isNotEmpty) ...[
                _MediaGrid(mediaUrls: post.mediaUrls),
                const SizedBox(height: DesignTokens.space2),
              ],

              // Engagement stats
              Row(
                children: [
                  _EngagementItem(
                    icon: Icons.favorite_border,
                    count: post.likesCount,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: DesignTokens.space4),
                  _EngagementItem(
                    icon: Icons.chat_bubble_outline,
                    count: post.commentsCount,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: DesignTokens.space4),
                  _EngagementItem(
                    icon: Icons.repeat,
                    count: post.repostsCount,
                    color: cs.onSurfaceVariant,
                  ),
                  const Spacer(),
                  // Bookmark icon (filled)
                  IconButton(
                    icon: const Icon(
                      Icons.bookmark,
                      color: Color(0xFFFFC107),
                      size: 20,
                    ),
                    onPressed: onBookmarkTap,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              const SizedBox(height: DesignTokens.space2),

              // Saved to collection
              Row(
                children: [
                  Icon(
                    Icons.bookmark_border,
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Saved to',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '• $collectionName',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Media Grid for displaying post images/videos
class _MediaGrid extends StatelessWidget {
  final List<String> mediaUrls;

  const _MediaGrid({required this.mediaUrls});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (mediaUrls.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        child: CachedNetworkImage(
          imageUrl: mediaUrls.first,
          fit: BoxFit.cover,
          width: double.infinity,
          height: 200,
          placeholder: (context, url) => Container(
            color: cs.surfaceContainerHighest,
            child: const Center(child: CircularProgressIndicator()),
          ),
          errorWidget: (context, url, error) => Container(
            color: cs.surfaceContainerHighest,
            child: const Icon(Icons.broken_image, size: 40),
          ),
        ),
      );
    }

    if (mediaUrls.length == 2) {
      return SizedBox(
        height: 200,
        child: Row(
          spacing: DesignTokens.space2,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: CachedNetworkImage(
                  imageUrl: mediaUrls[0],
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: cs.surfaceContainerHighest,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: cs.surfaceContainerHighest,
                    child: const Icon(Icons.broken_image, size: 40),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: mediaUrls[1],
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image, size: 40),
                      ),
                    ),
                    // Play icon for videos
                    if (mediaUrls[1].endsWith('.mp4') ||
                        mediaUrls[1].endsWith('.mov') ||
                        mediaUrls[1].contains('video')) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (mediaUrls.length >= 3) {
      return SizedBox(
        height: 200,
        child: Row(
          spacing: DesignTokens.space2,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: CachedNetworkImage(
                  imageUrl: mediaUrls[0],
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: cs.surfaceContainerHighest,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: cs.surfaceContainerHighest,
                    child: const Icon(Icons.broken_image, size: 40),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: mediaUrls[1],
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image, size: 40),
                      ),
                    ),
                    // Play icon for videos
                    if (mediaUrls[1].endsWith('.mp4') ||
                        mediaUrls[1].endsWith('.mov') ||
                        mediaUrls[1].contains('video')) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                child: Stack(
                  children: [
                    CachedNetworkImage(
                      imageUrl: mediaUrls[2],
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: cs.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image, size: 40),
                      ),
                    ),
                    // +N indicator for more than 3 images
                    if (mediaUrls.length > 3) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(DesignTokens.radiusSm),
                            bottomRight: Radius.circular(DesignTokens.radiusSm),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '+${mediaUrls.length - 2}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Engagement item (likes, comments, reposts)
class _EngagementItem extends StatelessWidget {
  final IconData icon;
  final int count;
  final Color color;

  const _EngagementItem({
    required this.icon,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          _formatCount(count),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ],
    );
  }

  String _formatCount(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }
}

void _showBookmarkMenu(
  BuildContext context,
  PostModel post,
  VoidCallback? onOpen,
  VoidCallback? onRemove,
) {
  showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.open_in_new_rounded, size: 20),
            title: const Text('Open post'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              if (onOpen != null) {
                onOpen();
              } else {
                context.push('/post/${Uri.encodeComponent(post.id)}');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.bookmark_remove_outlined, size: 20),
            title: const Text('Remove bookmark'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onRemove?.call();
            },
          ),
        ],
      ),
    ),
  );
}
