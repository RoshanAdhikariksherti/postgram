import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/glass_surface.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';

/// Primary navigation matching the Postgram product mockups.
///
/// Five slots: Home, Reels, Live, Messages, Profile.
/// Active destinations use the filled icon and accent label.
class PostgramNavBar extends StatelessWidget {
  const PostgramNavBar({
    super.key,
    required this.activeIndex,
    required this.onSelected,
    this.messagesBadge,
    this.profileAvatar,
  });

  /// 0 = Home, 1 = Reels, 2 = Live, 3 = Messages, 4 = Profile.
  final int activeIndex;
  final ValueChanged<int> onSelected;
  final int? messagesBadge;
  final Widget? profileAvatar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;

    return GlassNavigationBar(
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          // Grow with the system text scale instead of clipping the labels,
          // while keeping the 66px target height at normal scale.
          constraints: BoxConstraints(
            minHeight: 66,
            maxHeight: 66 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _item(
                context,
                0,
                Icons.home_outlined,
                Icons.home_rounded,
                'Home',
                primary,
                muted,
                logo: Opacity(
                  opacity: activeIndex == 0 ? 1 : 0.55,
                  child: const AppLogo(size: 24),
                ),
              ),
              _item(
                context,
                1,
                Icons.smart_display_outlined,
                Icons.smart_display_rounded,
                'Reels',
                primary,
                muted,
              ),
              _item(
                context,
                2,
                Icons.sensors_outlined,
                Icons.sensors_rounded,
                'Live',
                primary,
                muted,
              ),
              _item(
                context,
                3,
                Icons.chat_bubble_outline_rounded,
                Icons.chat_bubble_rounded,
                'Messages',
                primary,
                muted,
                badge: messagesBadge ?? 0,
              ),
              _profileItem(context, primary, muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
    Color primary,
    Color muted, {
    Widget? logo,
    int badge = 0,
  }) {
    final selected = activeIndex == index;
    final color = selected ? primary : muted;
    return Expanded(
      child: PressScale(
        child: InkWell(
          onTap: () => onSelected(index),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: Motion.of(context, Motion.short),
                    curve: Motion.standard,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child:
                        logo ??
                        Icon(
                          selected ? activeIcon : icon,
                          size: 22,
                          color: color,
                        ),
                  ),
                  if (badge > 0)
                    Positioned(
                      right: 4,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 17),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onError,
                            fontSize: 9.5,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              // Labels must never overflow their slot at large text scale.
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileItem(BuildContext context, Color primary, Color muted) {
    final selected = activeIndex == 4;
    return Expanded(
      child: InkWell(
        onTap: () => onSelected(4),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: ClipOval(
                child:
                    profileAvatar ?? Icon(Icons.person, size: 20, color: muted),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Profile',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.1,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? primary : muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom navigation pre-wired to the app's primary destinations.
class PostgramNavHost extends ConsumerWidget {
  const PostgramNavHost({super.key, required this.activeIndex});

  final int activeIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? uid;
    try {
      uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    } catch (_) {
      // The navigation bar also renders before Firebase is ready.
      uid = null;
    }
    // Older screens may pass stale indices. Trust the current route when it
    // maps to a primary destination instead. Keep this widget usable in
    // standalone previews/tests that do not have a GoRouter page ancestor.
    int? routeIndex;
    try {
      routeIndex = _indexForLocation(GoRouterState.of(context).uri.path);
    } catch (_) {
      routeIndex = null;
    }
    final effectiveIndex = routeIndex ?? activeIndex;
    final profileRoute = uid == null || uid.isEmpty
        ? '/profile'
        : '/profile/$uid';
    final unreadMessages = uid == null || uid.isEmpty
        ? 0
        : ref.watch(totalUnreadMessagesProvider);
    return PostgramNavBar(
      activeIndex: effectiveIndex,
      messagesBadge: unreadMessages,
      onSelected: (index) {
        context.go(switch (index) {
          1 => '/reels',
          2 => '/live',
          3 => '/messaging',
          4 => profileRoute,
          _ => '/home',
        });
      },
    );
  }
}

int? _indexForLocation(String path) {
  if (path.startsWith('/profile') || path.startsWith('/edit-profile')) {
    return 4;
  }
  if (path.startsWith('/messaging')) return 3;
  if (path.startsWith('/live')) return 2;
  if (path.startsWith('/reels')) return 1;
  return null;
}
