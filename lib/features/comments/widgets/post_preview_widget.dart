import 'package:flutter/material.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:postgram/core/design_system/typography.dart';

import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/comments/widgets/link_preview_widget.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Widget to display a preview of the post being commented on
class PostPreviewWidget extends StatelessWidget {
  final PostModel post;
  final bool showFullContent;

  const PostPreviewWidget({
    super.key,
    required this.post,
    this.showFullContent = true,
  });

  // Extract first URL from content if it exists
  String? _extractFirstUrl() {
    final urlRegex = RegExp(
      r'https?://(?:www\.)?[a-zA-Z0-9-]+\.[a-zA-Z]{2,}(?:/[^\s]*)?',
    );
    final match = urlRegex.firstMatch(post.content);
    return match?.group(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    final firstUrl = _extractFirstUrl();

    return Container(
      margin: const EdgeInsets.only(bottom: PostgramSpacing.space4),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDarkMode ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
        border: Border.all(
          color: isDarkMode ? context.palette.border : context.palette.border,
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarWidget(
                photoUrl: post.authorPhotoUrl,
                name: post.displayNameOrUsername,
                radius: 20,
              ),
              const SizedBox(width: PostgramSpacing.space2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          post.displayNameOrUsername,
                          style: TextStyle(
                            fontFamily: PostgramTypography.fontFamily,
                            fontSize: PostgramTypography.body,
                            fontWeight: PostgramTypography.weightSemiBold,
                            color: textColor,
                          ),
                        ),
                        if (post.authorIsVerified) ...[
                          const SizedBox(width: PostgramSpacing.space1),
                          Icon(
                            Icons.verified_rounded,
                            color: context.palette.info,
                            size: 16,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: subtitleColor,
                  size: 20,
                ),
                onPressed: () => copyShareLink(context, '/post/${post.id}'),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space2),

          // Post content
          Text(
            post.content,
            style: TextStyle(
              fontFamily: PostgramTypography.fontFamily,
              fontSize: PostgramTypography.body,
              color: textColor,
              height: PostgramTypography.lineHeightRelaxed,
            ),
            maxLines: showFullContent ? null : 3,
            overflow: showFullContent ? null : TextOverflow.ellipsis,
          ),

          // Link preview (if URL found in content)
          if (firstUrl != null) ...[
            const SizedBox(height: PostgramSpacing.space3),
            LinkPreviewWidget(
              url: firstUrl,
              title: 'Building Scalable Apps in 2024',
              description: 'Key insights and best practices for...',
              domain: 'blog.dev',
              imageUrl: post.mediaUrls.isNotEmpty ? post.mediaUrls.first : null,
            ),
          ],

          // Post metadata and engagement
          const SizedBox(height: PostgramSpacing.space3),
          Row(
            children: [
              // Likes
              Row(
                children: [
                  Icon(
                    Icons.favorite_rounded,
                    color: context.palette.negative,
                    size: 18,
                  ),
                  const SizedBox(width: PostgramSpacing.space1),
                  Text(
                    '${post.likesCount.toStringAsFixed(1)}K',
                    style: TextStyle(
                      fontFamily: PostgramTypography.fontFamily,
                      fontSize: PostgramTypography.caption,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: PostgramSpacing.space3),

              // Timestamp
              Text(
                '2 hours ago',
                style: TextStyle(
                  fontFamily: PostgramTypography.fontFamily,
                  fontSize: PostgramTypography.caption,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Simple post preview for compact display
class CompactPostPreview extends StatelessWidget {
  final String authorName;
  final String? authorUsername;
  final String? authorPhotoUrl;
  final String content;
  final String timestamp;
  final int likesCount;

  const CompactPostPreview({
    super.key,
    required this.authorName,
    this.authorUsername,
    this.authorPhotoUrl,
    required this.content,
    required this.timestamp,
    this.likesCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final textColor = isDarkMode
        ? context.palette.textPrimary
        : context.palette.textPrimary;
    final subtitleColor = isDarkMode
        ? context.palette.textSecondary
        : context.palette.textSecondary;

    return Container(
      padding: const EdgeInsets.all(PostgramSpacing.space2),
      decoration: BoxDecoration(
        color: isDarkMode ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarWidget(photoUrl: authorPhotoUrl, name: authorName, radius: 16),
          const SizedBox(width: PostgramSpacing.space2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  authorName,
                  style: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.bodySmallSize,
                    fontWeight: PostgramTypography.weightSemiBold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Text(
                  content,
                  style: TextStyle(
                    fontFamily: PostgramTypography.fontFamily,
                    fontSize: PostgramTypography.caption,
                    color: textColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: PostgramSpacing.space1),
                Row(
                  children: [
                    Icon(
                      Icons.favorite_rounded,
                      color: context.palette.negative,
                      size: 12,
                    ),
                    const SizedBox(width: PostgramSpacing.space1),
                    Text(
                      likesCount.toString(),
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.captionSmall,
                        color: subtitleColor,
                      ),
                    ),
                    const SizedBox(width: PostgramSpacing.space2),
                    Text(
                      timestamp,
                      style: TextStyle(
                        fontFamily: PostgramTypography.fontFamily,
                        fontSize: PostgramTypography.captionSmall,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
