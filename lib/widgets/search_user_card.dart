import 'package:flutter/material.dart';
import 'package:postgram/models/search_model.dart';
import 'package:postgram/utils/theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class SearchUserCard extends StatelessWidget {
  final SearchResultUser user;

  const SearchUserCard({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: kSpacingMD),
      padding: const EdgeInsets.all(kSpacingMD),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(kBorderRadiusLG),
        border: Border.all(color: PostgramColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Stack(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundImage: AssetImage(user.avatar),
                backgroundColor: PostgramColors.grayExtraLight,
              ),
              if (user.isVerified)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.palette.brand,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(width: kSpacingMD),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      user.displayName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: PostgramColors.text,
                      ),
                    ),
                    if (user.isVerified)
                      Icon(
                        Icons.verified,
                        color: context.palette.brand,
                        size: 16,
                      ),
                  ],
                ),
                Text(
                  user.username,
                  style: const TextStyle(
                    fontSize: 14,
                    color: PostgramColors.textSecondary,
                  ),
                ),
                const SizedBox(height: kSpacingXS),
                Text(
                  user.bio,
                  style: const TextStyle(
                    fontSize: 14,
                    color: PostgramColors.text,
                    height: 1.4,
                  ),
                ),
                if (user.followedBy.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: kSpacingXS),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: PostgramColors.grayExtraLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.group,
                            size: 12,
                            color: PostgramColors.gray,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Followed by ${user.followedBy}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: PostgramColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Follow button
          ElevatedButton(
            onPressed: () {
              // Follow user
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: kSpacingMD,
                vertical: kSpacingXS,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(kBorderRadiusFull),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Follow'),
                SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
