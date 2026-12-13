import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class TrendingSearchItem extends StatelessWidget {
  final TrendingSearch trendingSearch;
  final VoidCallback onTap;

  const TrendingSearchItem({
    super.key,
    required this.trendingSearch,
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
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.palette.brand.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(DesignTokens.space2),
              ),
              child: Text(
                trendingSearch.rank.toString(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.palette.brand,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            const SizedBox(width: DesignTokens.space2),
            Icon(
              Icons.arrow_upward,
              color: context.palette.brand,
              size: 14,
            ),
            const SizedBox(width: DesignTokens.space2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trendingSearch.query,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    trendingSearch.postCount < 1000
                        ? '${trendingSearch.postCount} posts'
                        : '${(trendingSearch.postCount / 1000).toStringAsFixed(1)}K posts',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.palette.textMuted,
                        ),
                  ),
                ],
              ),
            ),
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
