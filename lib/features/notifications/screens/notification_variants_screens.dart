import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Notifications variants matching UIUX `x (4).png` (All Notifications),
/// `x (11).png` (Message Notifications), `x (17).png` (Call Notifications),
/// `x (36).png` (Notification Preferences), `x (70).png` (Notification Details),
/// `x (42).png` (Mentions) and `x (2).png` (Likes).

const _violet = Color(0xFF6425ED);

// Real notification data comes from Firestore via notificationRepositoryProvider.
// No hardcoded/fake notification data.

class NotificationsListScreen extends StatelessWidget {
  const NotificationsListScreen({super.key, required this.kind});

  /// 'all' | 'messages' | 'calls' | 'mentions' | 'likes'
  final String kind;

  @override
  Widget build(BuildContext context) {
    final title = switch (kind) {
      'messages' => 'Message Notifications',
      'calls' => 'Call Notifications',
      'mentions' => 'Mentions',
      'likes' => 'Likes',
      _ => 'Notifications',
    };

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon:
              Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text(title,
            style: TextStyle(
                color: context.palette.textPrimary,
                fontWeight: FontWeight.w700))),
        actions: [
          if (kind == 'all')
            TextButton(
              onPressed: () => context.push('/notifications'),
              child: const Text('View All'),
            ),
          IconButton(
            onPressed: () => context.push('/notifications/preferences'),
            icon: Icon(Icons.tune_rounded, color: context.palette.textPrimary),
          ),
        ],
      ),
      body: Consumer(
        builder: (context, ref, _) {
          final user = ref.watch(authRepositoryProvider).currentUser;
          if (user == null) {
            return const Center(child: Text('Sign in to see notifications'));
          }
          return StreamBuilder<List<NotificationModel>>(
            stream: ref.read(notificationRepositoryProvider).streamNotifications(user.uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = (snapshot.data ?? []).where((n) {
                if (kind == 'messages') return n.type == NotificationType.system;
                if (kind == 'calls') return n.type == NotificationType.call;
                if (kind == 'mentions') return n.type == NotificationType.mention;
                if (kind == 'likes') return n.type == NotificationType.like;
                return true;
              }).toList();
              if (items.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none_rounded, size: 64,
                          color: context.palette.textMuted),
                      const SizedBox(height: 16),
                      Text('No notifications yet',
                          style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Text('When someone interacts with your content,\nyou\'ll see it here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: context.palette.textMuted,
                              fontSize: 13)),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final n = items[i];
                  return InkWell(
                    onTap: () {
                      if (!n.isRead) {
                        ref.read(notificationRepositoryProvider).markRead(n.id);
                      }
                      context.push('/notifications/details', extra: n);
                    },
                    borderRadius: BorderRadius.circular(15),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: n.isRead
                            ? context.palette.card
                            : context.palette.brandSoft.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: context.palette.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: context.palette.brandContainer,
                            backgroundImage: n.actorPhotoUrl != null && n.actorPhotoUrl!.isNotEmpty
                                ? NetworkImage(n.actorPhotoUrl!)
                                : null,
                            child: n.actorPhotoUrl == null || n.actorPhotoUrl!.isEmpty
                                ? Text(n.actorDisplayName.isNotEmpty ? n.actorDisplayName[0] : '?',
                                    style: const TextStyle(
                                        color: _violet, fontWeight: FontWeight.w800))
                                : null,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 13,
                                        height: 1.3),
                                    children: [
                                      TextSpan(
                                          text: n.actorDisplayName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      TextSpan(text: ' ${_notificationText(n)}'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(_timeAgo(n.createdAt),
                                    style: TextStyle(
                                        color: context.palette.textSecondary,
                                        fontSize: 11)),
                              ],
                            ),
                          ),
                          if (n.type == NotificationType.follow)
                            TextButton(
                              onPressed: () =>
                                  context.push('/profile/${n.actorUid}'),
                              style: TextButton.styleFrom(
                                  backgroundColor: _violet,
                                  foregroundColor: context.palette.onBrand,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(9))),
                              child: const Text('Follow Back', style: TextStyle(fontSize: 11)),
                            )
                          else
                            Icon(_iconForType(n.type), color: _violet, size: 19),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  String _notificationText(NotificationModel n) {
    return switch (n.type) {
      NotificationType.like => 'liked your post.',
      NotificationType.comment => 'commented on your post.',
      NotificationType.follow => 'started following you.',
      NotificationType.mention => 'mentioned you.',
      NotificationType.call => 'called you.',
      NotificationType.repost => 'reposted your post.',
      NotificationType.liveInvite => 'invited you to a live stream.',
      NotificationType.live => 'is live now — join the stream.',
      NotificationType.system => n.previewText ?? 'sent you a notification.',
    };
  }

  IconData _iconForType(NotificationType type) {
    return switch (type) {
      NotificationType.like => Icons.favorite_rounded,
      NotificationType.comment => Icons.chat_bubble_rounded,
      NotificationType.follow => Icons.person_add_rounded,
      NotificationType.mention => Icons.alternate_email_rounded,
      NotificationType.call => Icons.call_rounded,
      NotificationType.repost => Icons.share_rounded,
      NotificationType.liveInvite => Icons.videocam_rounded,
      NotificationType.live => Icons.sensors_rounded,
      NotificationType.system => Icons.notifications_rounded,
    };
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

/// Notification details. Renders a real [NotificationModel] from Firestore.
class NotificationDetailsScreen extends ConsumerStatefulWidget {
  const NotificationDetailsScreen({super.key, required this.notification});

  final NotificationModel notification;

  @override
  ConsumerState<NotificationDetailsScreen> createState() =>
      _NotificationDetailsScreenState();
}

class _NotificationDetailsScreenState
    extends ConsumerState<NotificationDetailsScreen> {
  NotificationModel get notification => widget.notification;

  @override
  void initState() {
    super.initState();
    if (!widget.notification.isRead && widget.notification.id.isNotEmpty) {
      Future.microtask(
        () => ref
            .read(notificationRepositoryProvider)
            .markRead(widget.notification.id),
      );
    }
  }

  String get _actionText => switch (notification.type) {
        NotificationType.like => 'liked your post',
        NotificationType.comment => 'commented on your post',
        NotificationType.follow => 'started following you',
        NotificationType.mention => 'mentioned you',
        NotificationType.call => 'called you',
        NotificationType.repost => 'reposted your post',
        NotificationType.liveInvite => 'invited you to a live stream',
        NotificationType.live => 'is live now',
        NotificationType.system => notification.previewText ?? 'sent you a notification',
      };

  String get _formattedDate {
    final d = notification.createdAt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    final period = d.hour < 12 ? 'AM' : 'PM';
    return '${months[d.month - 1]} ${d.day}, ${d.year} · $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final name = n.actorDisplayName.isNotEmpty
        ? n.actorDisplayName
        : (n.actorUsername.isNotEmpty ? n.actorUsername : 'Someone');
    final initial = name.characters.first.toUpperCase();
    final hasPost = n.postId != null && n.postId!.isNotEmpty;
    final hasActor = n.actorUid.isNotEmpty;
    final preview = n.previewText;
    final hasPhoto = n.actorPhotoUrl?.isNotEmpty ?? false;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text('Notification Details',
            style: TextStyle(color: context.palette.textPrimary, fontWeight: FontWeight.w700))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: context.palette.brandContainer,
                backgroundImage: hasPhoto ? NetworkImage(n.actorPhotoUrl!) : null,
                child: hasPhoto
                    ? null
                    : Text(initial,
                        style: const TextStyle(
                            color: _violet, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            color: context.palette.textPrimary, fontWeight: FontWeight.w700)),
                    Text('$_actionText · $_formattedDate',
                        style: TextStyle(color: context.palette.textSecondary, fontSize: 11.5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.palette.border)),
            child: Text(
                preview != null && preview.isNotEmpty
                    ? '$name $_actionText: "$preview"'
                    : '$name $_actionText.',
                style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
          ),
          if (hasPost || hasActor) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (hasPost)
                  _pillButton(context, Icons.forum_outlined, 'View Post',
                      () => context.push('/post/${n.postId}')),
                if (hasActor)
                  _pillButton(context, Icons.person_outline, 'View Profile',
                      () => context.push('/profile/${n.actorUid}')),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (hasActor)
                _pillButton(context, Icons.notifications_off_outlined,
                    'Mute Sender', () async {
                  final uid = ref.read(authRepositoryProvider).currentUser?.uid;
                  if (uid == null || uid.isEmpty) return;
                  await ref
                      .read(notificationRepositoryProvider)
                      .muteSender(uid, n.actorUid);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Muted notifications from $name')),
                  );
                  context.pop();
                }),
              _pillButton(context, Icons.delete_outline_rounded,
                  'Delete', () async {
                await ref
                    .read(notificationRepositoryProvider)
                    .deleteNotification(n.id);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Notification deleted')),
                );
                context.pop();
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pillButton(BuildContext context, IconData icon, String label, VoidCallback onTap) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.border),
            ),
            child: Column(
              children: [
                Icon(icon, color: _violet, size: 18),
                const SizedBox(height: 4),
                Text(label,
                    style: TextStyle(
                        color: context.palette.textPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      );
}


/// Notification preferences matching UIUX `x (36).png`.
class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  final _push = {
    'Likes': true,
    'Comments': true,
    'Reposts': true,
    'New Followers': true,
    'Mentions': true,
    'Direct Messages': true,
    'Calls': true,
    'Live Streams': true,
  };
  final _community = {
    'Community Posts': true,
    'Announcements': true,
    'Invitations': true,
    'Moderation Updates': true,
  };
  final _email = {
    'Weekly Digest': true,
    'Security Alerts': true,
    'Product Updates': false,
  };

  bool _quietHours = false;
  TimeOfDay _quietFrom = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietTo = const TimeOfDay(hour: 7, minute: 0);
  String _sound = 'Default';
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  static const _sounds = ['Default', 'Chime', 'Ding', 'Pulse', 'Silent'];

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      setState(() {
        _loading = false;
        _loadError = 'Sign in to manage notification preferences.';
      });
      return;
    }
    try {
      final data = await ref
          .read(notificationRepositoryProvider)
          .getNotificationPreferences(uid);
      if (!mounted) return;
      setState(() {
        _applyMap(_push, data['push']);
        _applyMap(_community, data['community']);
        _applyMap(_email, data['email']);
        final quiet = data['quietHours'];
        if (quiet is Map) {
          _quietHours = quiet['enabled'] as bool? ?? _quietHours;
          _quietFrom = _parseTime(quiet['from']?.toString()) ?? _quietFrom;
          _quietTo = _parseTime(quiet['to']?.toString()) ?? _quietTo;
        }
        final sound = data['sound']?.toString();
        if (_sounds.contains(sound)) _sound = sound!;
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError =
              'Could not load preferences. Your saved values are unchanged.';
        });
      }
    }
  }

  void _applyMap(Map<String, bool> target, dynamic source) {
    if (source is! Map) return;
    for (final key in target.keys.toList()) {
      final value = source[key];
      if (value is bool) target[key] = value;
    }
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null) return null;
    final pieces = value.split(':');
    if (pieces.length != 2) return null;
    final hour = int.tryParse(pieces[0]);
    final minute = int.tryParse(pieces[1]);
    if (hour == null || minute == null || hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _serializeTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _savePreferences() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || uid.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(notificationRepositoryProvider)
          .saveNotificationPreferences(
        uid,
        {
          'push': Map<String, bool>.from(_push),
          'community': Map<String, bool>.from(_community),
          'email': Map<String, bool>.from(_email),
          'quietHours': {
            'enabled': _quietHours,
            'from': _serializeTime(_quietFrom),
            'to': _serializeTime(_quietTo),
          },
          'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
          'sound': _sound,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification preferences saved.')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not save notification preferences.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _fmt(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: context.palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(child: Text('Notification Preferences',
            style: TextStyle(color: context.palette.textPrimary, fontWeight: FontWeight.w700))),
        actions: [
          TextButton(
              onPressed: _loading || _saving ? null : _savePreferences,
              child: Text(_saving ? 'Saving…' : 'Save'))
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_loadError!, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.palette.brandSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              color: _violet, size: 19),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Settings save to your account. Push opt-outs apply to likes, comments, reposts, new followers, mentions and direct messages; quiet hours also suppress message/social pushes using the saved device UTC offset. Community, email, calls/live streams and sound delivery are not connected yet.',
                              style: TextStyle(
                                  color: context.palette.textSecondary, fontSize: 11.5, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _group('PUSH NOTIFICATIONS', _push),
                    _group('COMMUNITY NOTIFICATIONS', _community),
                    _group('EMAIL NOTIFICATIONS', _email),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.palette.border)),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.bedtime_outlined,
                                  color: _violet, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('Quiet Hours',
                                    style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                              ),
                              Switch(
                                value: _quietHours,
                                activeThumbColor: _violet,
                                onChanged: (v) =>
                                    setState(() => _quietHours = v),
                              ),
                            ],
                          ),
                          if (_quietHours)
                            Padding(
                              padding: const EdgeInsets.only(left: 30, top: 2),
                              child: Column(
                                children: [
                                  Text(
                                      'Message and social pushes are muted during this daily window.',
                                      style: TextStyle(
                                          color: context.palette.textSecondary, fontSize: 11)),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _timeChip('From', _quietFrom, () async {
                                        final t = await showTimePicker(
                                            context: context,
                                            initialTime: _quietFrom);
                                        if (t != null) {
                                          setState(() => _quietFrom = t);
                                        }
                                      }),
                                      Padding(
                                        padding:
                                            const EdgeInsets.symmetric(horizontal: 8),
                                        child: Icon(Icons.arrow_forward_rounded,
                                            color: context.palette.textSecondary, size: 16),
                                      ),
                                      _timeChip('To', _quietTo, () async {
                                        final t = await showTimePicker(
                                            context: context,
                                            initialTime: _quietTo);
                                        if (t != null) {
                                          setState(() => _quietTo = t);
                                        }
                                      }),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          const Divider(height: 16),
                          Row(
                            children: [
                              const Icon(Icons.volume_up_outlined,
                                  color: _violet, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('Notification Sound',
                                    style: TextStyle(
                                        color: context.palette.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                              ),
                              DropdownButton<String>(
                                value: _sound,
                                underline: const SizedBox.shrink(),
                                icon: Icon(Icons.chevron_right_rounded,
                                    color: context.palette.textSecondary, size: 20),
                                items: _sounds
                                    .map((s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s,
                                            style: TextStyle(
                                                color: context.palette.textSecondary, fontSize: 12))))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _sound = v ?? _sound),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 30, top: 2),
                              child: Text(
                                  'Saved preference only; push playback does not use this sound yet.',
                                  style:
                                      TextStyle(color: context.palette.textSecondary, fontSize: 11)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _timeChip(String label, TimeOfDay t, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
              color: context.palette.brandSoft,
              borderRadius: BorderRadius.circular(10)),
          child: Column(
            children: [
              Text(label, style: TextStyle(color: context.palette.textSecondary, fontSize: 9.5)),
              Text(_fmt(t),
                  style: const TextStyle(
                      color: _violet,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _group(String title, Map<String, bool> values) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(title,
                style: const TextStyle(
                    color: _violet,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6)),
          ),
          Container(
            decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.palette.border)),
            child: Column(
              children: [
                for (final entry in values.entries)
                  SwitchListTile(
                    title: Text(entry.key,
                        style: TextStyle(color: context.palette.textPrimary, fontSize: 13.5)),
                    value: entry.value,
                    activeThumbColor: _violet,
                    onChanged: (v) => setState(() => values[entry.key] = v),
                  ),
              ],
            ),
          ),
        ],
      );
}
