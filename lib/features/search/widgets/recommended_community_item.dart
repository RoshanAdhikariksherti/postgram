import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class RecommendedCommunityItem extends StatelessWidget {
  final Community community;
  final VoidCallback? onJoin;
  final bool isPending;

  const RecommendedCommunityItem({
    super.key,
    required this.community,
    required this.onJoin,
    this.isPending = false,
  });

  @override
  Widget build(BuildContext context) {

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space3,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DesignTokens.space2),
              image: community.iconUrl != null
                  ? DecorationImage(
                      image: NetworkImage(community.iconUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
              color: context.palette.surface,
            ),
            child: community.iconUrl == null
                ? Icon(
                    community.kind == SearchEntityType.channel
                        ? Icons.campaign_outlined
                        : Icons.group_outlined,
                    color: context.palette.textMuted,
                    size: 18,
                  )
                : null,
          ),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  community.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${community.kind.label} · ${community.formattedMemberCount}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: context.palette.textMuted,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (community.isJoined) ...[
                      const SizedBox(width: DesignTokens.space2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: DesignTokens.space1,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.brand
                              .withValues(alpha: 0.1),
                          borderRadius:
                              BorderRadius.circular(DesignTokens.space1),
                        ),
                        child: Text(
                          'Joined',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: context.palette.brand,
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: DesignTokens.space2),
          if (community.canToggleMembership)
            OutlinedButton(
              onPressed: isPending ? null : onJoin,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space1,
                ),
                side: BorderSide(
                  color: community.isJoined
                      ? (context.palette.border)
                      : context.palette.brand,
                ),
              ),
              child: isPending
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      community.isJoined ? 'Leave' : 'Join',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: community.isJoined
                                ? (context.palette.textMuted)
                                : context.palette.brand,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
            ),
        ],
      ),
    );
  }
}
