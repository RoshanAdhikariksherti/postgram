import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Profile Settings Screen matching a (61).png
class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final pageBg = palette.background;
    final primaryViolet = palette.brand;
    final textDark = palette.textPrimary;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final profile = currentUser == null
        ? null
        : ref.watch(profileStreamProvider(currentUser.uid)).valueOrNull;
    final visibilitySubtitle = profile == null
        ? 'Loading your account visibility…'
        : profile.isPrivate
            ? 'Private • Only approved followers can see your posts'
            : 'Public • Anyone can see your public posts';

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: primaryViolet, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/profile'),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Profile Settings',
          style: TextStyle(
            color: textDark,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        )),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          // 1. Profile Visibility
          _buildSettingsGroup(
            context,
            title: 'Profile Visibility',
            subtitle: 'Manage who can see your profile and posts',
            items: [
              _SettingsItemData(
                icon: Icons.language_rounded,
                title: 'Public or Private Account',
                subtitle: visibilitySubtitle,
                onTap: () => context.push('/settings/privacy'),
              ),
              _SettingsItemData(
                icon: Icons.search_rounded,
                title: 'Profile discovery',
                subtitle: 'Control who can find your profile',
                onTap: () => context.push('/settings/privacy'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Profile Information
          _buildSettingsGroup(
            context,
            title: 'Profile Information',
            subtitle: 'Update your profile details and media',
            items: [
              _SettingsItemData(
                icon: Icons.badge_outlined,
                title: 'Edit profile',
                subtitle: 'Name, username, bio and more',
                onTap: () => context.push('/edit-profile'),
              ),
              _SettingsItemData(
                icon: Icons.camera_alt_outlined,
                title: 'Profile photo',
                subtitle: 'Add or change your profile picture',
                onTap: () => context.push('/edit-profile-photo'),
              ),
              _SettingsItemData(
                icon: Icons.image_outlined,
                title: 'Cover photo',
                subtitle: 'Add or change your cover image',
                onTap: () => context.push('/edit-cover'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3. Social Controls
          _buildSettingsGroup(
            context,
            title: 'Social Controls',
            subtitle: 'Manage who can interact with you',
            items: [
              _SettingsItemData(
                icon: Icons.people_outline_rounded,
                title: 'Follow permissions',
                subtitle: 'Who can follow you and see your followers',
                onTap: () => context.push('/followers'),
              ),
              _SettingsItemData(
                icon: Icons.alternate_email_rounded,
                title: 'Mention permissions',
                subtitle: 'Who can mention you in posts and comments',
                onTap: () => context.push('/settings/privacy'),
              ),
              _SettingsItemData(
                icon: Icons.local_offer_outlined,
                title: 'Tagging permissions',
                subtitle: 'Who can tag you in posts',
                onTap: () => context.push('/settings/privacy'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. Content
          _buildSettingsGroup(
            context,
            title: 'Content',
            subtitle: 'Manage the content on your profile',
            items: [
              _SettingsItemData(
                icon: Icons.bookmark_outline_rounded,
                title: 'Pinned posts',
                subtitle: 'Manage posts pinned to your profile',
                onTap: () => currentUser == null
                    ? null
                    : context.push(
                        '/profile/${currentUser.uid}/pinned',
                        extra: {
                          'username': profile?.username,
                          'displayName': profile?.displayName,
                        },
                      ),
              ),
              _SettingsItemData(
                icon: Icons.tune_rounded,
                title: 'Profile display preferences',
                subtitle: 'Choose what others see on your profile',
                onTap: () => context.push('/settings/feed-preferences'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 5. Account
          _buildSettingsGroup(
            context,
            title: 'Account',
            subtitle: 'Manage your account settings and information',
            items: [
              _SettingsItemData(
                icon: Icons.verified_user_outlined,
                title: 'Verification information',
                subtitle: 'Verify your identity for a verified badge',
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Verification'),
                    content: const Text(
                      'Identity verification requests are not supported in this build.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ),
              _SettingsItemData(
                icon: Icons.content_copy_rounded,
                title: 'Copy profile link',
                subtitle: 'Copy a link to your Postgram profile',
                onTap: () async {
                  final user = ref.read(authRepositoryProvider).currentUser;
                  if (user == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Sign in to share your profile.')),
                    );
                    return;
                  }
                  final url =
                      '${AppConstants.deepLinkPrefix}/profile/${Uri.encodeComponent(user.uid)}';
                  try {
                    await Clipboard.setData(ClipboardData(text: url));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Profile link copied to clipboard.')),
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Could not copy the profile link.')),
                    );
                  }
                },
              ),
              _SettingsItemData(
                icon: Icons.link_rounded,
                title: 'Profile link',
                subtitle: 'Your Postgram profile link',
                onTap: () => context.push('/add-link'),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<_SettingsItemData> items,
  }) {
    final palette = context.palette;
    final textDark = palette.textPrimary;
    final textMuted = palette.textMuted;
    final dividerColor = palette.border;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          // Items
          ...List.generate(items.length, (index) {
            final item = items[index];
            return Column(
              children: [
                ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: palette.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, color: palette.brand, size: 20),
                  ),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      color: textDark,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    item.subtitle,
                    style: TextStyle(
                      color: textMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: textMuted,
                    size: 20,
                  ),
                  onTap: item.onTap,
                ),
                if (index < items.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 64),
                    child:
                        Divider(height: 1, thickness: 1, color: dividerColor),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _SettingsItemData {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  _SettingsItemData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
