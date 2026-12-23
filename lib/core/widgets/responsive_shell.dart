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
import 'package:postgram/features/feed/widgets/notification_bell.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/sessions_management/repositories/sessions_repository.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/followers/providers/following_provider.dart';
import 'package:postgram/features/trending/models/trending_topic_model.dart';
import 'package:postgram/features/trending/repositories/trending_repository.dart';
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
    if (loc.startsWith('/shops')) return NavDestination.shop;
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
          '/shops',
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
  shop,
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
    const primaryDestinations = {
      '/',
      '/home',
      '/reels',
      '/live',
      '/channels',
      '/messaging',
      '/profile',
      '/settings',
      '/profile/settings',
      // Shell destinations that used to be standalone screens with their own
      // mobile bottom bar. They now share the shell nav so desktop/tablet get
      // the sidebar/rail and mobile keeps a single bottom bar.
      '/search',
      '/bookmarks',
      '/trending',
      '/notifications',
      '/groups',
      '/communities',
    };
    if (primaryDestinations.contains(path)) {
      return true;
    }
    if (path.startsWith('/communities/topic/')) {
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
              messagesBadge: ref.watch(totalUnreadMessagesProvider),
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
      bool showUnreadBadge = false,
      bool showMessagesBadge = false,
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
                      (showUnreadBadge
                          ? NotificationBell(
                              onPressed: () => context.go('/notifications'),
                              asButton: false,
                              compactBadge: true,
                              iconSize: 26,
                              iconColor:
                                  selected ? cs.primary : cs.onSurfaceVariant,
                            )
                          : Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  selected ? filled : outlined,
                                  size: 26,
                                  color: selected
                                      ? cs.primary
                                      : cs.onSurfaceVariant,
                                ),
                                if (showMessagesBadge)
                                  Positioned(
                                    right: -6,
                                    top: -4,
                                    child: Consumer(
                                      builder: (context, ref, _) {
                                        final unread = ref.watch(
                                          totalUnreadMessagesProvider,
                                        );
                                        if (unread <= 0) {
                                          return const SizedBox.shrink();
                                        }
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 1,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 15,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.error,
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            border: Border.all(
                                              color: cs.surface,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Text(
                                            unread > 99 ? '99+' : '$unread',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: cs.onError,
                                              fontSize: 9,
                                              height: 1.1,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            )),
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
                    showUnreadBadge: true,
                  ),
                  railIcon(
                    NavDestination.messages,
                    Icons.mail_outline_rounded,
                    Icons.mail_rounded,
                    'Chats',
                    showMessagesBadge: true,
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
      String label, {
      bool showUnreadBadge = false,
      bool showMessagesBadge = false,
    }) {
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
              NavDestination.shop => '/shops',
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
                  if (showUnreadBadge)
                    Consumer(
                      builder: (context, ref, _) {
                        final unread =
                            ref.watch(unreadNotificationCountProvider)
                                .valueOrNull ??
                            0;
                        if (unread <= 0) return const SizedBox.shrink();
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.error,
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusFull,
                            ),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: TextStyle(
                              color: cs.onError,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      },
                    ),
                  if (showMessagesBadge)
                    Consumer(
                      builder: (context, ref, _) {
                        final unread = ref.watch(totalUnreadMessagesProvider);
                        if (unread <= 0) return const SizedBox.shrink();
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.error,
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusFull,
                            ),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: TextStyle(
                              color: cs.onError,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space4,
        DesignTokens.space4,
        DesignTokens.space4,
        DesignTokens.space2,
      ),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: cs.onSurfaceVariant,
        ),
      ),
    );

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
                    showUnreadBadge: true,
                  ),
                  nav(
                    NavDestination.messages,
                    Icons.mail_outline_rounded,
                    Icons.mail_rounded,
                    'Messages',
                    showMessagesBadge: true,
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
                  const Divider(height: DesignTokens.space6),
                  section('Business'),
                  nav(
                    NavDestination.shop,
                    Icons.shopping_bag_outlined,
                    Icons.shopping_bag_rounded,
                    'Shop',
                  ),
                  nav(
                    NavDestination.market,
                    Icons.storefront_outlined,
                    Icons.storefront_rounded,
                    'Market',
                  ),
                  nav(
                    NavDestination.communities,
                    Icons.diversity_3_outlined,
                    Icons.diversity_3_rounded,
                    'Communities',
                  ),
                  const Divider(height: DesignTokens.space6),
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
final _panelTrendingTopicsProvider =
    FutureProvider.autoDispose<List<TrendingTopic>>((ref) {
  return ref.watch(trendingRepositoryProvider).fetchTrendingTopics(limit: 4);
});

class _DiscoveryPanel extends ConsumerWidget {
  const _DiscoveryPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Trending Topics',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh',
                          icon: Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: cs.onSurfaceVariant,
                          ),
                          onPressed: () =>
                              ref.invalidate(_panelTrendingTopicsProvider),
                        ),
                      ],
                    ),
                    const SizedBox(height: DesignTokens.space3),
                    Consumer(
                      builder: (context, ref, _) {
                        final topicsAsync = ref.watch(
                          _panelTrendingTopicsProvider,
                        );
                        return topicsAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(DesignTokens.space3),
                            child: Center(
                              child: SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          ),
                          error: (e, _) => Padding(
                            padding: const EdgeInsets.all(DesignTokens.space2),
                            child: Text(
                              'Could not load trending topics',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          data: (topics) {
                            if (topics.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.all(
                                  DesignTokens.space2,
                                ),
                                child: Text(
                                  'No trending topics right now',
                                  style: theme.textTheme.bodySmall,
                                ),
                              );
                            }
                            return Column(
                              children: [
                                for (final topic in topics.take(4))
                                  _trendingItem(context, topic),
                              ],
                            );
                          },
                        );
                      },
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
                                  _whoToFollow(context, ref, u),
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

  Widget _trendingItem(BuildContext context, TrendingTopic topic) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
      child: InkWell(
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        onTap: () => context.go(
          '/hashtag/${Uri.encodeComponent(topic.id)}',
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.description,
                    style: theme.textTheme.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    topic.name,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.trending_up_rounded, color: cs.primary, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _whoToFollow(
    BuildContext context,
    WidgetRef ref,
    UserSuggestionModel user,
  ) {
    final theme = Theme.of(context);
    final isFollowing = ref.watch(followingUidsProvider).valueOrNull
            ?.contains(user.id) ??
        false;
    final requested = ref.watch(sentFollowRequestsProvider).valueOrNull
            ?.contains(user.id) ??
        false;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push(
              '/user-profile',
              extra: {'uid': user.id},
            ),
            child: AvatarWidget(
              photoUrl: user.avatarUrl,
              name: user.name,
              radius: 18,
            ),
          ),
          const SizedBox(width: DesignTokens.space3),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push(
                '/user-profile',
                extra: {'uid': user.id},
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name.isEmpty ? user.username : user.name,
                    style: theme.textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '@${user.username}',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          OutlinedButton(
            onPressed: () async {
              final notifier = ref.read(followUserProvider.notifier);
              try {
                if (requested) {
                  await notifier.cancelFollowRequest(user.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Follow request cancelled'),
                      ),
                    );
                  }
                } else if (isFollowing) {
                  await notifier.unfollowUser(user.id);
                } else {
                  final outcome = await notifier.followUser(user.id);
                  if (outcome == FollowOutcome.requested && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Follow request sent')),
                    );
                  }
                }
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not update follow: $error'),
                  ),
                );
              }
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
              ),
            ),
            child: Text(
              requested
                  ? 'Requested'
                  : (isFollowing ? 'Following' : 'Follow'),
            ),
          ),
        ],
      ),
    );
  }
}
