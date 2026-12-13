import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';

class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    final appearance = ref.watch(themeControllerProvider);
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitleWithLogo(child: const Text(
          'Account Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        )),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Profile & Username',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Edit Profile & Username'),
            subtitle: const Text(
              'Change display name, bio, and unique username handle',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.go('/edit-profile'),
          ),
          const Divider(height: 32),
          Text(
            'Account Authentication',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('Change Email'),
            subtitle: Text(user?.email ?? 'No email linked'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () async {
              if (user?.email != null) {
                await ref
                    .read(authRepositoryProvider)
                    .updateEmail(user!.email!);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Verification email sent to update email address.',
                    ),
                  ),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: const Text('Change Phone Number'),
            subtitle: Text(user?.phoneNumber ?? 'Not linked (Tap to verify)'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.go('/phone-auth'),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Change Password'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () async {
              if (user?.email != null) {
                await ref
                    .read(authRepositoryProvider)
                    .sendPasswordResetEmail(user!.email!);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password reset email sent!')),
                );
              }
            },
          ),
          const Divider(height: 32),
          Text(
            'Appearance',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: const Text('Theme'),
            subtitle: Text(appearance.label),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => _showThemeDialog(context, ref, appearance),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('Feed Preferences'),
            subtitle: const Text('Personalize what you see in your feed'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.go('/settings/feed-preferences'),
          ),
          const Divider(height: 32),
          Text(
            'Privacy & Security',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.security_outlined),
            title: const Text('Manage Active Sessions'),
            subtitle: const Text(
              'Current device active on Postgram Web/Mobile',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => context.go('/settings/sessions'),
          ),
          ListTile(
            leading: Icon(Icons.power_settings_new, color: palette.caution),
            title: Text(
              'Deactivate Account',
              style: TextStyle(color: palette.caution),
            ),
            subtitle: const Text('Temporarily hide your profile and posts'),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Deactivate Account'),
                  content: const Text(
                    'Are you sure you want to temporarily deactivate your Postgram account?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () async {
                        if (user != null) {
                          final profile = await ref
                              .read(profileRepositoryProvider)
                              .getUserProfile(user.uid);
                          if (profile != null) {
                            await ref
                                .read(profileRepositoryProvider)
                                .updateProfile(
                                  profile.copyWith(isDeactivated: true),
                                );
                          }
                          await ref.read(authRepositoryProvider).signOut();
                          if (context.mounted) context.go('/login');
                        }
                      },
                      child: Text(
                        'Deactivate',
                        style: TextStyle(color: palette.caution),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const Divider(height: 32),
          ListTile(
            leading: Icon(Icons.logout, color: palette.caution),
            title: Text(
              'Log Out',
              style: TextStyle(
                color: palette.caution,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) context.go('/login');
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_forever, color: palette.negative),
            title: Text(
              'Delete Account',
              style: TextStyle(
                color: palette.negative,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () async {
              try {
                await ref.read(authRepositoryProvider).deleteAccount();
                if (context.mounted) context.go('/login');
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Error: $e. Please re-authenticate before deleting account.',
                    ),
                    backgroundColor: palette.negative,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

void _showThemeDialog(
  BuildContext context,
  WidgetRef ref,
  AppearanceSetting current,
) {
  showDialog(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Choose theme'),
      children: [
        RadioGroup<AppearanceSetting>(
          groupValue: current,
          onChanged: (value) async {
            Navigator.of(dialogContext).pop();
            if (value != null) {
              final synced = await ref
                  .read(settingsControllerProvider.notifier)
                  .setTheme(value);
              if (!synced && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Theme saved on this device; account sync failed.',
                    ),
                  ),
                );
              }
            }
          },
          child: Column(
            children: [
              for (final option in AppearanceSetting.values)
                RadioListTile<AppearanceSetting>(
                  value: option,
                  title: Text(option.label),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
