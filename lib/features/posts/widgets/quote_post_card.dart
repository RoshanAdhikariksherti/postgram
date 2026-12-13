import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Quote Post Card - Displays a quote post with the original quoted post
class QuotePostCard extends StatelessWidget {
  final PostModel quotePost;
  final bool showActions;

  const QuotePostCard({
    super.key,
    required this.quotePost,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    // Get the original post being quoted
    final originalPost = quotePost.originalPost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quote post header and content
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DesignTokens.space4,
            DesignTokens.space3,
            DesignTokens.space4,
            DesignTokens.space2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quote post header
              Row(
                children: [
                  // Avatar
                  GestureDetector(
                    onTap: () => context.go('/profile/${quotePost.authorUid}'),
                    child: AvatarWidget(
                      photoUrl: quotePost.authorPhotoUrl,
                      name: quotePost.displayNameOrUsername,
                      radius: 22,
                    ),
                  ),

                  const SizedBox(width: DesignTokens.space3),

                  // User info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              quotePost.displayNameOrUsername,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (quotePost.authorIsVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified,
                                size: 14,
                                color: DesignTokens.brand,
                              ),
                            ],
                            const SizedBox(width: 4),
                            Text(
                              '·',
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              timeago.format(quotePost.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Menu
                  IconButton(
                    icon: const Icon(Icons.more_vert, size: 18),
                    onPressed: () => copyShareLink(
                      context,
                      '/post/${originalPost?.id ?? ''}',
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              const SizedBox(height: DesignTokens.space2),

              // Quote content
              Text(
                quotePost.content,
                style: textTheme.bodyMedium?.copyWith(
                  color: cs.onSurface,
                  fontSize: 16,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: DesignTokens.space2),

              // Replying to indicator
              if (originalPost != null) ...[
                Row(
                  children: [
                    const Icon(
                      Icons.arrow_forward,
                      size: 14,
                      color: DesignTokens.brand,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Replying to',
                      style: textTheme.bodySmall?.copyWith(
                        color: DesignTokens.brand,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      originalPost.displayNameOrUsername,
                      style: textTheme.bodySmall?.copyWith(
                        color: DesignTokens.brand,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '·',
                      style: textTheme.bodySmall?.copyWith(
                        color: DesignTokens.brand,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        originalPost.content,
                        style: textTheme.bodySmall?.copyWith(
                          color: DesignTokens.brand,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: DesignTokens.space3),

                // Original post (quoted)
                _QuotedPostCard(quotedPost: originalPost),

                const SizedBox(height: DesignTokens.space3),

                // Engagement stats for original post
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      originalPost.location ?? 'Location',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: DesignTokens.space2),

                // Original post engagement
                Row(
                  children: [
                    Icon(
                      Icons.favorite_border,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatCount(originalPost.likesCount),
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatCount(originalPost.commentsCount),
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space3),
                    Icon(Icons.repeat, size: 16, color: cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      _formatCount(originalPost.repostsCount),
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: DesignTokens.space2),

                // View more replies
                if (originalPost.commentsCount > originalPost.repostsCount) ...[
                  GestureDetector(
                    onTap: () => context.push(
                      '/post/${Uri.encodeComponent(originalPost.id)}',
                    ),
                    child: Text(
                      'View 12 more replies',
                      style: textTheme.bodySmall?.copyWith(
                        color: DesignTokens.brand,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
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

/// Quoted Post Card - Shows the original post being quoted
class _QuotedPostCard extends StatelessWidget {
  final PostModel quotedPost;

  const _QuotedPostCard({required this.quotedPost});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(color: cs.outlineVariant, width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quoted post header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space3,
                DesignTokens.space3,
                DesignTokens.space3,
                DesignTokens.space2,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => context.go('/profile/${quotedPost.authorUid}'),
                    child: AvatarWidget(
                      photoUrl: quotedPost.authorPhotoUrl,
                      name: quotedPost.displayNameOrUsername,
                      radius: 18,
                    ),
                  ),
                  const SizedBox(width: DesignTokens.space2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              quotedPost.displayNameOrUsername,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            if (quotedPost.authorIsVerified) ...[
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
                          '${quotedPost.displayNameOrUsername} · ${timeago.format(quotedPost.createdAt)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Quoted post content
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space3,
              ),
              child: Text(
                quotedPost.content,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurface,
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: DesignTokens.space2),

            // Quoted post media
            if (quotedPost.mediaUrls.isNotEmpty) ...[
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(DesignTokens.radiusMd),
                  bottomRight: Radius.circular(DesignTokens.radiusMd),
                ),
                child: CachedNetworkImage(
                  imageUrl: quotedPost.mediaUrls.first,
                  fit: BoxFit.cover,
                  width: double.infinity,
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
            ],
          ],
        ),
      ),
    );
  }
}
