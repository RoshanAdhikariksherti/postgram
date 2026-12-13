import 'package:flutter/material.dart';
import '../models/search_models.dart';
import 'package:postgram/core/theme/design_tokens.dart';
class RecommendedAccountItem extends StatelessWidget {
  final RecommendedAccount account;
  final VoidCallback? onFollow;
  final bool isPending;

  const RecommendedAccountItem({
    super.key,
    required this.account,
    required this.onFollow,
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
          CircleAvatar(
            radius: 18,
            backgroundImage: account.avatarUrl != null
                ? NetworkImage(account.avatarUrl!)
                : null,
            backgroundColor: context.palette.surface,
            child: account.avatarUrl == null
                ? Icon(
                    Icons.person_outline,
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        account.username,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: context.palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (account.isVerified) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.verified_rounded,
                        color: context.palette.info,
                        size: 14,
                      ),
                    ],
                  ],
                ),
                if (account.displayName.isNotEmpty &&
                    account.displayName != account.username) ...[
                  const SizedBox(height: 2),
                  Text(
                    account.displayName,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.palette.textMuted,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  account.formattedFollowerCount,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.palette.textMuted,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: DesignTokens.space2),
          if (account.isCurrentUser)
            Text(
              'You',
              style: Theme.of(context).textTheme.labelMedium,
            )
          else
            OutlinedButton(
              onPressed:
                  account.isFollowRequested || isPending ? null : onFollow,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space1,
                ),
                side: BorderSide(
                  color: account.isFollowing || account.isFollowRequested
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
                      account.isFollowRequested
                          ? 'Requested'
                          : account.isFollowing
                              ? 'Following'
                              : 'Follow',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color:
                                account.isFollowing || account.isFollowRequested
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
