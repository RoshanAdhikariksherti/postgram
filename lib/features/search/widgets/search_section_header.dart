import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class SearchSectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeMore;
  final String? seeMoreText;

  const SearchSectionHeader({
    super.key,
    required this.title,
    this.onSeeMore,
    this.seeMoreText = 'See more',
  });

  @override
  Widget build(BuildContext context) {

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space3,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.palette.textPrimary,
                ),
          ),
          if (onSeeMore != null) ...[
            TextButton(
              onPressed: onSeeMore,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                seeMoreText!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.palette.brand,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
