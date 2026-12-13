import 'package:flutter/material.dart';
import 'package:postgram/models/profile_model.dart';
import 'package:postgram/utils/theme.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class ProfileHeader extends StatelessWidget {
  final Profile profile;
  final bool isCurrentUser;
  final Function(bool)? onFollowPressed;
  final Function()? onMessagePressed;

  const ProfileHeader({
    super.key,
    required this.profile,
    this.isCurrentUser = false,
    this.onFollowPressed,
    this.onMessagePressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Profile picture
        Center(
          child: Stack(
            children: [
              CircleAvatar(
                radius: 50,
                backgroundImage: AssetImage(profile.avatar),
                backgroundColor: PostgramColors.grayExtraLight,
                child: Image.asset(
                  profile.avatar,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.person,
                    size: 50,
                    color: PostgramColors.gray,
                  ),
                ),
              ),
              if (profile.isVerified)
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
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: kSpacingSM),

        // Username and bio
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacingMD),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Username
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    profile.displayName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: PostgramColors.text,
                    ),
                  ),
                  const SizedBox(width: kSpacingXS),
                  if (profile.isVerified)
                    Icon(
                      Icons.verified,
                      color: context.palette.brand,
                      size: 20,
                    ),
                ],
              ),

              // Handle/username
              Text(
                profile.username,
                style: const TextStyle(
                  fontSize: 16,
                  color: PostgramColors.textSecondary,
                ),
              ),

              const SizedBox(height: kSpacingXS),

              // Location
              if (profile.location != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.location_on,
                      size: 16,
                      color: PostgramColors.gray,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      profile.location!,
                      style: const TextStyle(
                        fontSize: 14,
                        color: PostgramColors.textSecondary,
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: kSpacingSM),

              // Bio
              if (profile.bio != null && profile.bio!.isNotEmpty)
                Text(
                  profile.bio!,
                  style: const TextStyle(
                    fontSize: 14,
                    color: PostgramColors.text,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        ),

        const SizedBox(height: kSpacingMD),

        // Stats
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacingMD),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStat('${profile.stats.followers}', 'Followers'),
              _buildStat('${profile.stats.following}', 'Following'),
              _buildStat('${profile.stats.posts}', 'Posts'),
            ],
          ),
        ),

        const SizedBox(height: kSpacingMD),

        // Action Buttons
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacingMD),
          child: Row(
            children: [
              // Following Button
              Expanded(
                child: ElevatedButton(
                  onPressed: () => onFollowPressed?.call(!profile.isFollowing),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: profile.isFollowing
                        ? context.palette.brand
                        : Colors.white,
                    foregroundColor: profile.isFollowing
                        ? Colors.white
                        : context.palette.brand,
                    padding: const EdgeInsets.symmetric(vertical: kSpacingSM),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(kBorderRadiusFull),
                      side: BorderSide(
                        color: profile.isFollowing
                            ? context.palette.brand
                            : PostgramColors.border,
                      ),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        profile.isFollowing ? 'Following' : 'Follow',
                      ),
                      if (profile.isFollowing)
                        const Icon(Icons.arrow_drop_down, size: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: kSpacingSM),

              // Message Button
              Expanded(
                child: OutlinedButton(
                  onPressed: onMessagePressed,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PostgramColors.text,
                    backgroundColor: context.palette.surface,
                    padding: const EdgeInsets.symmetric(vertical: kSpacingSM),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(kBorderRadiusFull),
                    ),
                    side: const BorderSide(color: PostgramColors.border),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: const Text('Message'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: kSpacingMD),
      ],
    );
  }

  Widget _buildStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: PostgramColors.text,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: PostgramColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
