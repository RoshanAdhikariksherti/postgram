import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/effects/staggered_reveal.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Notification timeline backed by the Firestore `notifications` collection
/// via [NotificationRepository]. Events are written by social actions
/// (follow, like, comment, repost). Push delivery via FCM is a separate
/// concern handled by [NotificationService].
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitleWithLogo(
          child: Text(
            'Notifications',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: uid == null
                ? null
                : () =>
                    ref.read(notificationRepositoryProvider).markAllRead(uid),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Mark all read',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Notification preferences',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push('/notifications/preferences'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'All', height: 44),
            Tab(text: 'Mentions', height: 44),
          ],
        ),
      ),
      body: uid == null
          ? const SizedBox.shrink()
          : StreamBuilder<List<NotificationModel>>(
              stream: ref
                  .watch(notificationRepositoryProvider)
                  .streamNotifications(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _info(
                    context,
                    Icons.cloud_off_outlined,
                    'Notifications unavailable',
                    '${snapshot.error}',
                  );
                }

                final all = snapshot.data ?? [];
                final mentions = all
                    .where(
                      (n) =>
                          n.type == NotificationType.mention ||
                          n.type == NotificationType.comment,
                    )
                    .toList();

                return TabBarView(
                  controller: _tabController,
                  children: [
                    all.isEmpty
                        ? _empty(context)
                        : _NotificationList(items: all),
                    mentions.isEmpty
                        ? _empty(context, mention: true)
                        : _NotificationList(items: mentions),
                  ],
                );
              },
            ),
    );
  }

  Widget _empty(BuildContext context, {bool mention = false}) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              mention
                  ? Icons.alternate_email_rounded
                  : Icons.notifications_none_rounded,
              size: 56,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(height: DesignTokens.space4),
            Text(
              mention ? 'No mentions yet' : 'No notifications yet',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: DesignTokens.space2),
            Text(
              mention
                  ? 'You\u2019ll see posts that mention you here.'
                  : 'Likes, comments, and new followers will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: cs.onSurfaceVariant),
            const SizedBox(height: DesignTokens.space4),
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: DesignTokens.space2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationList extends ConsumerWidget {
  final List<NotificationModel> items;
  const _NotificationList({required this.items});

  (IconData, Color) _style(NotificationType type, ColorScheme cs) {
    return switch (type) {
      NotificationType.follow => (Icons.person_add_rounded, DesignTokens.brand),
      NotificationType.like => (Icons.favorite_rounded, DesignTokens.danger),
      NotificationType.comment => (
          Icons.mode_comment_rounded,
          DesignTokens.success,
        ),
      NotificationType.repost => (Icons.repeat_rounded, DesignTokens.success),
      NotificationType.mention => (
          Icons.alternate_email_rounded,
          DesignTokens.info,
        ),
      NotificationType.call => (Icons.call_rounded, DesignTokens.warning),
      NotificationType.liveInvite =>
        (Icons.podcasts_rounded, DesignTokens.brand),
      NotificationType.live => (Icons.sensors_rounded, DesignTokens.brand),
      NotificationType.system => (Icons.star_rounded, DesignTokens.warning),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final n = items[index];
        final (icon, color) = _style(n.type, cs);
        return StaggeredReveal(
          index: index,
          child: Dismissible(
          key: ValueKey(n.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            color: context.palette.negative,
            child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
          ),
          onDismissed: (_) {
            ref.read(notificationRepositoryProvider).deleteNotification(n.id);
          },
          child: ListTile(
          tileColor: n.isRead ? null : cs.primary.withValues(alpha: 0.05),
          leading: Stack(
            children: [
              AvatarWidget(
                photoUrl: n.actorPhotoUrl,
                name: n.actorDisplayName,
                radius: 20,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.surface, width: 1.5),
                  ),
                  child: Icon(icon, size: 10, color: context.palette.onBrand),
                ),
              ),
            ],
          ),
          title: RichText(
            text: TextSpan(
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: n.isRead ? FontWeight.w400 : FontWeight.w600,
                color: cs.onSurface,
              ),
              children: [
                TextSpan(
                  text: n.actorDisplayName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (n.previewText != null) TextSpan(text: ' ${n.previewText}'),
              ],
            ),
          ),
          subtitle: Text(
            timeago.format(n.createdAt),
            style: theme.textTheme.bodySmall,
          ),
          onTap: () {
            if (!n.isRead) {
              ref.read(notificationRepositoryProvider).markRead(n.id);
            }
            _openNotification(context, n);
          },
        ),
        ),
        );
      },
    );
  }

  void _openNotification(BuildContext context, NotificationModel notification) {
    final path = notification.targetPath;
    if (path != null &&
        path.startsWith('/') &&
        !path.contains('\\') &&
        Uri.parse(path).pathSegments.every((s) => s.isNotEmpty)) {
      context.go(path);
      return;
    }
    final targetId = switch (notification.type) {
      NotificationType.follow => notification.actorUid,
      NotificationType.like ||
      NotificationType.comment ||
      NotificationType.repost ||
      NotificationType.mention ||
      NotificationType.liveInvite ||
      NotificationType.live =>
        notification.postId,
      _ => null,
    };

    if (targetId == null ||
        targetId.isEmpty ||
        targetId.contains('/') ||
        targetId.contains('\\')) {
      context.push('/notifications/details', extra: notification);
      return;
    }

    final encodedTargetId = Uri.encodeComponent(targetId);
    final route = switch (notification.type) {
      NotificationType.follow => '/profile/$encodedTargetId',
      NotificationType.like ||
      NotificationType.comment ||
      NotificationType.repost ||
      NotificationType.mention =>
        '/post/$encodedTargetId',
      NotificationType.liveInvite => '/live/$encodedTargetId',
      NotificationType.live => '/live/$encodedTargetId',
      _ => null,
    };
    if (route == null) {
      context.push('/notifications/details', extra: notification);
    } else {
      context.go(route);
    }
  }
}
