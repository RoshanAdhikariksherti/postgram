import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class SuggestedQueryItem extends StatelessWidget {
  final SuggestedQuery query;
  final VoidCallback onTap;

  const SuggestedQueryItem({
    super.key,
    required this.query,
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
              Icons.search,
              color: context.palette.textMuted,
              size: 16,
            ),
            const SizedBox(width: DesignTokens.space3),
            Expanded(
              child: Text(
                query.query,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.palette.textPrimary,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
