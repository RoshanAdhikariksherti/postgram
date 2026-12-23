import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Effective permission keys the current user holds in a community. Single
/// source of truth for gating post actions (owner / moderator / custom roles).
final communityPermissionsProvider =
    FutureProvider.autoDispose.family<Set<String>, String>((ref, communityId) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
  if (uid.isEmpty) return const <String>{};
  return ref.watch(communityRepositoryProvider).getEffectivePermissions(communityId, uid);
});

/// Community detail matching UIUX `x (58).png` and `x (59).png`:
/// banner, join button, tabs (Posts / Popular / Media / Announcements),
/// community info and related communities.
class CommunityDetailScreen extends ConsumerStatefulWidget {
  const CommunityDetailScreen({super.key, required this.communityId});

  final String communityId;

  @override
  ConsumerState<CommunityDetailScreen> createState() =>
      _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends ConsumerState<CommunityDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(communityRepositoryProvider);
    return StreamBuilder<CommunityModel?>(
      stream: repository.streamCommunity(widget.communityId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            body: const Center(child: Text('Community could not be loaded.')),
          );
        }
        if (!snapshot.hasData &&
            snapshot.connectionState != ConnectionState.active) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final community = snapshot.data;

        if (community == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.diversity_3_outlined,
                      size: 48,
                      color: context.palette.brand,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Community unavailable',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'It may have been removed or you may not have access.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Go back'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final isMember = community.memberUids.contains(_currentUid());
        final uidNow = _currentUid();
        final canManageMembers = community.hasPermission(
          uidNow,
          CommunityPermissions.manageMembers,
        );
        final canManageAnything = canManageMembers ||
            community.hasPermission(
              uidNow,
              CommunityPermissions.manageSettings,
            ) ||
            community.hasPermission(
              uidNow,
              CommunityPermissions.approveRequests,
            );
        return Scaffold(
          backgroundColor: context.palette.background,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 190,
                pinned: true,
                backgroundColor: context.palette.brandContainer,
                leading: IconButton(
                  onPressed: () => context.pop(),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: context.palette.onMedia,
                  ),
                ),
                actions: [
                  if (canManageMembers)
                    IconButton(
                      tooltip: 'Add members',
                      onPressed: () => context.push(
                        '/communities/${Uri.encodeComponent(community.id)}/add-members',
                        extra: community,
                      ),
                      icon: Icon(
                        Icons.person_add_alt_1_outlined,
                        color: context.palette.onMedia,
                      ),
                    ),
                  if (canManageAnything)
                    IconButton(
                      tooltip: 'Community settings',
                      onPressed: () => context.push(
                        '/communities/${Uri.encodeComponent(community.id)}/settings',
                        extra: community,
                      ),
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        color: context.palette.onMedia,
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((community.bannerUrl ?? '').isNotEmpty)
                        Image.network(community.bannerUrl!, fit: BoxFit.cover)
                      else
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                context.palette.brandContainer,
                                context.palette.brand,
                              ],
                            ),
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, context.palette.scrim],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  community.name,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: context.palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  community.topics.isEmpty
                                      ? (community.isPrivate
                                            ? 'Private community'
                                            : 'Public community')
                                      : community.topics.take(3).join(' · '),
                                  style: TextStyle(
                                    color: context.palette.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isMember)
                            _membershipButton(
                              community,
                              isMember: true,
                              isPending: false,
                            )
                          else
                            StreamBuilder<bool>(
                              stream: repository.streamJoinRequest(
                                community.id,
                                _currentUid(),
                              ),
                              builder: (context, requestSnapshot) =>
                                  _membershipButton(
                                    community,
                                    isMember: false,
                                    isPending: requestSnapshot.data == true,
                                  ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        community.description,
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _infoRow(
                        Icons.people_alt_outlined,
                        '${community.memberUids.length} members',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(community.id)}/members',
                          extra: community,
                        ),
                      ),
                      _infoRow(
                        Icons.public_rounded,
                        community.isPrivate
                            ? 'Private Community'
                            : 'Public Community',
                      ),
                      _infoRow(
                        Icons.tag_rounded,
                        community.topics.isEmpty
                            ? 'General'
                            : community.topics.join(' · '),
                      ),
                      _infoRow(
                        Icons.push_pin_outlined,
                        'Pinned messages',
                        onTap: () => context.push(
                          '/communities/${Uri.encodeComponent(community.id)}/pinned-messages',
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 40,
                        child: TabBar(
                          controller: _tabs,
                          labelColor: context.palette.brand,
                          unselectedLabelColor: context.palette.textSecondary,
                          indicatorColor: context.palette.brand,
                          tabs: const [
                            Tab(text: 'Posts'),
                            Tab(text: 'Popular'),
                            Tab(text: 'Media'),
                            Tab(text: 'Announcements'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverFillRemaining(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _feedTab(community, isMember: isMember, popular: false),
                    _feedTab(community, isMember: isMember, popular: true),
                    _mediaTab(community, isMember: isMember),
                    _announcementTab(community, isMember: isMember),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _currentUid() =>
      ref.read(authRepositoryProvider).currentUser?.uid ?? '';

  Widget _membershipButton(
    CommunityModel community, {
    required bool isMember,
    required bool isPending,
  }) => ElevatedButton.icon(
    onPressed: () =>
        _toggleJoin(community, isMember: isMember, isPending: isPending),
    style: ElevatedButton.styleFrom(
      backgroundColor: isMember || isPending
          ? context.palette.brandSoft
          : context.palette.brand,
      foregroundColor: isMember || isPending
          ? context.palette.brand
          : context.palette.onBrand,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Icon(
      isMember
          ? Icons.check_rounded
          : isPending
          ? Icons.hourglass_top_rounded
          : Icons.add_rounded,
      size: 18,
    ),
    label: Text(
      isMember
          ? 'Joined'
          : isPending
          ? 'Requested'
          : 'Join Community',
    ),
  );

  Future<void> _toggleJoin(
    CommunityModel community, {
    required bool isMember,
    required bool isPending,
  }) async {
    final repository = ref.read(communityRepositoryProvider);
    final uid = _currentUid();
    if (uid.isEmpty) {
      context.go('/login');
      return;
    }
    try {
      if (isPending) {
        await repository.cancelJoinRequest(community.id, uid);
      } else if (isMember) {
        if (community.ownerUid == uid) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Transfer ownership before leaving this community.',
                ),
              ),
            );
          }
          return;
        }
        final confirmed =
            await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Leave community?'),
                content: Text('You will leave ${community.name}.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Stay'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Leave'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!confirmed) return;
        await repository.leaveCommunity(
          communityId: community.id,
          userUid: uid,
        );
      } else {
        final requiresApproval = await repository.joinCommunity(
          communityId: community.id,
          userUid: uid,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                requiresApproval
                    ? 'Join request sent for approval.'
                    : 'You joined the community.',
              ),
            ),
          );
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update membership: $error')),
        );
      }
    }
  }

  Widget _infoRow(IconData icon, String text, {VoidCallback? onTap}) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: context.palette.brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: context.palette.textSecondary,
            ),
        ],
      ),
    ),
  );

  Widget _lockedCommunityView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 42,
            color: context.palette.brand,
          ),
          const SizedBox(height: 10),
          const Text(
            'Private community',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Join this community to view posts, media, and announcements.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _showCreatePostDialog(
    CommunityModel community, {
    bool isAnnouncement = false,
  }) async {
    final uid = _currentUid();
    if (uid.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final requiresApproval = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => _CommunityComposerDialog(
        community: community,
        uid: uid,
        isAnnouncement: isAnnouncement,
      ),
    );
    if (requiresApproval == null) return; // cancelled / failed (dialog snacked)
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          requiresApproval
              ? 'Submitted for moderator approval'
              : 'Published to community',
        ),
      ),
    );
  }

  Widget _buildPostsStream(
    CommunityModel community, {
    required bool isMember,
    bool popular = false,
    bool mediaOnly = false,
    bool announcementsOnly = false,
  }) {
    if (community.isPrivate && !isMember) {
      return _lockedCommunityView();
    }
    final uid = _currentUid();
    final isModerator =
        community.ownerUid == uid || community.moderatorUids.contains(uid);
    final perms =
        ref.watch(communityPermissionsProvider(community.id)).valueOrNull ??
            const <String>{};
    final canPin = isModerator || perms.contains(CommunityPermissions.pinPosts);
    final canDeleteOthers = isModerator ||
        perms.contains(CommunityPermissions.deletePosts);
    final canAnnounce = isModerator ||
        perms.contains(CommunityPermissions.postAnnouncements);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ref
          .read(communityRepositoryProvider)
          .streamCommunityPosts(
            community.id,
            popular: popular,
            mediaOnly: mediaOnly,
            announcementsOnly: announcementsOnly,
          ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final posts = snapshot.data ?? const <Map<String, dynamic>>[];
        return Column(
          children: [
            if (isMember && (!announcementsOnly || canAnnounce))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showCreatePostDialog(
                      community,
                      isAnnouncement: announcementsOnly,
                    ),
                    icon: Icon(
                      announcementsOnly
                          ? Icons.campaign_outlined
                          : Icons.edit_outlined,
                      size: 18,
                    ),
                    label: Text(
                      announcementsOnly
                          ? 'Post Announcement'
                          : 'Share a Post in ${community.name}',
                    ),
                  ),
                ),
              ),
            Expanded(
              child: posts.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              announcementsOnly
                                  ? Icons.campaign_outlined
                                  : mediaOnly
                                  ? Icons.photo_library_outlined
                                  : Icons.forum_outlined,
                              size: 42,
                              color: context.palette.brand,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              announcementsOnly
                                  ? 'No announcements yet'
                                  : mediaOnly
                                  ? 'No community media yet'
                                  : 'No community posts yet',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: posts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final post = posts[index];
                        final likedBy = List<String>.from(
                          post['likedBy'] ?? [],
                        );
                        final isLiked = uid.isNotEmpty && likedBy.contains(uid);
                        final mediaUrl = (post['mediaUrl'] ?? '').toString();
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).dividerColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: context.palette.brand
                                        .withValues(alpha: 0.14),
                                    child: Text(
                                      ((post['authorName'] ?? 'M').toString())
                                          .characters
                                          .first
                                          .toUpperCase(),
                                      style: TextStyle(
                                        color: context.palette.brand,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (post['authorName'] ?? 'Member')
                                              .toString(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (post['isPinned'] == true) ...[
                                    Icon(
                                      Icons.push_pin_rounded,
                                      size: 16,
                                      color: context.palette.brand,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (post['isAnnouncement'] == true)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.palette.brand.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Announcement',
                                        style: TextStyle(
                                          color: context.palette.brand,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  if (canPin ||
                                      canDeleteOthers ||
                                      post['authorUid'] == uid)
                                    PopupMenuButton<String>(
                                      icon: const Icon(
                                        Icons.more_vert_rounded,
                                        size: 18,
                                      ),
                                      onSelected: (action) async {
                                        final repo = ref.read(
                                          communityRepositoryProvider,
                                        );
                                        final postId =
                                            (post['id'] ?? '').toString();
                                        if (postId.isEmpty) return;
                                        try {
                                          if (action == 'pin') {
                                            final nextPinned =
                                                post['isPinned'] != true;
                                            await repo.togglePinCommunityPost(
                                              communityId: community.id,
                                              postId: postId,
                                              isPinned: nextPinned,
                                              actorUid: uid,
                                            );
                                          } else if (action == 'delete') {
                                            await repo.deleteCommunityPost(
                                              communityId: community.id,
                                              postId: postId,
                                              actorUid: uid,
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text('Failed: $e'),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        if (canPin)
                                          PopupMenuItem(
                                            value: 'pin',
                                            child: Text(
                                              post['isPinned'] == true
                                                  ? 'Unpin post'
                                                  : 'Pin post',
                                            ),
                                          ),
                                        if (canDeleteOthers ||
                                            post['authorUid'] == uid)
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete post'),
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                              if ((post['text'] ?? '')
                                  .toString()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  (post['text'] ?? '').toString(),
                                  style: const TextStyle(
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
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  InkWell(
                                    onTap: uid.isEmpty
                                        ? null
                                        : () => ref
                                              .read(communityRepositoryProvider)
                                              .toggleCommunityPostLike(
                                                communityId: community.id,
                                                postId: post['id'].toString(),
                                                userUid: uid,
                                              ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isLiked
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          size: 18,
                                          color: isLiked
                                              ? context.palette.negative
                                              : context.palette.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${(post['likeCount'] as num?)?.toInt() ?? likedBy.length}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color:
                                                context.palette.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _feedTab(
    CommunityModel community, {
    required bool isMember,
    required bool popular,
  }) => _buildPostsStream(community, isMember: isMember, popular: popular);

  Widget _mediaTab(CommunityModel community, {required bool isMember}) =>
      _buildPostsStream(community, isMember: isMember, mediaOnly: true);

  Widget _announcementTab(CommunityModel community, {required bool isMember}) =>
      Column(
        children: [
          Expanded(
            child: _buildPostsStream(
              community,
              isMember: isMember,
              announcementsOnly: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: () => context.push(
                '/communities/${Uri.encodeComponent(community.id)}/rules',
                extra: community,
              ),
              icon: const Icon(Icons.rule_rounded, size: 16),
              label: const Text('View Community Rules'),
            ),
          ),
        ],
      );
}

/// Real community post composer: free text + an optional image picked from the
/// gallery and uploaded through [MediaStorageService] (replaces the old manual
/// "image URL" field). Returns `true`/`false` for whether moderator approval is
/// required, or `null` when cancelled/failed (it surfaces its own errors).
class _CommunityComposerDialog extends ConsumerStatefulWidget {
  const _CommunityComposerDialog({
    required this.community,
    required this.uid,
    required this.isAnnouncement,
  });

  final CommunityModel community;
  final String uid;
  final bool isAnnouncement;

  @override
  ConsumerState<_CommunityComposerDialog> createState() =>
      _CommunityComposerDialogState();
}

class _CommunityComposerDialogState
    extends ConsumerState<_CommunityComposerDialog> {
  final _textController = TextEditingController();
  File? _imageFile;
  bool _busy = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final file = File(picked.path);
    try {
      final size = await file.length();
      if (size > MediaSizeLimits.postMaxImageBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image is too large to upload.')),
        );
        return;
      }
    } catch (e) {
      debugPrint('[Communities] detail screen operation failed: $e');
      // Length check is best-effort; upload still guards size.
    }
    if (mounted) setState(() => _imageFile = file);
  }

  Future<void> _post() async {
    if (_busy) return;
    final text = _textController.text.trim();
    if (text.isEmpty && _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write something or add a photo.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      String? mediaUrl;
      if (_imageFile != null) {
        final result = await const MediaStorageService().uploadImageFile(
          _imageFile!,
          folder: 'communities/${widget.community.id}/posts',
          fileName: 'post_${DateTime.now().millisecondsSinceEpoch}.jpg',
          maxBytes: MediaSizeLimits.postMaxImageBytes,
        );
        mediaUrl = result.url;
      }
      final requiresApproval =
          await ref.read(communityRepositoryProvider).createCommunityPost(
                communityId: widget.community.id,
                authorUid: widget.uid,
                text: text,
                mediaUrl: mediaUrl,
                isAnnouncement: widget.isAnnouncement,
              );
      if (!mounted) return;
      Navigator.of(context).pop(requiresApproval);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isAnnouncement ? 'New Announcement' : 'New Community Post',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _textController,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Share something with the community...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            if (_imageFile != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      _imageFile!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: InkWell(
                      onTap: _busy ? null : () => setState(() => _imageFile = null),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickImage,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Add photo'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _post,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Post'),
        ),
      ],
    );
  }
}
