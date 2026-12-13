import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/communities/repositories/community_repository.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/community_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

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
                  IconButton(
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
    final controller = TextEditingController();
    final mediaController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final posted = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(isAnnouncement ? 'New Announcement' : 'New Community Post'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Share something with the community...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: mediaController,
              decoration: const InputDecoration(
                hintText: 'Optional image URL',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Post'),
          ),
        ],
      ),
    );
    if (posted != true) return;

    try {
      await ref
          .read(communityRepositoryProvider)
          .createCommunityPost(
            communityId: community.id,
            authorUid: uid,
            text: controller.text,
            mediaUrl: mediaController.text.trim().isEmpty
                ? null
                : mediaController.text.trim(),
            isAnnouncement: isAnnouncement,
          );
      messenger.showSnackBar(
        const SnackBar(content: Text('Published to community')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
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
            if (isMember && (!announcementsOnly || isModerator))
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
