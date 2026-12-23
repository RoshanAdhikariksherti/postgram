import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';

/// Notification bell icon with a **live** unread-count badge driven by
/// [unreadNotificationCountProvider] (Firestore `notifications` stream). The
/// badge is hidden entirely when there are no unread items, so it never shows
/// a fabricated number.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({
    super.key,
    required this.onPressed,
    this.iconSize = 26,
    this.iconColor,
    this.visualDensity = VisualDensity.compact,
    this.compactBadge = false,
    this.asButton = true,
  });

  final VoidCallback onPressed;
  final double iconSize;
  final Color? iconColor;
  final VisualDensity visualDensity;

  /// When true the widget renders its own [IconButton]; when false it renders
  /// only the icon + badge so a parent (e.g. a nav-rail InkWell) can own the
  /// tap while still showing the live unread count.
  final bool asButton;

  /// When true the badge renders as a small dot/number suited to the desktop
  /// navigation rail rather than the full feed-header pill.
  final bool compactBadge;

  static String _label(int count) => count > 99 ? '99+' : '$count';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;
    final scheme = Theme.of(context).colorScheme;
    final color = iconColor ?? scheme.onSurface;

    final icon = asButton
        ? IconButton(
            onPressed: onPressed,
            icon: Icon(
              unread > 0
                  ? Icons.notifications_rounded
                  : Icons.notifications_none_rounded,
              size: iconSize,
              color: color,
            ),
            visualDensity: visualDensity,
            tooltip: 'Notifications',
          )
        : Icon(
            unread > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
            size: iconSize,
            color: color,
          );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        if (unread > 0)
          Positioned(
            top: compactBadge ? 2 : 4,
            right: compactBadge ? 2 : 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.error,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.surface, width: 1.5),
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Center(
                child: Text(
                  _label(unread),
                  style: TextStyle(
                    color: scheme.onError,
                    fontSize: compactBadge ? 8 : 9,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
