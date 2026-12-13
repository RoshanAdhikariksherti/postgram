import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Post card exactly matching crosscheck a (102) — the home feed card.
///
/// White rounded card on lavender bg. Avatar + verified + time · category.
/// "Recommended for you" pill. Post text with colored hashtags. Large media
/// with play overlay. "Followed by X and N others" avatar stack. Engagement
/// row: ❤️ count | 💬 count | 🔄 count | 🔖 Save | Share.
class PostCardV2 extends StatelessWidget {
  const PostCardV2({
    super.key,
    required this.username,
    this.displayName,
    this.avatarUrl,
    this.isVerified = false,
    this.timeAgo = '2h ago',
    this.category,
    this.text = '',
    this.mediaColor,
    this.mediaIcon,
    this.isVideo = false,
    this.followedBy,
    this.followedCount = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.repostCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.recommendedForYou = false,
    this.onLike,
    this.onComment,
    this.onRepost,
    this.onSave,
    this.onShare,
    this.onMore,
    this.onTap,
  });

  final String username;
  final String? displayName;
  final String? avatarUrl;
  final bool isVerified;
  final String timeAgo;
  final String? category;
  final String text;
  final Color? mediaColor;
  final IconData? mediaIcon;
  final bool isVideo;
  final String? followedBy;
  final int followedCount;
  final int likeCount;
  final int commentCount;
  final int repostCount;
  final bool isLiked;
  final bool isSaved;
  final bool recommendedForYou;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onRepost;
  final VoidCallback? onSave;
  final VoidCallback? onShare;
  final VoidCallback? onMore;
  final VoidCallback? onTap;

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: Row(
                children: [
                  // Avatar with verified badge
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AvatarWidget(
                        photoUrl: avatarUrl,
                        name: displayName ?? username,
                        radius: 20,
                      ),
                      if (isVerified)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: Color(0xFF7C3AED),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),

                  // Name + time · category
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName ?? username,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: context.palette.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          category != null
                              ? '$timeAgo · $category'
                              : timeAgo,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8C86A3),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Recommended for you badge
                  if (recommendedForYou)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDE9FE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome,
                              size: 12, color: Color(0xFF7C3AED)),
                          SizedBox(width: 4),
                          Text(
                            'Recommended for you',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF7C3AED),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // More button
                  IconButton(
                    onPressed: onMore ?? onTap,
                    icon: const Icon(Icons.more_horiz,
                        size: 18, color: Color(0xFF8C86A3)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

            // Post text
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: _buildRichText(context, text),
              ),

            // Media
            if (mediaColor != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                mediaColor!.withValues(alpha: 0.7),
                                mediaColor!,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              mediaIcon ?? Icons.landscape_rounded,
                              size: 48,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        if (isVideo)
                          Center(
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                size: 32,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

            // Followed by
            if (followedBy != null || followedCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Row(
                  children: [
                    // Avatar stack
                    SizedBox(
                      width: followedCount > 0 ? 52 : 22,
                      height: 22,
                      child: Stack(
                        children: [
                          for (int i = 0; i < 4; i++)
                            Positioned(
                              left: i * 13.0,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 2),
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xFF8B5CF6)
                                          .withValues(alpha: 0.7),
                                      const Color(0xFF6D28D9),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        followedCount > 0
                            ? 'Followed by $followedBy and $followedCount others'
                            : 'Followed by $followedBy',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF8C86A3),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

            // Engagement row
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Row(
                children: [
                  // Like
                  GestureDetector(
                    onTap: onLike,
                    child: Row(
                      children: [
                        Icon(
                          isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 20,
                          color: isLiked
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF8C86A3),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _fmtCount(likeCount),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isLiked
                                ? const Color(0xFFEF4444)
                                : context.palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),

                  // Comment
                  GestureDetector(
                    onTap: onComment,
                    child: Row(
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded,
                            size: 18, color: Color(0xFF8C86A3)),
                        const SizedBox(width: 5),
                        Text(
                          _fmtCount(commentCount),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: context.palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),

                  // Repost
                  GestureDetector(
                    onTap: onRepost,
                    child: Row(
                      children: [
                        const Icon(Icons.repeat_rounded,
                            size: 20, color: Color(0xFF8C86A3)),
                        const SizedBox(width: 5),
                        Text(
                          _fmtCount(repostCount),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: context.palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),

                  // Save
                  GestureDetector(
                    onTap: onSave,
                    child: Row(
                      children: [
                        Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 20,
                          color: isSaved
                              ? const Color(0xFF7C3AED)
                              : const Color(0xFF8C86A3),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isSaved ? 'Saved' : 'Save',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: isSaved
                                ? const Color(0xFF7C3AED)
                                : context.palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Share
                  GestureDetector(
                    onTap: onShare,
                    child: const Icon(Icons.share_outlined,
                        size: 18, color: Color(0xFF8C86A3)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRichText(BuildContext context, String text) {
    final words = text.split(' ');
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: 14,
          height: 1.45,
          color: context.palette.textPrimary,
        ),
        children: words.map((w) {
          if (w.startsWith('#')) {
            return TextSpan(
              text: '$w ',
              style: const TextStyle(
                color: Color(0xFF7C3AED),
                fontWeight: FontWeight.w600,
              ),
            );
          }
          return TextSpan(text: '$w ');
        }).toList(),
      ),
    );
  }
}
