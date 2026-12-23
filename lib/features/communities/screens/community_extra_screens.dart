import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Community & group extra screens matching UIUX:
/// `x (14).png` Group Invitations, `x (51).png` Join Requests,
/// `x (9).png` Invite Link, `x (8).png` Pinned Messages,
/// `x (50).png` Group Media, `x (54).png` Community Roles,
/// `x (46).png` Discover Communities, `x (64).png` Add Members,
/// `x (65).png` Leave Group.

/// Shared app bar for the community extra screens (theme-aware, safe back).
PreferredSizeWidget _communityAppBar(
  BuildContext context,
  String title, {
  String fallback = '/communities',
}) {
  final palette = context.palette;
  return AppBar(
    backgroundColor: palette.surface,
    elevation: 0,
    leading: IconButton(
      tooltip: 'Back',
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(fallback);
        }
      },
      icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
    ),
    title: Text(
      title,
      style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w700),
    ),
  );
}

/// Centered empty / error / hint message used by the community extra screens.
class _CommunityStateView extends StatelessWidget {
  const _CommunityStateView({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: palette.brand, size: 46),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Group invitations: real pending community invitations for the signed-in user.
class GroupInvitationsScreen extends ConsumerWidget {
  const GroupInvitationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: _communityAppBar(context, 'Group Invitations'),
      body: uid.isEmpty
          ? const _CommunityStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Sign in required',
              message: 'Sign in to see your community invitations.',
            )
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(communityRepositoryProvider)
                  .streamIncomingInvitations(uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _CommunityStateView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Invitations could not be loaded',
                    message: 'Check your connection and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final invites = snapshot.data!;
                if (invites.isEmpty) {
                  return const _CommunityStateView(
                    icon: Icons.mail_outline_rounded,
                    title: 'No pending invitations',
                    message:
                        'When someone invites you to a community, it will appear here.',
                  );
                }
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: invites.length,
                      itemBuilder: (context, i) => KeyedSubtree(
                        key: ValueKey(invites[i]['id']),
                        child: _InvitationTile(invite: invites[i], uid: uid),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Join requests matching UIUX `x (51).png`.
class JoinRequestsScreen extends ConsumerStatefulWidget {
  const JoinRequestsScreen({super.key, this.communityId, this.community});

  final String? communityId;
  final CommunityModel? community;

  @override
  ConsumerState<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends ConsumerState<JoinRequestsScreen> {
  final Set<String> _resolving = <String>{};
  final Map<String, Future<Map<String, dynamic>>> _profileFutures = {};

  String get _communityId => widget.community?.id ?? widget.communityId ?? '';

  /// Whether the current user may approve/reject (owner / moderator / a member
  /// granted `approveRequests`). When the community model isn't available we
  /// still render the actions — the repository and Firestore rules enforce.
  bool _canApprove() {
    final c = widget.community;
    if (c == null) return true;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    return c.hasPermission(uid, CommunityPermissions.approveRequests);
  }

  Future<Map<String, dynamic>> _profileFor(String uid) =>
      _profileFutures.putIfAbsent(
        uid,
        () => ref.read(communityRepositoryProvider).getUserProfile(uid),
      );

  Future<void> _resolve(String uid, bool approve) async {
    if (_resolving.contains(uid)) return;
    setState(() => _resolving.add(uid));
    try {
      await ref
          .read(communityRepositoryProvider)
          .resolveJoinRequest(
            communityId: _communityId,
            userUid: uid,
            approve: approve,
            actorUid: ref.read(authRepositoryProvider).currentUser?.uid ?? '',
          );
    } catch (e) {
      debugPrint('[Communities] extra screen operation failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update the join request. Check moderator access.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resolving.remove(uid));
    }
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
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Join Requests',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      body: _communityId.isEmpty
          ? const Center(
              child: Text('Open join requests from community settings.'),
            )
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(communityRepositoryProvider)
                  .streamJoinRequests(_communityId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Join requests could not be loaded.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final requests = snapshot.data!;
                return requests.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.how_to_reg_outlined,
                                color: context.palette.brand,
                                size: 46,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No pending requests',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'New join requests will appear here.',
                                style: TextStyle(
                                  color: context.palette.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: requests.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final request = requests[i];
                          final uid = (request['uid'] ?? request['id'])
                              .toString();
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.palette.surface,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: context.palette.border),
                            ),
                            child: Row(
                              children: [
                                FutureBuilder(
                                  future: _profileFor(uid),
                                  builder: (context, userSnapshot) {
                                    final user =
                                        userSnapshot.data ??
                                        <String, dynamic>{};
                                    final displayName =
                                        (user['displayName'] ??
                                                user['name'] ??
                                                user['username'] ??
                                                uid)
                                            .toString();
                                    final photo =
                                        (user['photoURL'] ??
                                                user['photoUrl'] ??
                                                '')
                                            .toString();
                                    return CircleAvatar(
                                      radius: 22,
                                      backgroundImage: photo.isEmpty
                                          ? null
                                          : NetworkImage(photo),
                                      backgroundColor:
                                          context.palette.brandSoft,
                                      child: photo.isNotEmpty
                                          ? null
                                          : Text(
                                              displayName.isEmpty
                                                  ? '?'
                                                  : displayName[0]
                                                        .toUpperCase(),
                                              style: TextStyle(
                                                color: context.palette.brand,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      FutureBuilder(
                                        future: _profileFor(uid),
                                        builder: (context, userSnapshot) {
                                          final user =
                                              userSnapshot.data ??
                                              <String, dynamic>{};
                                          return Text(
                                            (user['displayName'] ??
                                                    user['name'] ??
                                                    user['username'] ??
                                                    uid)
                                                .toString(),
                                            style: TextStyle(
                                              color:
                                                  context.palette.textPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          );
                                        },
                                      ),
                                      Text(
                                        'Requested ${_timeAgo(request['createdAt'])}',
                                        style: TextStyle(
                                          color: context.palette.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_canApprove()) ...[
                                  IconButton(
                                    onPressed: _resolving.contains(uid)
                                        ? null
                                        : () => _resolve(uid, true),
                                    icon: _resolving.contains(uid)
                                        ? const SizedBox.square(
                                            dimension: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            Icons.check_circle_rounded,
                                            color: context.palette.positive,
                                            size: 26,
                                          ),
                                  ),
                                  IconButton(
                                    onPressed: _resolving.contains(uid)
                                        ? null
                                        : () => _resolve(uid, false),
                                    icon: Icon(
                                      Icons.cancel_rounded,
                                      color: context.palette.negative,
                                      size: 26,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      );
              },
            ),
    );
  }

  String _timeAgo(dynamic value) {
    final date = value is DateTime
        ? value
        : value is Timestamp
        ? value.toDate()
        : DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'recently';
    final delta = DateTime.now().difference(date);
    if (delta.inMinutes < 1) return 'just now';
    if (delta.inHours < 1) return '${delta.inMinutes}m ago';
    if (delta.inDays < 1) return '${delta.inHours}h ago';
    return '${delta.inDays}d ago';
  }
}

/// Invite link: real join link + QR for a community, from its live document.
class InviteLinkScreen extends ConsumerWidget {
  const InviteLinkScreen({super.key, this.communityId});

  final String? communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = communityId ?? '';
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: _communityAppBar(context, 'Invite Link'),
      body: id.isEmpty
          ? const _CommunityStateView(
              icon: Icons.link_off_rounded,
              title: 'No community selected',
              message: "Open the invite link from a community's settings.",
            )
          : StreamBuilder<CommunityModel?>(
              stream: ref.read(communityRepositoryProvider).streamCommunity(id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _CommunityStateView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load the community',
                    message: 'Check your connection and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final community = snapshot.data;
                if (community == null) {
                  return const _CommunityStateView(
                    icon: Icons.search_off_rounded,
                    title: 'Community not found',
                    message: 'It may have been deleted.',
                  );
                }
                return _InviteLinkBody(community: community);
              },
            ),
    );
  }
}

class _InviteLinkBody extends StatelessWidget {
  const _InviteLinkBody({required this.community});

  final CommunityModel community;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final link =
        'https://postgram.app/communities/${Uri.encodeComponent(community.id)}';
    final initial = community.name.trim().isEmpty
        ? '?'
        : community.name.trim()[0].toUpperCase();

    Widget card({required Widget child}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: child,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: palette.brandSoft,
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: palette.brand,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        community.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${community.isPrivate ? 'Private' : 'Public'} · ${community.memberUids.length} members',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Invite link',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SelectableText(
                      link,
                      style: TextStyle(color: palette.brand, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.brand,
                      foregroundColor: palette.onBrand,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: link));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Invite link copied')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text(
                      'Copy link',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            card(
              child: Column(
                children: [
                  Text(
                    'Scan to join',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // QR codes need a light background to scan in dark mode too.
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: QrImageView(data: link, size: 180),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              community.isPrivate
                  ? 'Private community: admins review join requests.'
                  : 'Public community: anyone with this link can find it.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pinned messages backed by real Firestore pinned community posts.
class PinnedMessagesScreen extends ConsumerWidget {
  const PinnedMessagesScreen({super.key, this.communityId});

  final String? communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final id = communityId ?? '';
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
    final repo = ref.watch(communityRepositoryProvider);

    final stream = id.isNotEmpty
        ? repo.streamPinnedCommunityPosts(id)
        : repo.streamAllPinnedCommunityPostsForUser(uid);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: _communityAppBar(
        context,
        'Pinned Messages',
        fallback: id.isEmpty ? '/communities' : '/communities/$id',
      ),
      body: id.isEmpty && uid.isEmpty
          ? const _CommunityStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Sign in required',
              message: 'Sign in to view pinned messages from your communities.',
            )
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _CommunityStateView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Pinned messages unavailable',
                    message: 'Check your connection and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final pinned = snapshot.data!;
                if (pinned.isEmpty) {
                  return const _CommunityStateView(
                    icon: Icons.push_pin_outlined,
                    title: 'No pinned messages yet',
                    message:
                        'Posts or announcements pinned by moderators appear here.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: pinned.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final post = pinned[index];
                    final postCommunityId =
                        (post['communityId'] ?? id).toString();
                    final communityName =
                        (post['communityName'] ?? '').toString();
                    final text = (post['text'] ?? '').toString();
                    final mediaUrl = (post['mediaUrl'] ?? '').toString();
                    final authorName =
                        (post['authorName'] ?? 'Member').toString();

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: postCommunityId.isNotEmpty
                          ? () => context.push(
                                '/communities/${Uri.encodeComponent(postCommunityId)}',
                              )
                          : null,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.push_pin_rounded,
                                  size: 16,
                                  color: palette.brand,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    communityName.isNotEmpty
                                        ? '$authorName · $communityName'
                                        : authorName,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (postCommunityId.isNotEmpty &&
                                    post['id'] != null)
                                  IconButton(
                                    tooltip: 'Unpin',
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: palette.textSecondary,
                                    ),
                                    onPressed: () async {
                                      try {
                                        await repo.togglePinCommunityPost(
                                          communityId: postCommunityId,
                                          postId: post['id'].toString(),
                                          isPinned: false,
                                          actorUid: uid,
                                        );
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Could not unpin: $e',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                  ),
                              ],
                            ),
                            if (text.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                text,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 13.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            if (mediaUrl.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  mediaUrl,
                                  height: 160,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

/// Group media: real photos shared in a community, in a responsive grid.
class GroupMediaScreen extends ConsumerWidget {
  const GroupMediaScreen({super.key, this.communityId});

  final String? communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final id = communityId ?? '';
    return Scaffold(
      backgroundColor: palette.background,
      appBar: _communityAppBar(
        context,
        'Group Media',
        fallback: id.isEmpty ? '/communities' : '/communities/$id',
      ),
      body: id.isEmpty
          ? const _CommunityStateView(
              icon: Icons.photo_library_outlined,
              title: 'No community selected',
              message: 'Open media from a community to see its photos.',
            )
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: ref
                  .read(communityRepositoryProvider)
                  .streamCommunityPosts(id, mediaOnly: true),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _CommunityStateView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Media could not be loaded',
                    message: 'Check your connection and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final posts = snapshot.data!;
                if (posts.isEmpty) {
                  return const _CommunityStateView(
                    icon: Icons.photo_library_outlined,
                    title: 'No media yet',
                    message: 'Photos shared in this community appear here.',
                  );
                }
                final width = MediaQuery.sizeOf(context).width;
                final columns = width >= 900
                    ? 5
                    : width >= 600
                    ? 4
                    : 3;
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: posts.length,
                  itemBuilder: (context, i) {
                    final url = (posts[i]['mediaUrl'] ?? '').toString();
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: () => _openGroupMedia(context, url),
                        child: Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => ColoredBox(
                            color: palette.surface,
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  void _openGroupMedia(BuildContext context, String url) {
    if (url.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(
          child: Image.network(url, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Community roles matching UIUX `x (54).png`.
class CommunityRolesScreen extends ConsumerWidget {
  const CommunityRolesScreen({super.key, this.communityId, this.community});

  final String? communityId;
  final CommunityModel? community;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = community?.id ?? communityId ?? '';
    final repository = ref.watch(communityRepositoryProvider);
    return StreamBuilder<CommunityModel?>(
      stream: id.isEmpty ? null : repository.streamCommunity(id),
      initialData: community,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return Scaffold(
          backgroundColor: context.palette.background,
          appBar: AppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: Icon(
                Icons.arrow_back_rounded,
                color: context.palette.textPrimary,
              ),
            ),
            title: AppBarTitleWithLogo(
              child: Text(
                'Community Roles',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          body: id.isEmpty
              ? const Center(
                  child: Text('Open roles from a specific community.'),
                )
              : snapshot.hasError
              ? const Center(child: Text('Roles could not be loaded.'))
              : data == null
              ? const Center(child: CircularProgressIndicator())
              : _rolesBody(context, ref, data),
        );
      },
    );
  }

  Widget _rolesBody(BuildContext context, WidgetRef ref, CommunityModel community) {
    final moderators = community.moderatorUids
        .where((uid) => uid != community.ownerUid)
        .toSet();
    final members = community.memberUids.toSet();
    final regularMembers = members
        .where((uid) => uid != community.ownerUid && !moderators.contains(uid))
        .length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.palette.brandSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: context.palette.brand,
                child: Icon(
                  Icons.groups_rounded,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Roles control community responsibilities',
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      community.name,
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _roleCard(
          context,
          'Owner',
          'Full control of the community. Can manage roles and settings.',
          community.ownerUid.isEmpty ? 0 : 1,
          'All permissions',
          Icons.workspace_premium_outlined,
        ),
        _roleCard(
          context,
          'Moderator',
          'Reviews join requests and manages community members.',
          moderators.where(members.contains).length,
          'Member management',
          Icons.gavel_rounded,
        ),
        _roleCard(
          context,
          'Member',
          'Joined members without owner or moderator access.',
          regularMembers,
          'Basic access',
          Icons.groups_rounded,
        ),
        const SizedBox(height: 16),
        _customRolesHeader(context, community, _canManageCommunity(ref, community)),
        if (community.customRoles.isEmpty)
          _roleHintCard(
            context,
            _canManageCommunity(ref, community)
                ? 'No custom roles yet. Create one to grant specific powers (e.g. a "Media Mod" who can only delete posts).'
                : 'This community has no custom roles beyond the built-in tiers.',
          )
        else
          for (final role in community.customRoles)
            _customRoleCard(context, ref, community, role),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => context.push(
              '/communities/${Uri.encodeComponent(community.id)}/members',
              extra: community,
            ),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.brand,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            icon: const Icon(Icons.people_alt_outlined),
            label: const Text('Manage Members'),
          ),
        ),
      ],
    );
  }

  bool _canManageCommunity(WidgetRef ref, CommunityModel community) {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    return uid != null &&
        uid.isNotEmpty &&
        (community.ownerUid == uid || community.moderatorUids.contains(uid));
  }

  Widget _customRolesHeader(
    BuildContext context,
    CommunityModel community,
    bool canManage,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Custom roles',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        if (canManage)
          TextButton.icon(
            onPressed: () => _openRoleEditor(context, community),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New'),
            style: TextButton.styleFrom(
              foregroundColor: context.palette.brand,
            ),
          ),
      ],
    );
  }

  Widget _roleHintCard(BuildContext context, String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.brandSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: context.palette.textSecondary,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _customRoleCard(
    BuildContext context,
    WidgetRef ref,
    CommunityModel community,
    CommunityRole role,
  ) {
    final canManage = _canManageCommunity(ref, community);
    final color = Color(role.color);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(Icons.badge_outlined, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  role.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                '${role.memberUids.length} ${role.memberUids.length == 1 ? 'member' : 'members'}',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 11,
                ),
              ),
              if (canManage) ...[
                IconButton(
                  tooltip: 'Edit role',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.edit_outlined,
                      size: 18, color: context.palette.textSecondary),
                  onPressed: () => _openRoleEditor(context, community, role: role),
                ),
                IconButton(
                  tooltip: 'Delete role',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 18, color: context.palette.negative),
                  onPressed: () => _confirmDeleteRole(context, ref, community, role),
                ),
              ],
            ],
          ),
          if (role.permissions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final permission in role.permissions)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      CommunityPermissions.label(permission),
                      style: TextStyle(
                        color: color,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _openRoleEditor(
    BuildContext context,
    CommunityModel community, {
    CommunityRole? role,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _CommunityRoleEditorDialog(
        community: community,
        existing: role,
      ),
    );
  }

  Future<void> _confirmDeleteRole(
    BuildContext context,
    WidgetRef ref,
    CommunityModel community,
    CommunityRole role,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete custom role?'),
        content: Text('"${role.name}" will be removed from this community.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(communityRepositoryProvider).deleteCustomRole(
            communityId: community.id,
            roleId: role.id,
            actorUid: ref.read(authRepositoryProvider).currentUser?.uid ?? '',
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete role: $e')),
        );
      }
    }
  }

  Widget _roleCard(
    BuildContext context,
    String title,
    String description,
    int userCount,
    String permissionSummary,
    IconData icon,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: context.palette.border),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.palette.brandSoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: context.palette.brand, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$userCount ${userCount == 1 ? 'user' : 'users'}',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 14,
                    color: context.palette.brand,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    permissionSummary,
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Discover communities matching UIUX `x (46).png`.
class DiscoverCommunitiesScreen extends ConsumerWidget {
  const DiscoverCommunitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(communityRepositoryProvider);
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Discover Communities',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => context.push('/search'),
            icon: Icon(
              Icons.search_rounded,
              color: context.palette.textPrimary,
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<CommunityModel>>(
        stream: repository.streamCommunities(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Communities could not be loaded.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final communities = snapshot.data!;
          final counts = <String, int>{};
          final labels = <String, String>{};
          for (final community in communities) {
            for (final rawTopic in community.topics.toSet()) {
              final label = rawTopic.trim();
              if (label.isEmpty) continue;
              final key = label.toLowerCase();
              labels.putIfAbsent(key, () => label);
              counts.update(
                key,
                (currentCount) => currentCount + 1,
                ifAbsent: () => 1,
              );
            }
          }
          final topics = counts.keys.toList()
            ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
          final trending = [
            ...communities,
          ]..sort((a, b) => b.memberUids.length.compareTo(a.memberUids.length));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [context.palette.brand, context.palette.link],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explore Your Interests',
                      style: TextStyle(
                        color: context.palette.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Browse public communities and topics from Postgram.',
                      style: TextStyle(
                        color: context.palette.onBrand,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Categories',
                style: TextStyle(
                  color: context.palette.onBrand,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 10),
              if (topics.isEmpty)
                const _CommunityDiscoveryNotice(
                  'Public communities have not added topics yet.',
                ),
              if (topics.isNotEmpty)
                GridView.builder(
                  itemCount: topics.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 11,
                    crossAxisSpacing: 11,
                    childAspectRatio: 1.7,
                  ),
                  itemBuilder: (context, index) {
                    final key = topics[index];
                    final topic = labels[key]!;
                    final count = counts[key]!;
                    return InkWell(
                      onTap: () => context.push(
                        '/communities/topic/${Uri.encodeComponent(topic)}',
                      ),
                      borderRadius: BorderRadius.circular(15),
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: context.palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              topic,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$count ${count == 1 ? 'community' : 'communities'}',
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 18),
              Text(
                'Most Joined Communities',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 10),
              if (trending.isEmpty)
                const _CommunityDiscoveryNotice(
                  'No public communities are available yet.',
                ),
              for (final community in trending.take(5))
                _trending(context, community),
            ],
          );
        },
      ),
    );
  }

  Widget _trending(BuildContext context, CommunityModel community) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.palette.border),
    ),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: context.palette.brandSoft,
        child: Icon(Icons.group, color: context.palette.brand),
      ),
      title: Text(
        community.name,
        style: TextStyle(
          color: context.palette.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
        ),
      ),
      subtitle: Text(
        '${community.memberUids.length} members${community.topics.isEmpty ? '' : ' · ${community.topics.take(2).join(' / ')}'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: context.palette.textSecondary, fontSize: 11),
      ),
      trailing: TextButton(
        onPressed: () =>
            context.push('/communities/${Uri.encodeComponent(community.id)}'),
        style: TextButton.styleFrom(
          backgroundColor: context.palette.brand,
          foregroundColor: context.palette.onBrand,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: const Text('View', style: TextStyle(fontSize: 11.5)),
      ),
    ),
  );
}

class _CommunityDiscoveryNotice extends StatelessWidget {
  const _CommunityDiscoveryNotice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.palette.border),
    ),
    child: Text(
      message,
      style: TextStyle(
        color: context.palette.textSecondary,
        fontSize: 12,
        height: 1.4,
      ),
    ),
  );
}

/// Add members matching UIUX `x (64).png`.
class AddMembersScreen extends ConsumerStatefulWidget {
  const AddMembersScreen({super.key, this.communityId, this.community});

  final String? communityId;
  final CommunityModel? community;

  @override
  ConsumerState<AddMembersScreen> createState() => _AddMembersScreenState();
}

class _AddMembersScreenState extends ConsumerState<AddMembersScreen> {
  final _selected = <String>{};
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  List<UserProfile> _results = const [];
  CommunityModel? _loadedCommunity;
  bool _searching = false;
  bool _saving = false;

  CommunityModel? get _community => widget.community ?? _loadedCommunity;
  String get _communityId => _community?.id ?? widget.communityId ?? '';

  @override
  void initState() {
    super.initState();
    _loadedCommunity = widget.community;
    _loadCommunity();
  }

  Future<void> _loadCommunity() async {
    if (widget.community != null || _communityId.isEmpty) return;
    try {
      final community = await ref
          .read(communityRepositoryProvider)
          .getCommunity(_communityId);
      if (mounted && community != null) {
        setState(() => _loadedCommunity = community);
      }
    } catch (e) {
      debugPrint('[Communities] extra screen operation failed: $e');
      // The write remains protected by Firestore rules if the document cannot load.
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _searchUsers(query);
    });
  }

  Future<void> _searchUsers(String query) async {
    try {
      final users = await ref
          .read(profileRepositoryProvider)
          .searchUsers(query);
      if (!mounted || query != _searchController.text.trim()) return;
      final currentUid = ref.read(authRepositoryProvider).currentUser?.uid;
      final existing = _community?.memberUids.toSet() ?? <String>{};
      setState(() {
        _results = users
            .where(
              (user) => user.uid != currentUid && !existing.contains(user.uid),
            )
            .take(20)
            .toList();
        _searching = false;
      });
    } catch (e) {
      debugPrint('[Communities] extra screen operation failed: $e');
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _submit() async {
    if (_saving || _selected.isEmpty) return;
    setState(() => _saving = true);
    try {
      if (_communityId.isNotEmpty) {
        await ref
            .read(communityRepositoryProvider)
            .addMembers(
              communityId: _communityId,
              userUids: _selected.toList(),
              actorUid: ref.read(authRepositoryProvider).currentUser?.uid ?? '',
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added ${_selected.length} member(s).')),
        );
        context.pop();
      } else {
        context.pop(_selected.toList());
      }
    } catch (e) {
      debugPrint('[Communities] extra screen operation failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not add members. Check community admin access.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            _communityId.isEmpty ? 'Choose People' : 'Add Members',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving || _selected.isEmpty ? null : _submit,
            child: Text(
              _saving ? 'Adding…' : 'Done',
              style: TextStyle(
                color: context.palette.brand,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search by username',
                hintStyle: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.palette.textSecondary,
                ),
                filled: true,
                fillColor: context.palette.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide(color: context.palette.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide(color: context.palette.border),
                ),
              ),
              controller: _searchController,
              onChanged: _onSearchChanged,
            ),
          ),
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator())
                : _searchController.text.trim().length < 2
                ? const Center(
                    child: Text('Enter at least two letters to find people.'),
                  )
                : _results.isEmpty
                ? const Center(child: Text('No matching people found.'))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final user = _results[i];
                      final selected = _selected.contains(user.uid);
                      final photoUrl = user.photoUrl;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: selected
                                ? context.palette.brand
                                : context.palette.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: context.palette.brandSoft,
                              backgroundImage: (photoUrl ?? '').isNotEmpty
                                  ? NetworkImage(photoUrl!)
                                  : null,
                              child: (photoUrl ?? '').isEmpty
                                  ? Icon(
                                      Icons.person,
                                      color: context.palette.brand,
                                      size: 20,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.palette.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Checkbox(
                              value: selected,
                              activeColor: context.palette.brand,
                              onChanged: (_) => setState(() {
                                selected
                                    ? _selected.remove(user.uid)
                                    : _selected.add(user.uid);
                              }),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (_selected.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: context.palette.onBrand,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: Text(
                      _saving ? 'Adding…' : 'Add ${_selected.length} Members',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Community invitations matching UIUX `x (68).png`.
/// Lists the people the signed-in user actually follows (minus current
/// members) and writes a pending invitation plus a notification for each.
class CommunityInvitationsScreen extends ConsumerStatefulWidget {
  const CommunityInvitationsScreen({super.key, this.communityId});

  final String? communityId;

  @override
  ConsumerState<CommunityInvitationsScreen> createState() =>
      _CommunityInvitationsScreenState();
}

class _CommunityInvitationsScreenState
    extends ConsumerState<CommunityInvitationsScreen> {
  final _selected = <String>{};
  final _search = TextEditingController();
  String _query = '';
  bool _sending = false;
  late final Future<List<Map<String, dynamic>>> _people;

  @override
  void initState() {
    super.initState();
    _people = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final communityId = widget.communityId;
    if (uid == null || communityId == null || communityId.isEmpty) return [];
    return ref
        .read(communityRepositoryProvider)
        .loadInvitableFollowers(uid: uid, communityId: communityId);
  }

  Future<void> _send() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    final communityId = widget.communityId;
    if (uid == null || communityId == null || _selected.isEmpty) return;
    setState(() => _sending = true);
    try {
      final sent = await ref
          .read(communityRepositoryProvider)
          .sendInvitations(
            communityId: communityId,
            fromUid: uid,
            toUids: _selected.toList(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent == 0
                ? 'Those people were already invited'
                : 'Invitations sent to $sent ${sent == 1 ? 'person' : 'people'}',
          ),
        ),
      );
      context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final communityId = widget.communityId;
    if (communityId == null || communityId.isEmpty) {
      return const _InvitePickerScreen();
    }
    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Invite Friends',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search people to invite',
                hintStyle: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.palette.textSecondary,
                ),
                filled: true,
                fillColor: context.palette.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide(color: context.palette.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide(color: context.palette.border),
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _people,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snapshot.data ?? const <Map<String, dynamic>>[];
                final filtered = all.where((p) {
                  if (_query.isEmpty) return true;
                  final name = (p['displayName'] ?? p['name'] ?? '')
                      .toString()
                      .toLowerCase();
                  final uname = (p['username'] ?? '').toString().toLowerCase();
                  return name.contains(_query) || uname.contains(_query);
                }).toList();
                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'No followers available to invite.',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final person = filtered[i];
                    final uid = (person['uid'] ?? person['id'] ?? '')
                        .toString();
                    final name =
                        (person['displayName'] ?? person['name'] ?? 'User')
                            .toString();
                    final username = (person['username'] ?? '').toString();
                    final handle = username.startsWith('@')
                        ? username
                        : '@$username';
                    final selected = _selected.contains(uid);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: selected
                              ? context.palette.brand
                              : context.palette.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: context.palette.brandSoft,
                            backgroundImage:
                                (person['photoUrl'] ?? '').toString().isNotEmpty
                                ? NetworkImage(person['photoUrl'].toString())
                                : null,
                            child: (person['photoUrl'] ?? '').toString().isEmpty
                                ? Icon(
                                    Icons.person,
                                    color: context.palette.brand,
                                    size: 20,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  handle,
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: uid.isEmpty
                                ? null
                                : () => setState(() {
                                    selected
                                        ? _selected.remove(uid)
                                        : _selected.add(uid);
                                  }),
                            style: TextButton.styleFrom(
                              backgroundColor: selected
                                  ? context.palette.brandSoft
                                  : context.palette.brand,
                              foregroundColor: selected
                                  ? context.palette.brand
                                  : context.palette.textPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              selected ? 'Selected' : 'Invite',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_selected.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _sending ? null : _send,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.palette.brand,
                      foregroundColor: context.palette.onBrand,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: Text(
                      _sending
                          ? 'Sending...'
                          : 'Send ${_selected.length} Invitations',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Picks one of the communities you own or moderate, then opens its invite list.
class _InvitePickerScreen extends ConsumerWidget {
  const _InvitePickerScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Invite Friends',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      body: uid == null
          ? Center(
              child: Text(
                'Sign in to invite people.',
                style: TextStyle(color: palette.textSecondary),
              ),
            )
          : StreamBuilder<List<CommunityModel>>(
              stream: ref
                  .watch(communityRepositoryProvider)
                  .streamMemberCommunities(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final manageable = (snapshot.data ?? const <CommunityModel>[])
                    .where((c) =>
                        c.hasPermission(uid, CommunityPermissions.manageMembers))
                    .toList();
                if (manageable.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Only members who can manage people can invite. Your communities will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: manageable.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final community = manageable[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => context.push(
                        '/communities/invite-friends',
                        extra: community,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.groups_rounded, color: palette.brand),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    community.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    '${community.memberUids.length} members',
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

/// Community activity: invitations you can answer, and join requests waiting
/// on communities you own or moderate. Everything comes from live streams.
class CommunityActivityScreen extends ConsumerWidget {
  const CommunityActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final repo = ref.watch(communityRepositoryProvider);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Community Activity',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Invite friends',
            onPressed: () => context.push('/communities/invite-friends'),
            icon: Icon(Icons.person_add_alt_1_outlined, color: palette.brand),
          ),
        ],
      ),
      body: uid == null
          ? Center(
              child: Text(
                'Sign in to see activity.',
                style: TextStyle(color: palette.textSecondary),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _ActivityHeading('Invitations', palette),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: repo.streamIncomingInvitations(uid),
                  builder: (context, snapshot) {
                    final invites =
                        snapshot.data ?? const <Map<String, dynamic>>[];
                    if (invites.isEmpty) {
                      return _ActivityHint('No pending invitations.', palette);
                    }
                    return Column(
                      children: [
                        for (final invite in invites)
                          _InvitationTile(invite: invite, uid: uid),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                _ActivityHeading('Join requests', palette),
                StreamBuilder<List<CommunityModel>>(
                  stream: repo.streamMemberCommunities(uid),
                  builder: (context, snapshot) {
                    final manageable =
                        (snapshot.data ?? const <CommunityModel>[])
                            .where((c) => c.hasPermission(
                                  uid,
                                  CommunityPermissions.approveRequests,
                                ))
                            .toList();
                    if (manageable.isEmpty) {
                      return _ActivityHint(
                        'Join requests for communities you manage appear here.',
                        palette,
                      );
                    }
                    return Column(
                      children: [
                        for (final community in manageable)
                          _JoinRequestsTile(community: community),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }
}

class _ActivityHeading extends StatelessWidget {
  const _ActivityHeading(this.text, this.palette);

  final String text;
  final Palette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        color: palette.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _ActivityHint extends StatelessWidget {
  const _ActivityHint(this.text, this.palette);

  final String text;
  final Palette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      text,
      style: TextStyle(color: palette.textMuted, fontSize: 12.5),
    ),
  );
}

class _InvitationTile extends ConsumerStatefulWidget {
  const _InvitationTile({required this.invite, required this.uid});

  final Map<String, dynamic> invite;
  final String uid;

  @override
  ConsumerState<_InvitationTile> createState() => _InvitationTileState();
}

class _InvitationTileState extends ConsumerState<_InvitationTile> {
  bool _busy = false;
  late final Future<Map<String, dynamic>> _sender = ref
      .read(communityRepositoryProvider)
      .getUserProfile((widget.invite['fromUid'] ?? '').toString());

  Future<void> _respond(bool accept) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(communityRepositoryProvider)
          .respondToInvitation(
            invitationId: (widget.invite['id'] ?? '').toString(),
            userUid: widget.uid,
            accept: accept,
          );
      if (accept) {
        messenger.showSnackBar(
          const SnackBar(content: Text('You joined the community')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final communityName = (widget.invite['communityName'] ?? 'a community')
        .toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: palette.border),
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _sender,
        builder: (context, snapshot) {
          final profile = snapshot.data ?? const <String, dynamic>{};
          final name =
              (profile['displayName'] ?? profile['username'] ?? 'Someone')
                  .toString();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                communityName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Invited by $name',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => _respond(false),
                    child: Text(
                      'Decline',
                      style: TextStyle(color: palette.negative),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : () => _respond(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.brand,
                      foregroundColor: palette.onBrand,
                    ),
                    child: const Text('Accept'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _JoinRequestsTile extends ConsumerWidget {
  const _JoinRequestsTile({required this.community});

  final CommunityModel community;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ref
          .watch(communityRepositoryProvider)
          .streamJoinRequests(community.id),
      builder: (context, snapshot) {
        final count = snapshot.data?.length ?? 0;
        if (count == 0) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 11),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () =>
                context.push('/communities/join-requests', extra: community),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.person_add_alt_rounded, color: palette.brand),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          community.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '$count pending ${count == 1 ? 'request' : 'requests'}',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: palette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Add / edit a custom community role: name, colour, permissions and the
/// members it is assigned to. Persists through [CommunityRepository].
class _CommunityRoleEditorDialog extends ConsumerStatefulWidget {
  const _CommunityRoleEditorDialog({required this.community, this.existing});

  final CommunityModel community;
  final CommunityRole? existing;

  @override
  ConsumerState<_CommunityRoleEditorDialog> createState() =>
      _CommunityRoleEditorDialogState();
}

class _CommunityRoleEditorDialogState
    extends ConsumerState<_CommunityRoleEditorDialog> {
  static const _swatches = <int>[
    0xFF6425ED,
    0xFF00BCD4,
    0xFF4CAF50,
    0xFFFF5722,
    0xFF9C27B0,
    0xFFE91E63,
    0xFF2196F3,
    0xFFFFC107,
  ];

  late final TextEditingController _name;
  late final Set<String> _permissions;
  late final Set<String> _members;
  late int _color;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final role = widget.existing;
    _name = TextEditingController(text: role?.name ?? '');
    _permissions = <String>{...?role?.permissions};
    _members = <String>{...?role?.memberUids};
    _color = role?.color ?? _swatches.first;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give the role a name.')),
      );
      return;
    }
    setState(() => _saving = true);
    final id = widget.existing?.id ??
        'role_${DateTime.now().microsecondsSinceEpoch}';
    final role = CommunityRole(
      id: id,
      name: name,
      permissions: _permissions.toList(),
      memberUids: _members.toList(),
      color: _color,
    );
    try {
      final repo = ref.read(communityRepositoryProvider);
      final actor = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
      if (widget.existing == null) {
        await repo.addCustomRole(
          communityId: widget.community.id,
          role: role,
          actorUid: actor,
        );
      } else {
        await repo.updateCustomRole(
          communityId: widget.community.id,
          role: role,
          actorUid: actor,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save role: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'New custom role' : 'Edit role',
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Role name',
                  hintText: 'e.g. Media Moderator',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Colour',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final swatch in _swatches)
                    InkWell(
                      onTap: () => setState(() => _color = swatch),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Color(swatch),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color == swatch
                                ? palette.textPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: _color == swatch
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Permissions',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              for (final entry in CommunityPermissions.catalog)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: palette.brand,
                  value: _permissions.contains(entry.$1),
                  title: Text(entry.$2, style: const TextStyle(fontSize: 13)),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _permissions.add(entry.$1);
                    } else {
                      _permissions.remove(entry.$1);
                    }
                  }),
                ),
              const SizedBox(height: 8),
              Text(
                'Assign members',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 180,
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: ref
                      .read(communityRepositoryProvider)
                      .streamMembers(widget.community.id),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }
                    final roster = snapshot.data!;
                    if (roster.isEmpty) {
                      return Center(
                        child: Text(
                          'No members yet.',
                          style: TextStyle(color: palette.textMuted),
                        ),
                      );
                    }
                    return ListView(
                      children: [
                        for (final m in roster)
                          _buildMemberRow(m, palette),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: palette.brand,
            foregroundColor: palette.onBrand,
          ),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildMemberRow(Map<String, dynamic> member, dynamic palette) {
    final uid = member['uid']?.toString() ?? '';
    if (uid.isEmpty) return const SizedBox.shrink();
    final name = (member['displayName'] ??
            member['name'] ??
            member['username'] ??
            uid)
        .toString();
    final isOwner = uid == widget.community.ownerUid;
    final selected = _members.contains(uid);
    return CheckboxListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: palette.brand as Color,
      enabled: !isOwner,
      value: selected,
      title: Text(
        isOwner ? '$name (Owner)' : name,
        style: const TextStyle(fontSize: 13),
      ),
      onChanged: isOwner
          ? null
          : (v) => setState(() {
                if (v == true) {
                  _members.add(uid);
                } else {
                  _members.remove(uid);
                }
              }),
    );
  }
}
