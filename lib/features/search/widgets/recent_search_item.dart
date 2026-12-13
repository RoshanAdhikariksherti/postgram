import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class RecentSearchItem extends StatelessWidget {
  final RecentSearch search;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const RecentSearchItem({
    super.key,
    required this.search,
    required this.onTap,
    required this.onRemove,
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
              Icons.history,
              color: context.palette.textMuted,
              size: 18,
            ),
            const SizedBox(width: DesignTokens.space3),
            Expanded(
              child: Text(
                search.query,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.palette.textPrimary,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.close,
                color: context.palette.textMuted,
                size: 16,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}
