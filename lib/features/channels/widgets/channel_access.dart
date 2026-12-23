import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/channels/models/channel_models.dart';
import 'package:postgram/features/channels/repositories/channel_repository.dart';
import 'package:postgram/shared/models/channel_model.dart';

/// Channel ids with an in-flight owner-member backfill (prevents the
/// write-in-build from firing on every stream rebuild).
final Set<String> _ownerBackfillRequested = <String>{};

/// Resolved access for the signed-in user on a channel page.
class ChannelAccess {
  const ChannelAccess({
    required this.channel,
    required this.member,
    required this.uid,
    required this.role,
  });

  final ChannelModel channel;
  final ChannelMember? member;
  final String? uid;
  final ChannelRole role;

  String get channelId => channel.id;
  String get myUid => uid ?? '';
  bool get signedIn => (uid ?? '').isNotEmpty;
  bool get isOwner => role == ChannelRole.owner;
  bool get isAdmin => role.atLeast(ChannelRole.admin);
  bool get canModerate => role.atLeast(ChannelRole.moderator);
  ChannelNotificationLevel get notificationLevel =>
      member?.notifications ?? ChannelNotificationLevel.all;

  /// True when the signed-in user outranks [other] and may act on them.
  bool canActOn(ChannelMember other) {
    if (!canModerate || other.uid == myUid) return false;
    if (other.uid == channel.ownerUid) return false;
    if (isOwner) return true;
    return role.rank > other.role.rank;
  }
}

ChannelRole resolveChannelRole(
  ChannelModel channel,
  ChannelMember? member,
  String? uid,
) {
  if (uid == null || uid.isEmpty) return member?.role ?? ChannelRole.member;
  if (channel.ownerUid == uid) return ChannelRole.owner;
  if (channel.adminUids.contains(uid)) {
    final role = member?.role;
    if (role != null && role.rank >= ChannelRole.admin.rank) return role;
    return ChannelRole.admin;
  }
  return member?.role ?? ChannelRole.member;
}

/// Standard channel page scaffold: streams the channel and the signed-in
/// user's membership, then hands both to [body]. Shows loading, missing and
/// permission states so individual screens never repeat that wiring.
class ChannelPage extends ConsumerWidget {
  const ChannelPage({
    super.key,
    required this.channelId,
    required this.title,
    required this.body,
    this.actions,
    this.minRole,
    this.floatingActionButton,
    this.showWordmark = false,
  });

  final String channelId;
  final String title;
  final List<Widget> Function(BuildContext context, ChannelAccess access) body;
  final List<Widget>? actions;
  final ChannelRole? minRole;
  final Widget? floatingActionButton;
  final bool showWordmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(channelRepositoryProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    return StreamBuilder<ChannelModel?>(
      stream: repo.streamChannel(channelId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _messagePage(
            context,
            title,
            icon: Icons.cloud_off_rounded,
            message: 'This channel could not be loaded.',
            detail: '${snapshot.error}',
          );
        }
        if (!snapshot.hasData) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _loadingPage(context, title);
          }
          return _messagePage(
            context,
            title,
            icon: Icons.podcasts_rounded,
            message: 'Channel not found.',
            detail: 'It may have been deleted or you may not have access.',
          );
        }
        final channel = snapshot.data!;
        return StreamBuilder<ChannelMember?>(
          stream: (uid ?? '').isEmpty
              ? Stream<ChannelMember?>.value(null)
              : repo.management.streamMember(channelId, uid!),
          builder: (context, memberSnapshot) {
            final member = memberSnapshot.data;
            final role = resolveChannelRole(channel, member, uid);
            final access = ChannelAccess(
              channel: channel,
              member: member,
              uid: uid,
              role: role,
            );
            if (role == ChannelRole.owner &&
                member == null &&
                !_ownerBackfillRequested.contains(channelId)) {
              // Backfills the owner document for channels created before the
              // members sub-collection existed. Guarded so a stream rebuild or
              // Firestore reconnect does not fire the write repeatedly.
              _ownerBackfillRequested.add(channelId);
              unawaited(
                repo.management
                    .ensureOwnerMember(
                      channelId: channelId,
                      ownerUid: channel.ownerUid,
                    )
                    .whenComplete(() => _ownerBackfillRequested.remove(channelId)),
              );
            }
            if (minRole != null && !role.atLeast(minRole!)) {
              return _messagePage(
                context,
                title,
                icon: Icons.lock_outline_rounded,
                message: '${minRole!.label} access only',
                detail:
                    'Ask a channel administrator if you need access to this area.',
              );
            }
            return Pk.page(
              context: context,
              title: title,
              actions: actions,
              showWordmark: showWordmark,
              floatingActionButton: floatingActionButton,
              children: body(context, access),
            );
          },
        );
      },
    );
  }

  Widget _loadingPage(BuildContext context, String title) {
    return Pk.page(
      context: context,
      title: title,
      children: const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 80),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
    );
  }

  Widget _messagePage(
    BuildContext context,
    String title, {
    required IconData icon,
    required String message,
    String? detail,
  }) {
    final palette = Palette.of(context);
    return Pk.page(
      context: context,
      title: title,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, size: 44, color: palette.textMuted),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 6),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 18),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Rounded avatar from a photo URL with initials fallback.
class ChannelAvatar extends StatelessWidget {
  const ChannelAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 22,
    this.icon,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final url = (photoUrl ?? '').trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette.brand.withValues(alpha: 0.12),
      foregroundImage: url.isEmpty ? null : NetworkImage(url),
      onForegroundImageError: url.isEmpty ? null : (_, __) {},
      child: icon != null
          ? Icon(icon, color: palette.brand, size: radius)
          : Text(
              initialsOf(name),
              style: TextStyle(
                color: palette.brand,
                fontSize: radius * 0.72,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

/// Initials fallback for [ChannelAvatar].
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first)
      .toUpperCase();
}
