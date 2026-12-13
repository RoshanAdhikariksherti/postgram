import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class PopularHashtagItem extends StatelessWidget {
  final PopularHashtag hashtag;
  final VoidCallback onTap;

  const PopularHashtagItem({
    super.key,
    required this.hashtag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space4,
          vertical: DesignTokens.space3,
        ),
        child: Row(
          children: [
            Icon(
              Icons.tag,
              color: context.palette.brand,
              size: 16,
            ),
            const SizedBox(width: DesignTokens.space3),
            Expanded(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '#',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: context.palette.brand,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    TextSpan(
                      text: hashtag.tag,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: context.palette.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              hashtag.postCount < 1000
                  ? '${hashtag.postCount} posts'
                  : '${(hashtag.postCount / 1000).toStringAsFixed(1)}K posts',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.palette.textMuted,
                  ),
            ),
            const SizedBox(width: DesignTokens.space2),
            Icon(
              Icons.chevron_right,
              color: context.palette.textMuted,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
