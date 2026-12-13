import 'package:flutter/material.dart';
import 'package:postgram/models/user_suggestion_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Widget for displaying a user suggestion card in the People You May Know screen.
class UserSuggestionCard extends StatelessWidget {
  final UserSuggestion user;
  final VoidCallback onFollowPressed;
  final VoidCallback? onMorePressed;

  const UserSuggestionCard({
    super.key,
    required this.user,
    required this.onFollowPressed,
    this.onMorePressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Profile picture
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              image: DecorationImage(
                image: AssetImage(user.avatar),
                fit: BoxFit.cover,
              ),
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
          const SizedBox(width: 12),

          // User info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Name and verified badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      user.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (user.isVerified)
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: context.palette.brand,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),

                // Mutual connections
                if (user.mutualConnections > 0)
                  Row(
                    children: [
                      const Icon(
                        Icons.people,
                        size: 14,
                        color: Color(0xFF5D5A6B),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${user.mutualConnections} mutual connections',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),

                // Bio
                if (user.bio.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      user.bio,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.palette.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),

          // Follow button
          ElevatedButton.icon(
            onPressed: onFollowPressed,
            icon: const Icon(Icons.person_add, size: 16),
            label: const Text('Follow'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.brand,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              elevation: 0,
            ),
          ),

          // More options menu
          if (onMorePressed != null)
            IconButton(
              icon: const Icon(Icons.more_vert, size: 20),
              onPressed: onMorePressed,
              color: const Color(0xFF5D5A6B),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}
