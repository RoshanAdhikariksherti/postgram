import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/utils/constants.dart' hide AppColors;
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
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
                subtitle: (profile?.isVerified ?? false)
                    ? 'Your account is verified'
                    : 'Request a verified badge for your account',
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => _VerificationSheet(
                    isVerified: profile?.isVerified ?? false,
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

/// Real verified-badge request flow.
///
/// Shows the live verification status and, when not yet verified, submits a
/// genuine request: a `support_tickets` document (category `verification`) plus
/// a pending marker in the owner's preferences document. The pending state is
/// persisted and reloaded, so the request survives restarts.
class _VerificationSheet extends ConsumerStatefulWidget {
  const _VerificationSheet({required this.isVerified});

  final bool isVerified;

  @override
  ConsumerState<_VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends ConsumerState<_VerificationSheet> {
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  bool _pending = false;
  String? _submittedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final raw = await ref.read(settingsRepositoryProvider).loadRawSettings();
      if (!mounted) return;
      setState(() {
        _pending = raw['verificationRequested'] == true;
        _submittedAt = raw['verificationRequestedAt']?.toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _submit() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.length < 10) {
      setState(() => _error = 'Please describe why you qualify (at least 10 characters).');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(settingsRepositoryProvider).createSupportTicket(
            category: 'verification',
            description: 'Verification badge request: $reason',
          );
      await ref.read(settingsControllerProvider.notifier).update({
        'verificationRequested': true,
        'verificationRequestedAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      setState(() {
        _pending = true;
        _submittedAt = DateTime.now().toIso8601String();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Verification request submitted.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not submit request: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '';
    return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-'
        '${parsed.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: _loading
            ? const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Verification',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.isVerified)
                      _statusCard(
                        palette,
                        icon: Icons.verified_rounded,
                        color: palette.brand,
                        title: 'Your account is verified',
                        body:
                            'You have the verified badge on your profile. No further action is needed.',
                      )
                    else if (_pending)
                      _statusCard(
                        palette,
                        icon: Icons.hourglass_top_rounded,
                        color: Colors.amber,
                        title: 'Request under review',
                        body: _submittedAt == null
                            ? 'Our team is reviewing your verification request.'
                            : 'Our team is reviewing your verification request submitted on ${_formatDate(_submittedAt)}.',
                      )
                    else ...[
                      Text(
                        'Request the verified badge to confirm your identity and build trust with your audience.',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _reasonCtrl,
                        maxLines: 4,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Why do you qualify for verification?',
                          hintText:
                              'e.g. I am a public creator and want to confirm my identity…',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _error!,
                          style: TextStyle(
                              color: palette.negative, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.verified_user_outlined),
                        label: Text(_submitting ? 'Submitting…' : 'Submit request'),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _statusCard(Palette palette, {
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
                const SizedBox(height: 4),
                Text(body,
                    style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12.5,
                        height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
