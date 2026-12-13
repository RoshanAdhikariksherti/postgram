import 'package:flutter/material.dart';
import 'package:postgram/models/explore_post_model.dart';
import 'package:postgram/utils/theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class ExplorePostCard extends StatelessWidget {
  final ExplorePost post;
  final bool isLarge;

  const ExplorePostCard({
    super.key,
    required this.post,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Post image
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kBorderRadiusLG),
            image: DecorationImage(
              image: AssetImage(post.imageUrl),
              fit: BoxFit.cover,
            ),
          ),
          child: _buildVideoOverlay(),
        ),

        // Post info overlay
        Positioned(
          bottom: kSpacingMD,
          left: kSpacingMD,
          right: kSpacingMD,
          child: Container(
            padding: const EdgeInsets.all(kSpacingSM),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(kBorderRadiusMD),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundImage: AssetImage(post.authorAvatar),
                  backgroundColor: PostgramColors.grayExtraLight,
                ),
                const SizedBox(width: kSpacingXS),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        post.author,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: PostgramColors.text,
                        ),
                      ),
                      Text(
                        post.title,
                        style: const TextStyle(
                          fontSize: 10,
                          color: PostgramColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (post.additionalCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kSpacingXS,
                      vertical: kSpacingXS,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.brandSoft,
                      borderRadius: BorderRadius.circular(kBorderRadiusFull),
                    ),
                    child: Text(
                      '+${post.additionalCount}',
                      style: TextStyle(
                        fontSize: 10,
                        color: context.palette.brand,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Trending badge
        if (post.isTrending)
          Positioned(
            top: kSpacingMD,
            left: kSpacingMD,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpacingSM,
                vertical: kSpacingXS,
              ),
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(kBorderRadiusFull),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.trending_up,
                    color: Colors.white,
                    size: 12,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Trending',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVideoOverlay() {
    if (post.isVideo) {
      return Positioned.fill(
        child: Align(
          alignment: Alignment.center,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
    }
    return const SizedBox();
  }
}
