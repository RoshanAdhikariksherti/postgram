import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/discovery/providers/discovery_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/theme/theme_provider.dart';
import 'package:postgram/core/widgets/responsive_layout.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/shared/models/user_profile.dart';

final _currentSessionRevokedProvider = StreamProvider.autoDispose<bool>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(false);
  final repo = SessionsRepository();
  unawaited(repo.ensureCurrentDeviceSession().catchError((_) => null));
  return repo.streamCurrentSessionRevoked();
});

/// Primary navigation shell.
///
/// - Mobile: bottom navigation bar (Home / Reels / Live / Messages /
///   Profile) plus a "More" drawer for the remaining destinations.
/// - Tablet: icon-only left rail (fwitter-style, 72px).
/// - Desktop: labelled sidebar + timeline column + discovery right panel.
class ResponsiveShell extends ConsumerWidget {
  final Widget child;

  const ResponsiveShell({super.key, required this.child});

  // ── Route → destination resolution ─────────────────────────────────────

  static NavDestination _resolve(String location) {
    final loc = Uri.parse(location).path;
    if (loc.startsWith('/trending')) return NavDestination.trending;
    if (loc.startsWith('/messaging')) return NavDestination.messages;
    if (loc.startsWith('/notifications')) return NavDestination.notifications;
    if (loc.startsWith('/bookmarks')) return NavDestination.bookmarks;
    if (loc.startsWith('/groups')) return NavDestination.groups;
    if (loc.startsWith('/channels')) return NavDestination.channels;
    if (loc.startsWith('/communities')) return NavDestination.communities;
    if (loc.startsWith('/stories')) return NavDestination.stories;
    if (loc.startsWith('/market')) return NavDestination.market;
    if (loc.startsWith('/live')) return NavDestination.live;
    if (loc.startsWith('/reels')) return NavDestination.reels;
    if (loc.startsWith('/create-post')) return NavDestination.create;
    if (loc.startsWith('/profile') || loc.startsWith('/edit-profile')) {
      return NavDestination.profile;
    }
    if (loc.startsWith('/settings')) return NavDestination.settings;
    return NavDestination.home;
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<bool>>(_currentSessionRevokedProvider, (_, next) {
      if (next.valueOrNull == true) {
        ref.read(authRepositoryProvider).signOut().whenComplete(() {
          if (context.mounted) context.go('/session-expired');
        });
      }
    });
    final location = GoRouterState.of(context).uri.toString();
    final active = _resolve(location);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !context.mounted) return;
        final router = GoRouter.of(context);
        final path = Uri.parse(location).path;
        const rootLocations = {
          '/home',
          '/messaging',
          '/reels',
          '/live',
          '/channels',
          '/profile',
          '/settings',
          '/profile/settings',
          '/trending',
          '/notifications',
          '/bookmarks',
          '/groups',
          '/communities',
          '/stories',
          '/market',
        };
        final isProfileRoot =
            path.startsWith('/profile/') && path.split('/').length == 3;
        if (rootLocations.contains(path) || isProfileRoot) {
          if (path != '/home') context.go('/home');
          return;
        }
        if (router.canPop()) {
          router.pop();
          return;
        }
        context.go('/home');
      },
      child: ResponsiveLayout(
        desktop: _DesktopShell(active: active, child: child),
        tablet: _TabletShell(active: active, child: child),
        mobile: _MobileShell(active: active, child: child),
      ),
    );
  }
}

enum NavDestination {
  home,
  reels,
  trending,
  create,
  messages,
  notifications,
  bookmarks,
  groups,
  channels,
  communities,
  stories,
  market,
  live,
  profile,
  settings,
}

// ═════════════════════════════ MOBILE ═══════════════════════════════════
class _MobileShell extends ConsumerWidget {
  final Widget child;
  final NavDestination active;

  const _MobileShell({required this.child, required this.active});

  bool _shouldShowBottomNav(BuildContext context, WidgetRef ref) {
    final path = GoRouterState.of(context).uri.path;
    if (path == '/' ||
        path == '/home' ||
        path == '/reels' ||
        path == '/live' ||
        path == '/channels' ||
        path == '/messaging' ||
        path == '/profile' ||
        path == '/settings' ||
        path == '/profile/settings') {
      return true;
    }
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid != null && uid.isNotEmpty && path == '/profile/$uid') {
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showNav = _shouldShowBottomNav(context, ref);
    return Scaffold(
      body: child,
      bottomNavigationBar: showNav
          ? PostgramNavBar(
              activeIndex: _mobileIndex(active),
              onSelected: (i) => _goMobile(context, i, ref),
            )
          : null,
    );
  }

  int _mobileIndex(NavDestination d) => switch (d) {
    NavDestination.reels => 1,
    NavDestination.live => 2,
    NavDestination.messages => 3,
    NavDestination.profile => 4,
    NavDestination.settings => 4,
    _ => 0,
  };

  void _goMobile(BuildContext context, int i, WidgetRef ref) {
    context.go(switch (i) {
      1 => '/reels',
      2 => '/live',
      3 => '/messaging',
      4 => _profileRoute(ref),
      _ => '/home',
    });
  }
}

String _profileRoute(WidgetRef ref) {
  final uid = ref.read(authRepositoryProvider).currentUser?.uid;
  return uid == null || uid.isEmpty ? '/profile' : '/profile/$uid';
}

// ═════════════════════════════ TABLET ═══════════════════════════════════
class _TabletShell extends ConsumerWidget {
  final Widget child;
  final NavDestination active;

  const _TabletShell({required this.child, required this.active});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profileAsync = uid == null
        ? null
        : ref.watch(profileStreamProvider(uid));
    final profile = profileAsync?.valueOrNull;

    Widget railIcon(
      NavDestination d,
      IconData outlined,
      IconData filled,
      String label, {
      String? route,
      Widget? leading,
    }) {
      final selected = active == d;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              onTap: () => context.go(
                route ??
                    switch (d) {
                      NavDestination.trending => '/trending',
                      NavDestination.messages => '/messaging',
                      NavDestination.notifications => '/notifications',
                      NavDestination.bookmarks => '/bookmarks',
                      NavDestination.create => '/create-post',
                      NavDestination.live => '/live',
                      NavDestination.profile => _profileRoute(ref),
                      _ => '/home',
                    },
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  leading ??
                      Icon(
                        selected ? filled : outlined,
                        size: 26,
                        color: selected ? cs.primary : cs.onSurfaceVariant,
                      ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: DesignTokens.fontMicro,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? cs.primary : cs.onSurfaceVariant,
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: DesignTokens.railWidth,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(
                  color: cs.outlineVariant,
                  width: DesignTokens.hairline,
                ),
              ),
              color: cs.surface,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(DesignTokens.space3),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusMd,
                        ),
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  railIcon(
                    NavDestination.home,
                    Icons.home_outlined,
                    Icons.home_rounded,
                    'Home',
                  ),
                  railIcon(
                    NavDestination.trending,
                    Icons.trending_up_outlined,
                    Icons.trending_up_rounded,
                    'Trend',
                  ),
                  railIcon(
                    NavDestination.create,
                    Icons.add_box_outlined,
                    Icons.add_box_rounded,
                    'Post',
                  ),
                  railIcon(
                    NavDestination.live,
                    Icons.sensors_outlined,
                    Icons.sensors_rounded,
                    'Live',
                  ),
                  railIcon(
                    NavDestination.notifications,
                    Icons.notifications_outlined,
                    Icons.notifications_rounded,
                    'Alerts',
                  ),
                  railIcon(
                    NavDestination.messages,
                    Icons.mail_outline_rounded,
                    Icons.mail_rounded,
                    'Chats',
                  ),
                  railIcon(
                    NavDestination.bookmarks,
                    Icons.bookmark_border_rounded,
                    Icons.bookmark_rounded,
                    'Saved',
                  ),
                  const Spacer(),
                  // Theme quick toggle
                  IconButton(
                    tooltip: 'Switch theme',
                    onPressed: () => _cycleTheme(ref),
                    icon: Icon(
                      Icons.brightness_6_outlined,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: DesignTokens.space4),
                    child: profile?.photoUrl != null || profile != null
                        ? AvatarWidget(
                            photoUrl: profile?.photoUrl,
                            name: profile?.displayName ?? 'Me',
                            radius: 18,
                            onTap: () => context.go(_profileRoute(ref)),
                          )
                        : const CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: DesignTokens.contentMaxWidth,
                ),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════ DESKTOP ═══════════════════════════════════
class _DesktopShell extends ConsumerWidget {
  final Widget child;
  final NavDestination active;

  const _DesktopShell({required this.child, required this.active});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(active: active),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: DesignTokens.contentMaxWidth,
                ),
                child: child,
              ),
            ),
          ),
          const _DiscoveryPanel(),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  final NavDestination active;
  const _Sidebar({required this.active});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profileAsync = uid == null
        ? null
        : ref.watch(profileStreamProvider(uid));
    final profile = profileAsync?.valueOrNull;

    Widget nav(
      NavDestination d,
      IconData outlined,
      IconData filled,
      String label,
    ) {
      final selected = active == d;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: selected
              ? cs.primary.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
          child: InkWell(
            borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
            onTap: () => context.go(switch (d) {
              NavDestination.create => '/create-post',
              NavDestination.messages => '/messaging',
              NavDestination.notifications => '/notifications',
              NavDestination.bookmarks => '/bookmarks',
              NavDestination.groups => '/groups',
              NavDestination.channels => '/channels',
              NavDestination.communities => '/communities',
              NavDestination.market => '/market',
              NavDestination.live => '/live',
              NavDestination.profile => _profileRoute(ref),
              NavDestination.settings => '/settings',
              NavDestination.trending => '/trending',
              _ => '/home',
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
                vertical: DesignTokens.space3,
              ),
              child: Row(
                children: [
                  Icon(
                    selected ? filled : outlined,
                    size: 24,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: DesignTokens.space4),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: DesignTokens.fontBody,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? cs.primary : cs.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: DesignTokens.sidebarWidth,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          right: BorderSide(
            color: cs.outlineVariant,
            width: DesignTokens.hairline,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space4,
                DesignTokens.space5,
                DesignTokens.space4,
                DesignTokens.space5,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm + 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: DesignTokens.space3),
                  Text(
                    'Postgram',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => context.go('/create-post'),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('New Post'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: cs.primary,
              ),
            ),
            const SizedBox(height: DesignTokens.space5),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  nav(
                    NavDestination.home,
                    Icons.home_outlined,
                    Icons.home_rounded,
                    'Home',
                  ),
                  nav(
                    NavDestination.trending,
                    Icons.trending_up_outlined,
                    Icons.trending_up_rounded,
                    'Trending',
                  ),
                  nav(
                    NavDestination.live,
                    Icons.sensors_outlined,
                    Icons.sensors_rounded,
                    'Live',
                  ),
                  nav(
                    NavDestination.notifications,
                    Icons.notifications_outlined,
                    Icons.notifications_rounded,
                    'Notifications',
                  ),
                  nav(
                    NavDestination.messages,
                    Icons.mail_outline_rounded,
                    Icons.mail_rounded,
                    'Messages',
                  ),
                  nav(
                    NavDestination.bookmarks,
                    Icons.bookmark_border_rounded,
                    Icons.bookmark_rounded,
                    'Bookmarks',
                  ),
                  nav(
                    NavDestination.groups,
                    Icons.group_outlined,
                    Icons.groups_rounded,
                    'Groups',
                  ),
                  nav(
                    NavDestination.channels,
                    Icons.podcasts_outlined,
                    Icons.podcasts_rounded,
                    'Channels',
                  ),
                  nav(
                    NavDestination.communities,
                    Icons.diversity_3_outlined,
                    Icons.diversity_3_rounded,
                    'Communities',
                  ),
                  nav(
                    NavDestination.market,
                    Icons.storefront_outlined,
                    Icons.storefront_rounded,
                    'Market',
                  ),
                  nav(
                    NavDestination.profile,
                    Icons.person_outline_rounded,
                    Icons.person_rounded,
                    'Profile',
                  ),
                  nav(
                    NavDestination.settings,
                    Icons.settings_outlined,
                    Icons.settings_rounded,
                    'Settings',
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Row(
              children: [
                Expanded(
                  child: profile != null
                      ? _UserCard(
                          profile: profile,
                          onTap: () => context.go('/profile/${profile.uid}'),
                        )
                      : const SizedBox(height: 48),
                ),
                IconButton(
                  tooltip: 'Switch theme',
                  onPressed: () => _cycleTheme(ref),
                  icon: Icon(
                    Icons.brightness_6_outlined,
                    size: 20,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void _cycleTheme(WidgetRef ref) {
  final current = ref.read(themeControllerProvider);
  final order = [
    AppearanceSetting.light,
    AppearanceSetting.dark,
    AppearanceSetting.oled,
  ];
  final next = order[(order.indexOf(current) + 1) % order.length];
  unawaited(ref.read(settingsControllerProvider.notifier).setTheme(next));
}

class _UserCard extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback onTap;

  const _UserCard({required this.profile, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space2,
          vertical: DesignTokens.space2,
        ),
        child: Row(
          children: [
            AvatarWidget(
              photoUrl: profile.photoUrl,
              name: profile.displayName,
              radius: 18,
            ),
            const SizedBox(width: DesignTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.displayName,
                    style: theme.textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════ RIGHT DISCOVERY PANEL ════════════════════════
class _DiscoveryPanel extends StatelessWidget {
  const _DiscoveryPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      width: DesignTokens.rightPanelWidth,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: cs.outlineVariant,
            width: DesignTokens.hairline,
          ),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              readOnly: true,
              decoration: InputDecoration(
                hintText: 'Search Postgram',
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: cs.onSurfaceVariant,
                ),
              ),
              onTap: () => context.go('/search'),
            ),
            const SizedBox(height: DesignTokens.space5),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Trending Topics', style: theme.textTheme.titleMedium),
                    const SizedBox(height: DesignTokens.space3),
                    _trendingItem(
                      context,
                      'Flutter',
                      'Technology · 45.2K posts',
                    ),
                    _trendingItem(
                      context,
                      'WebRTC',
                      'Technology · 18.9K posts',
                    ),
                    _trendingItem(
                      context,
                      'Firebase',
                      'Technology · 32.1K posts',
                    ),
                    _trendingItem(
                      context,
                      'PostgramLaunch',
                      'Trending · 102.4K posts',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: DesignTokens.space4),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Who to Follow', style: theme.textTheme.titleMedium),
                    const SizedBox(height: DesignTokens.space3),
                    Consumer(
                      builder: (context, ref, _) {
                        final suggestions = ref.watch(userSuggestionsProvider);
                        return suggestions.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(DesignTokens.space3),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (e, _) => Padding(
                            padding: const EdgeInsets.all(DesignTokens.space2),
                            child: Text(
                              'Could not load suggestions',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          data: (users) {
                            if (users.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.all(
                                  DesignTokens.space2,
                                ),
                                child: Text(
                                  'No suggestions right now',
                                  style: theme.textTheme.bodySmall,
                                ),
                              );
                            }
                            return Column(
                              children: [
                                for (final u in users.take(3))
                                  _whoToFollow(context, u.name, u.username),
                              ],
                            );
                          },
                        );
                      },
                    ),
                    TextButton(
                      onPressed: () => context.go('/search'),
                      child: const Text('Show more'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: DesignTokens.space6),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space3,
              ),
              child: Text(
                'Postgram · Terms · Privacy · Cookies',
                style: theme.textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trendingItem(BuildContext context, String topic, String meta) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
      child: InkWell(
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        onTap: () => context.go('/search'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meta, style: theme.textTheme.labelSmall),
                  Text(topic, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
            Icon(Icons.trending_up_rounded, color: cs.primary, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _whoToFollow(BuildContext context, String name, String handle) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
      child: Row(
        children: [
          AvatarWidget(name: name, radius: 18),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '@$handle',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => context.go('/search'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
              ),
            ),
            child: const Text('Follow'),
          ),
        ],
      ),
    );
  }
}
