import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart' show PaletteOnBuildContext;
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/settings/screens/dialogs/logout_confirmation_dialog.dart';

/// ============================================================================
/// SETTINGS HUB — matches UIUX reference (settings list w/ search)
/// ============================================================================
///
/// Header with the Postgram wordmark, a "Search settings" field that live
/// filters every entry, the signed-in account card and grouped sections:
/// Account / Privacy / Security / Notifications / Appearance / Accessibility /
/// Language / Data and Storage / Connected Apps / Help / About.
/// ============================================================================

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _Entry {
  const _Entry(this.section, this.icon, this.title, this.subtitle, this.route);

  final String section;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? route;
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _query = '';

  /// True only for accounts carrying the `admin` token claim. Gates the
  /// administrator tools entry (Reels analytics). Mirrors the claim check used
  /// by `ModerationCenterScreen` / `ReelsAnalyticsScreen`.
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _healProfile());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAdmin());
  }

  Future<void> _checkAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdTokenResult();
      final admin = token.claims?['admin'] == true;
      if (mounted && admin != _isAdmin) setState(() => _isAdmin = admin);
    } catch (_) {
      // Presence-only / offline: leave the admin entry hidden.
    }
  }

  /// Repairs a signed-in profile document that is missing its denormalized
  /// counters, then refreshes the live profile stream so the account card
  /// shows real follower/following/post numbers.
  Future<void> _healProfile() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    if (uid.isEmpty) return;
    try {
      await ref.read(profileRepositoryProvider).ensureProfileIntegrity(uid);
      if (mounted) ref.invalidate(profileStreamProvider(uid));
    } catch (_) {
      // Presence-only or offline accounts simply keep showing their current
      // (real, possibly zero) values; no fake data is injected.
    }
  }

  static const List<_Entry> _entries = [
    _Entry(
        'Account',
        Icons.person_rounded,
        'Account',
        'Manage your profile, username and account settings',
        '/settings/account-information'),
    _Entry('Privacy', Icons.lock_rounded, 'Privacy',
        'Control who can see your content and activity', '/settings/privacy'),
    _Entry('Security', Icons.shield_rounded, 'Security',
        'Keep your account safe and secure', '/settings/security'),
    _Entry('Safety Center', Icons.verified_user_rounded, 'Safety Center',
        'Privacy, blocks, 2FA, guidelines and reporting tools', '/safety-center'),
    _Entry('Marketplace', Icons.storefront_rounded, 'Creator Marketplace',
        'Browse and list creator digital products', '/market'),
    _Entry(
        'Notifications',
        Icons.notifications_rounded,
        'Notifications',
        'Manage alerts and notification preferences',
        '/notifications/preferences'),
    _Entry(
        'Feed',
        Icons.tune_rounded,
        'Filter your feed',
        'Mute people, topics, and keywords in your timeline',
        '/filter-feed'),
    _Entry('Calls', Icons.call_rounded, 'Calls',
        'Call history, blocked callers and call permissions', '/calls'),
    _Entry('Appearance', Icons.dark_mode_rounded, 'Appearance',
        'Choose your theme and display settings', '/settings/appearance'),
    _Entry('Accessibility', Icons.accessibility_new_rounded, 'Accessibility',
        'Make Postgram easier to use for everyone', '/settings/accessibility'),
    _Entry('Language', Icons.language_rounded, 'Language',
        'Select your preferred language', '/settings/language'),
    _Entry(
        'Data and Storage',
        Icons.storage_rounded,
        'Data and Storage',
        'Manage your data, download and storage options',
        '/settings/data-usage'),
    _Entry('Connected Apps', Icons.link_rounded, 'Connected Apps',
        'Manage third-party apps and services', '/settings/connected-apps'),
    _Entry('Help', Icons.help_outline_rounded, 'Help',
        'Get support, find answers and contact us', '/settings/help'),
    _Entry('Service Status', Icons.monitor_heart_outlined, 'Service Status',
        'Live status of Auth, Firestore, Media CDN and Calls', '/system/status'),
    _Entry('About', Icons.info_outline_rounded, 'About',
        'App version, terms and privacy policy', '/settings/about'),
  ];

  List<_Entry> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _entries;
    return _entries
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.subtitle.toLowerCase().contains(q) ||
            e.section.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    final uid = user?.uid ?? '';
    final profile =
        uid.isEmpty ? null : ref.watch(profileStreamProvider(uid)).valueOrNull;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const AppBarTitleWithLogo(child: Text('Settings')),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: () => context.push('/settings/appearance'),
            icon: Icon(Icons.settings_rounded,
                color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Pk.bodyFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _searchBar(),
            const SizedBox(height: 14),
            _accountCard(user, profile),
            if (_filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                  child: Text('No settings match "$_query"',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13)),
                ),
              ),
            ..._buildSections(),
            if (_isAdmin) ...[
              const SizedBox(height: 18),
              NavRow(
                icon: Icons.shield_outlined,
                iconColor: Theme.of(context).colorScheme.primary,
                title: 'Moderation Center',
                subtitle: 'Review community reports and moderate content',
                onTap: () => context.push('/admin/moderation'),
              ),
              const SizedBox(height: 10),
              NavRow(
                icon: Icons.insights_rounded,
                iconColor: Theme.of(context).colorScheme.primary,
                title: 'Reels Analytics',
                subtitle: 'Administrator dashboard for reel performance',
                onTap: () => context.push('/admin/reels-analytics'),
              ),
            ],
            if (kDebugMode) ...[
              const SizedBox(height: 18),
              NavRow(
                icon: Icons.bug_report_outlined,
                title: 'Debug: all screens',
                subtitle: 'Open every routed screen (debug builds only)',
                onTap: () => context.push('/dev/screens'),
              ),
            ],
            const SizedBox(height: 18),
            NavRow(
              icon: Icons.logout_rounded,
              iconColor: Pk.red,
              title: 'Log out',
              subtitle: 'Sign out of your Postgram account',
              showChevron: false,
              onTap: () async {
                final loggedOut = await showLogoutConfirmationDialog(context);
                if (loggedOut && context.mounted) context.go('/login');
              },
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                Pk.tagline,
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.72),
                    fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.72),
              size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Search settings',
                hintStyle: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.72),
                    fontSize: 13.5),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() => _query = ''),
              child: Icon(Icons.close_rounded,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.72),
                  size: 18),
            ),
        ],
      ),
    );
  }

  Widget _accountCard(dynamic user, dynamic profile) {
    final name = (profile?.displayName as String?)?.trim().isNotEmpty == true
        ? profile.displayName as String
        : ((user?.displayName ?? 'User') as String);
    final email = user?.email as String?;
    final username = (profile?.username as String?)?.trim() ?? '';
    final handle = username.isNotEmpty
        ? username
        : (email != null && email.contains('@') ? email.split('@').first : 'user');
    final photo = (profile?.photoUrl as String?)?.trim() ??
        (user?.photoURL as String?) ??
        '';
    final followers = (profile?.followersCount as int?) ?? 0;
    final following = (profile?.followingCount as int?) ?? 0;
    final posts = (profile?.postsCount as int?) ?? 0;
    return PkCard(
      onTap: () => context.push('/settings/account-information'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: Pk.brandGradient,
            ),
            child: photo.isNotEmpty
                ? Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _avatarInitial(name),
                  )
                : _avatarInitial(name),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (profile?.isVerified == true) const VerifiedSeal(),
                  ],
                ),
                const SizedBox(height: 2),
                Text('@$handle',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12)),
                const SizedBox(height: 3),
                Text(
                  '${_compact(followers)} Followers · ${_compact(following)} Following · ${_compact(posts)} Posts',
                  style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          .withValues(alpha: 0.72),
                      fontSize: 11),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.72)),
        ],
      ),
    );
  }

  Widget _avatarInitial(String name) => Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'S',
          style: TextStyle(
            color: context.palette.onBrand,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  static String _compact(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  List<Widget> _buildSections() {
    final entries = _filtered;
    final widgets = <Widget>[];
    String? currentSection;
    for (final e in entries) {
      if (e.section != currentSection) {
        currentSection = e.section;
        widgets.add(SectionLabel(e.section));
      }
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: NavRow(
          icon: e.icon,
          title: e.title,
          subtitle: e.subtitle,
          onTap: () {
            if (e.route != null) {
              context.push(e.route!);
            }
          },
        ),
      ));
    }
    return widgets;
  }
}
