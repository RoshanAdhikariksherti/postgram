import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/settings/models/user_settings.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// ACCOUNT SUITE
/// ============================================================================
///
/// - [AccountInformationScreen] — real facts from Firebase Auth and the
///   `users/{uid}` document.
/// - [AccountManagementScreen]  — real deactivate / reactivate / delete
///   request flow.
/// - [ConnectedAppsScreen]      — connected third-party apps persisted in
///   `users/{uid}/preferences/connected_apps`.
/// ============================================================================

class AccountInformationScreen extends ConsumerWidget {
  const AccountInformationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    if (user == null) {
      return Pk.page(context: context, title: 'Account', children: [
        const InfoNote(
          text: 'Sign in to view your account information.',
          icon: Icons.person_off_outlined,
        ),
        PrimaryButton(
          label: 'Sign in',
          icon: Icons.login_rounded,
          onPressed: () => context.go('/login'),
        ),
      ]);
    }

    final profileAsync = ref.watch(profileStreamProvider(user.uid));
    final profile = profileAsync.valueOrNull;
    final account = ref.watch(accountSnapshotProvider).valueOrNull;
    final displayName = profile?.displayName.trim().isNotEmpty == true
        ? profile!.displayName.trim()
        : user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : 'Postgram User';
    final username = profile?.username.trim().isNotEmpty == true
        ? '@${profile!.username.trim()}'
        : 'Not set';
    final email = user.email ?? account?.email ?? 'Not linked';
    final phone = user.phoneNumber ?? account?.phoneNumber ?? 'Not linked';
    final joined = account?.createdAt;

    return Pk.page(context: context, title: 'Account', children: [
      if (profileAsync.hasError)
        const InfoNote(
          text: 'Could not load your profile right now.',
          icon: Icons.cloud_off_outlined,
        ),
      PkCard(
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: profile?.photoUrl != null
                  ? NetworkImage(profile!.photoUrl!)
                  : null,
              child: profile?.photoUrl == null
                  ? Text(
                      displayName.isNotEmpty
                          ? displayName[0].toUpperCase()
                          : 'P',
                      style: const TextStyle(
                          color: Pk.violet, fontWeight: FontWeight.w800),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(displayName,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(username,
                      style: TextStyle(color: context.palette.textSecondary, fontSize: 12.5)),
                  if (profile?.isVerified == true)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: StatusPill(label: 'Verified', color: Pk.green),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _accountRow(
        context,
        icon: Icons.alternate_email_rounded,
        label: 'Email',
        value: email,
        verified: account?.isEmailVerified ?? false,
      ),
      _accountRow(
        context,
        icon: Icons.phone_rounded,
        label: 'Phone',
        value: phone,
        verified: (account?.phoneNumber ?? user.phoneNumber) != null,
      ),
      _accountRow(
        context,
        icon: Icons.badge_outlined,
        label: 'Username',
        value: username,
        verified: profile?.username.trim().isNotEmpty == true,
      ),
      _accountRow(
        context,
        icon: Icons.cake_outlined,
        label: 'Joined',
        value: joined == null
            ? 'Unknown'
            : '${joined.year}-${joined.month.toString().padLeft(2, '0')}-${joined.day.toString().padLeft(2, '0')}',
        verified: true,
      ),
      if ((account?.linkedProviders ?? <String>[]).isNotEmpty) ...[
        const SizedBox(height: 8),
        PkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Linked sign-in methods',
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final provider in account!.linkedProviders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(provider,
                      style:
                          TextStyle(color: context.palette.textSecondary, fontSize: 12)),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      PrimaryButton(
        label: 'Edit profile',
        icon: Icons.edit_outlined,
        onPressed: () => context.push('/edit-profile'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => context.push('/settings/account-management'),
        style: OutlinedButton.styleFrom(
          foregroundColor: Pk.violet,
          side: const BorderSide(color: Pk.violet),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: const Text('Account management'),
      ),
    ]);
  }

  Widget _accountRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required bool verified,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PkCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Pk.violet),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style:
                          TextStyle(color: context.palette.textSecondary, fontSize: 11.5)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            if (verified)
              const Icon(Icons.check_circle_rounded,
                  color: Pk.green, size: 16)
            else
              const Icon(Icons.error_outline_rounded,
                  color: Pk.amber, size: 16),
          ],
        ),
      ),
    );
  }
}

/// Account management — deactivate, reactivate and permanently delete.
class AccountManagementScreen extends ConsumerStatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  ConsumerState<AccountManagementScreen> createState() =>
      _AccountManagementScreenState();
}

class _AccountManagementScreenState
    extends ConsumerState<AccountManagementScreen> {
  bool _deactivateAck = false;
  bool _deleteAck = false;
  bool _busy = false;

  Future<void> _toggleDeactivation(bool currentlyDeactivated) async {
    setState(() => _busy = true);
    try {
      final repository = ref.read(settingsRepositoryProvider);
      if (currentlyDeactivated) {
        await repository.reactivateAccount();
      } else {
        await repository.deactivateAccount();
      }
      ref.invalidate(accountSnapshotProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(currentlyDeactivated
            ? 'Your account is active again.'
            : 'Your account is now deactivated.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update the account: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestDeletion() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .requestAccountDeletion(reason: 'Requested from Account Management.');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Deletion requested. Our support team will contact you shortly.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not request deletion: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    final profile = user == null
        ? null
        : ref.watch(profileStreamProvider(user.uid)).valueOrNull;
    final accountName =
        profile?.displayName ?? user?.displayName ?? 'Signed-in account';
    final accountUsername =
        profile?.username.isNotEmpty == true ? '@${profile!.username}' : '';
    final accountInitial = accountName.trim().isNotEmpty
        ? accountName.trim()[0].toUpperCase()
        : '?';
    final isDeactivated =
        ref.watch(accountSnapshotProvider).valueOrNull?.isDeactivated ?? false;

    return Pk.page(context: context, title: 'Account Management', children: [
      const InfoNote(
        text:
            'Deactivating hides your profile and activity until you reactivate it. Permanent deletion sends a request to our support team, who remove your profile, posts, media and messages.',
        icon: Icons.info_outline_rounded,
      ),
      const SizedBox(height: 12),
      Text(
        'Control what happens to your Postgram account.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13),
      ),
      const SizedBox(height: 14),
      _bigCard(
        icon: Icons.pause_circle_rounded,
        iconColor: Pk.amber,
        title: 'Temporarily Deactivate Account',
        subtitle:
            'Your profile, photos, and activity will be hidden until you reactivate your account.',
        details: [
          (
            'What happens',
            'Your profile, posts, likes and comments will be hidden. Your messages will remain, but others won’t see your profile.'
          ),
          ('Recovery',
              'Reactivate any time — this screen restores the account instantly.'),
          ('Data retention',
              'No content is deleted while the account is deactivated.'),
          (
            'Verification required',
            'You confirm the action with the checkbox below before it runs.'
          ),
        ],
        ackText:
            'I understand that my account will be temporarily deactivated and I can reactivate it at any time.',
        ackValue: _deactivateAck,
        onAck: (v) => setState(() => _deactivateAck = v),
        danger: false,
        accountName: accountName,
        accountUsername: accountUsername,
        accountInitial: accountInitial,
        buttonLabel:
            isDeactivated ? 'Reactivate my account' : 'Deactivate my account',
        buttonEnabled: _deactivateAck && !_busy,
        onAction: () => _toggleDeactivation(isDeactivated),
      ),
      const SizedBox(height: 14),
      _bigCard(
        icon: Icons.delete_forever_rounded,
        iconColor: Pk.red,
        title: 'Permanently Delete Account',
        subtitle:
            'Your account, data and all content will be permanently removed. This action cannot be undone.',
        details: [
          (
            'What happens',
            'Your profile is hidden immediately and a permanent deletion ticket is created for our support team.'
          ),
          ('Recovery',
              'Support contacts you before anything is permanently removed.'),
          ('Data retention',
              'Data is retained until the deletion is confirmed and executed.'),
          (
            'Verification required',
            'You confirm the action with the checkbox below before it runs.'
          ),
        ],
        ackText:
            'I understand that my account will be permanently deleted and I cannot recover my data, posts or messages.',
        ackValue: _deleteAck,
        onAck: (v) => setState(() => _deleteAck = v),
        danger: true,
        accountName: accountName,
        accountUsername: accountUsername,
        accountInitial: accountInitial,
        buttonLabel: 'Request permanent deletion',
        buttonEnabled: _deleteAck && !_busy,
        onAction: _requestDeletion,
      ),
      const SizedBox(height: 14),
      InfoNote(
        text: isDeactivated
            ? 'Your account is currently deactivated. Reactivate it above to appear in feeds again.'
            : 'Your account is active. Changes above are applied to your account immediately.',
        icon: Icons.tips_and_updates_rounded,
      ),
    ]);
  }

  Widget _bigCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required List<(String, String)> details,
    required String ackText,
    required bool ackValue,
    required ValueChanged<bool> onAck,
    required bool danger,
    required String accountName,
    required String accountUsername,
    required String accountInitial,
    required String buttonLabel,
    required bool buttonEnabled,
    required VoidCallback onAction,
  }) {
    return PkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle,
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.5)),
          const SizedBox(height: 12),
          ...details.map((d) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: iconColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: TextStyle(
                              color: context.palette.textSecondary, fontSize: 11.5, height: 1.5),
                          children: [
                            TextSpan(
                              text: '${d.$1}: ',
                              style: TextStyle(
                                  color: context.palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5),
                            ),
                            TextSpan(text: d.$2),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: context.palette.background,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: context.palette.brand.withValues(alpha: 0.12),
                  child: Text(accountInitial,
                      style: const TextStyle(
                          color: Pk.violet,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    accountUsername.isEmpty
                        ? accountName
                        : '$accountName  $accountUsername',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.palette.textPrimary, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => onAck(!ackValue),
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  ackValue
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  color: ackValue ? iconColor : context.palette.textMuted,
                  size: 21,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(ackText,
                      style:
                          TextStyle(color: context.palette.textSecondary, fontSize: 11.5, height: 1.5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: buttonLabel,
            icon: danger
                ? Icons.delete_forever_rounded
                : Icons.pause_circle_rounded,
            danger: danger,
            onPressed: buttonEnabled ? onAction : null,
          ),
        ],
      ),
    );
  }
}

/// Connected Apps — third-party apps with permissions management & disconnect.
class ConnectedAppsScreen extends ConsumerWidget {
  const ConnectedAppsScreen({super.key});

  static const _available = <ConnectedAppSeed>[
    ConnectedAppSeed(
      id: 'google_photos',
      name: 'Google Photos',
      description: 'Import photos from your Google Photos library.',
      scopes: ['Read photos', 'Import media'],
    ),
    ConnectedAppSeed(
      id: 'spotify',
      name: 'Spotify',
      description: 'Share what you are listening to on your posts.',
      scopes: ['Read playback status'],
    ),
    ConnectedAppSeed(
      id: 'calendar',
      name: 'Calendar',
      description: 'Attach events to posts and stories.',
      scopes: ['Read events'],
    ),
    ConnectedAppSeed(
      id: 'contacts',
      name: 'Contacts',
      description: 'Find friends who already use Postgram.',
      scopes: ['Read contacts'],
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(connectedAppsProvider);
    final apps = appsAsync.valueOrNull ?? <ConnectedApp>[];

    Future<void> toggle(ConnectedAppSeed seed, bool connected) async {
      final controller = ref.read(settingsControllerProvider.notifier);
      final next = <ConnectedApp>[
        for (final app in apps)
          if (app.id != seed.id) app,
        if (!connected)
          ConnectedApp(
            id: seed.id,
            name: seed.name,
            connectedAt: DateTime.now(),
            scopes: seed.scopes,
          ),
      ];
      await controller.saveConnectedApps(next);
    }

    return Pk.page(context: context, title: 'Connected Apps', children: [
      Text(
        'Review third-party services that can access your Postgram account.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 14),
      if (appsAsync.isLoading)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(color: Pk.violet),
          ),
        )
      else if (appsAsync.hasError)
        InfoNote(
          text: 'Could not load connected apps: ${appsAsync.error}',
          icon: Icons.cloud_off_outlined,
        )
      else if (apps.isEmpty)
        PkCard(
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: context.palette.brand.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.link_off_rounded,
                    color: Pk.violet, size: 25),
              ),
              const SizedBox(height: 12),
              Text('No connected apps',
                  style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(
                'Connect an integration below to share photos, music and events with your followers.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.5),
              ),
            ],
          ),
        )
      else
        PkCard(
          child: Column(
            children: [
              for (final app in apps)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: context.palette.brand.withValues(alpha: 0.12),
                    child: Text(
                      app.name.characters.first.toUpperCase(),
                      style: const TextStyle(
                          color: Pk.violet, fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text(app.name,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    app.scopes.isEmpty
                        ? 'Connected'
                        : app.scopes.join(' • '),
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5),
                  ),
                  trailing: TextButton(
                    onPressed: () => toggle(
                      ConnectedAppSeed(
                        id: app.id,
                        name: app.name,
                        description: '',
                        scopes: app.scopes,
                      ),
                      true,
                    ),
                    child: const Text('Disconnect'),
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 16),
      const SectionLabel('Available integrations'),
      for (final seed in _available)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(seed.name,
                          style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                    ),
                    if (apps.any((app) => app.id == seed.id))
                      Text('Connected',
                          style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5))
                    else
                      SizedBox(
                        width: 110,
                        child: PrimaryButton(
                          label: 'Connect',
                          onPressed: () => toggle(seed, false),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(seed.description,
                    style: TextStyle(
                        color: context.palette.textSecondary, fontSize: 11.5, height: 1.4)),
                if (seed.scopes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: seed.scopes
                        .map((scope) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: context.palette.background,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(scope,
                                  style: TextStyle(
                                      color: context.palette.textSecondary, fontSize: 10.5)),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      const InfoNote(
        text:
            'Disconnecting an app removes its access immediately. You can reconnect at any time.',
        icon: Icons.shield_rounded,
      ),
    ]);
  }
}

/// Static description of an integration that can be connected.
class ConnectedAppSeed {
  const ConnectedAppSeed({
    required this.id,
    required this.name,
    required this.description,
    this.scopes = const <String>[],
  });

  final String id;
  final String name;
  final String description;
  final List<String> scopes;
}
