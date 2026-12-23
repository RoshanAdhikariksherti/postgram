import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/groups/screens/group_members_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/groups/providers/group_discovery_provider.dart';
import 'package:postgram/features/groups/repositories/group_repository.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/group_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:intl/intl.dart';

/// Whether the current user already has a pending join request for [groupId].
final _groupJoinRequestedProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, groupId) async {
      final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
      if (uid == null) return false;
      return ref.watch(groupRepositoryProvider).hasPendingJoinRequest(groupId, uid);
    });

class GroupDetailScreen extends ConsumerWidget {
  final String groupId;
  const GroupDetailScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final groupStream = ref.watch(groupRepositoryProvider).streamGroup(groupId);
    final requested =
        ref.watch(_groupJoinRequestedProvider(groupId)).valueOrNull ?? false;

    return StreamBuilder<GroupModel?>(
      stream: groupStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(
              title: const AppBarTitleWithLogo(child: Text('Group')),
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
          return Scaffold(
            appBar: AppBar(
              title: const AppBarTitleWithLogo(child: Text('Group')),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(DesignTokens.space6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.group_off_outlined,
                      size: 56,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(height: DesignTokens.space4),
                    Text('Group not found', style: theme.textTheme.titleLarge),
                    const SizedBox(height: DesignTokens.space2),
                    Text(
                      'This group may have been deleted or you don\'t have access.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: DesignTokens.space5),
                    FilledButton(
                      onPressed: () => context.go('/groups'),
                      child: const Text('Back to Groups'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final group = snapshot.data!;
        final isMember =
            currentUser != null && group.memberUids.contains(currentUser.uid);
        final isAdmin =
            currentUser != null && group.adminUids.contains(currentUser.uid);
        final isOwner =
            currentUser != null && group.ownerUid == currentUser.uid;
        // Members may post only when the group allows it (admins always can).
        final canPost =
            isAdmin || isOwner || ((group.permissions['sendMessages'] as bool?) ?? true);

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            floatingActionButton: (isMember && canPost)
                ? FloatingActionButton.extended(
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => _GroupComposerDialog(groupId: group.id),
                    ),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Post'),
                  )
                : null,
            body: CustomScrollView(
              slivers: [
                // ==================== APP BAR + COVER ====================
                SliverAppBar(
                  expandedHeight: 240,
                  pinned: true,
                  stretch: true,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go('/groups'),
                  ),
                  actions: [
                    if (isAdmin || isOwner)
                      IconButton(
                        icon: const Icon(Icons.settings_outlined),
                        tooltip: 'Group Settings',
                        onPressed: () =>
                            context.push('/groups/$groupId/settings'),
                      ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Cover photo (group photo as cover)
                        if ((group.photoUrl ?? '').isNotEmpty)
                          Image.network(group.photoUrl!, fit: BoxFit.cover)
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cs.primary,
                                  cs.primary.withValues(alpha: 0.7),
                                ],
                              ),
                            ),
                            child: Icon(
                              Icons.groups_rounded,
                              size: 100,
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                        // Gradient overlay
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.7),
                              ],
                            ),
                          ),
                        ),
                        // Group info overlay
                        Positioned(
                          left: DesignTokens.space4,
                          right: DesignTokens.space4,
                          bottom: DesignTokens.space4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                group.name,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.people_rounded,
                                    size: 16,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${group.memberUids.length} ${group.memberUids.length == 1 ? 'member' : 'members'}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ==================== ACTION BUTTONS ====================
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(DesignTokens.space4),
                    child: Row(
                      children: [
                        Expanded(
                          child: isMember
                              ? OutlinedButton.icon(
                                  onPressed: () =>
                                      _showLeaveDialog(context, ref, group),
                                  icon: const Icon(Icons.exit_to_app_rounded),
                                  label: const Text('Leave Group'),
                                )
                              : group.isOpenJoin
                              ? FilledButton.icon(
                                  onPressed: () =>
                                      _joinGroup(context, ref, group),
                                  icon: const Icon(Icons.group_add_rounded),
                                  label: const Text('Join Group'),
                                )
                              : group.allowsJoinRequest
                              ? (requested
                                    ? OutlinedButton.icon(
                                        onPressed: null,
                                        icon: const Icon(
                                            Icons.hourglass_empty_rounded),
                                        label: const Text('Requested'),
                                      )
                                    : FilledButton.icon(
                                        onPressed: () => _requestToJoin(
                                            context, ref, group),
                                        icon: const Icon(
                                            Icons.how_to_reg_rounded),
                                        label: const Text('Request to join'),
                                      ))
                              : OutlinedButton.icon(
                                  onPressed: null,
                                  icon: const Icon(Icons.lock_outline_rounded),
                                  label: const Text('Invite only'),
                                ),
                        ),
                        const SizedBox(width: DesignTokens.space3),
                        if (isMember) ...[
                          IconButton.filledTonal(
                            icon: const Icon(Icons.person_add_rounded),
                            tooltip: 'Invite Members',
                            onPressed: () => context.push(
                                '/groups/${group.id}/invite-members'),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.photo_library_rounded),
                            tooltip: 'Group Media',
                            onPressed: () =>
                                context.push('/groups/${group.id}/media'),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.push_pin_rounded),
                            tooltip: 'Pinned Messages',
                            onPressed: () =>
                                context.push('/groups/${group.id}/pinned'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // ==================== TAB BAR ====================
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _SliverTabBarDelegate(
                    TabBar(
                      labelColor: cs.primary,
                      unselectedLabelColor: cs.onSurfaceVariant,
                      indicatorColor: cs.primary,
                      indicatorWeight: 3,
                      tabs: const [
                        Tab(text: 'Feed'),
                        Tab(text: 'About'),
                        Tab(text: 'Members'),
                      ],
                    ),
                  ),
                ),

                // ==================== TABBED CONTENT ====================
                SliverFillRemaining(
                  child: TabBarView(
                    children: [
                      // FEED TAB
                      _buildFeedTab(context, ref, group, isMember),
                      // ABOUT TAB
                      _buildAboutTab(context, theme, group),
                      // MEMBERS TAB
                      _buildMembersTab(context, ref, theme, group, isAdmin),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _joinGroup(BuildContext context, WidgetRef ref, GroupModel group) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final repo = ref.read(groupRepositoryProvider);
    await repo.addMember(
      groupId: group.id,
      userUid: currentUser.uid,
      currentUid: currentUser.uid,
    );
  }

  void _requestToJoin(
    BuildContext context,
    WidgetRef ref,
    GroupModel group,
  ) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;
    final name = currentUser.displayName?.trim().isNotEmpty == true
        ? currentUser.displayName!
        : (currentUser.email?.split('@').first ?? 'Member');
    try {
      await ref.read(groupRepositoryProvider).requestToJoin(
        groupId: group.id,
        groupName: group.name,
        requesterUid: currentUser.uid,
        requesterName: name,
      );
      ref.invalidate(_groupJoinRequestedProvider(group.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request sent. An admin will review it.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send request. Please try again.')),
        );
      }
    }
  }

  void _showLeaveDialog(BuildContext context, WidgetRef ref, GroupModel group) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Group'),
        content: Text('Are you sure you want to leave ${group.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final currentUser = ref.read(authRepositoryProvider).currentUser;
              if (currentUser != null) {
                await ref
                    .read(groupRepositoryProvider)
                    .leaveGroup(groupId: group.id, userUid: currentUser.uid);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('You left ${group.name}')),
                  );
                }
              }
            },
            child: const Text('Leave'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedTab(
    BuildContext context,
    WidgetRef ref,
    GroupModel group,
    bool isMember,
  ) {
    final theme = Theme.of(context);
    if (!isMember) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 56,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: DesignTokens.space4),
              Text('Join to see posts', style: theme.textTheme.titleLarge),
              const SizedBox(height: DesignTokens.space2),
              Text(
                'Join this group to view and interact with posts.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Real group feed.
    final postsAsync = ref.watch(groupPostsProvider(group.id));
    return postsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space6),
          child: Text(
            'Could not load posts.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ),
      data: (posts) {
        if (posts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.forum_outlined,
                    size: 56,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  Text('No posts yet', style: theme.textTheme.titleLarge),
                  const SizedBox(height: DesignTokens.space2),
                  Text(
                    'Be the first to share something in this group!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(DesignTokens.space4),
          itemCount: posts.length,
          separatorBuilder: (_, __) =>
              const SizedBox(height: DesignTokens.space3),
          itemBuilder: (context, index) => _GroupPostCard(post: posts[index]),
        );
      },
    );
  }

  Widget _buildAboutTab(
    BuildContext context,
    ThemeData theme,
    GroupModel group,
  ) {
    final cs = theme.colorScheme;
    final dateStr = DateFormat('MMMM d, yyyy').format(group.createdAt);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(DesignTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Description
          if ((group.description ?? '').isNotEmpty) ...[
            Text(
              'About',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: DesignTokens.space2),
            Text(group.description!, style: theme.textTheme.bodyMedium),
            const SizedBox(height: DesignTokens.space5),
          ],

          // Stats
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space4),
              child: Column(
                children: [
                  _infoRow(
                    context,
                    Icons.people_rounded,
                    'Members',
                    '${group.memberUids.length}',
                  ),
                  const Divider(),
                  _infoRow(
                    context,
                    Icons.admin_panel_settings_rounded,
                    'Admins',
                    '${group.adminUids.length}',
                  ),
                  const Divider(),
                  _infoRow(
                    context,
                    Icons.calendar_today_rounded,
                    'Created',
                    dateStr,
                  ),
                  const Divider(),
                  _infoRow(
                    context,
                    Icons.public_rounded,
                    'Visibility',
                    'Public',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: DesignTokens.space4),

          // Invite Link
          if ((group.inviteLink ?? '').isNotEmpty) ...[
            Text(
              'Invite Link',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: DesignTokens.space2),
            Card(
              child: ListTile(
                leading: Icon(Icons.link_rounded, color: cs.primary),
                title: Text(
                  group.inviteLink!,
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.primary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_rounded),
                  tooltip: 'Copy',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: group.inviteLink!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Invite link copied')),
                    );
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMembersTab(
    BuildContext context,
    WidgetRef ref,
    ThemeData theme,
    GroupModel group,
    bool isAdmin,
  ) {
    final cs = theme.colorScheme;

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${group.memberUids.length} Members',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isAdmin)
                TextButton.icon(
                  onPressed: () =>
                      context.push('/groups/${group.id}/administrators'),
                  icon: const Icon(Icons.manage_accounts_rounded, size: 18),
                  label: const Text('Manage'),
                ),
            ],
          ),
        ),

        // Quick actions (admin only)
        if (isAdmin) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context
                        .push('/groups/${group.id}/invite-members'),
                    icon: const Icon(Icons.person_add_rounded, size: 18),
                    label: const Text('Invite'),
                  ),
                ),
                const SizedBox(width: DesignTokens.space3),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/groups/${group.id}/members'),
                    icon: const Icon(Icons.people_rounded, size: 18),
                    label: const Text('All Members'),
                  ),
                ),
              ],
            ),
          ),
          if (group.allowsJoinRequest) ...[
            const SizedBox(height: DesignTokens.space2),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space4,
              ),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/groups/${group.id}/join-requests'),
                  icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                  label: const Text('Join Requests'),
                ),
              ),
            ),
          ],
          const SizedBox(height: DesignTokens.space3),
        ],

        // Member list preview (first 10) with real user profiles
        Expanded(
          child: ref.watch(groupMembersProvider(group.id)).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(groupMembersProvider(group.id)),
                child: const Text('Could not load members. Tap to retry.'),
              ),
            ),
            data: (members) {
              final displayMembers = members.take(10).toList();
              return ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space4,
                ),
                itemCount: displayMembers.length + 1,
                itemBuilder: (context, index) {
                  if (index == displayMembers.length) {
                    return Padding(
                      padding: const EdgeInsets.all(DesignTokens.space3),
                      child: Center(
                        child: TextButton(
                          onPressed: () =>
                              context.push('/groups/${group.id}/members'),
                          child: Text('View all ${members.length} members'),
                        ),
                      ),
                    );
                  }

                  final m = displayMembers[index];
                  final isOwner = m.role == GroupMemberRole.owner;
                  final isAdminUser = m.role == GroupMemberRole.admin;
                  final photoUrl = m.profile?.photoUrl;
                  final username = m.profile?.username ?? '';

                  return ListTile(
                    onTap: () => context.push('/profile/${m.uid}'),
                    leading: CircleAvatar(
                      backgroundColor: cs.primary.withValues(alpha: 0.1),
                      backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                          ? NetworkImage(photoUrl)
                          : null,
                      child: (photoUrl == null || photoUrl.isEmpty)
                          ? Text(
                              m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    title: Text(
                      m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: username.isNotEmpty
                        ? Text('@$username', maxLines: 1, overflow: TextOverflow.ellipsis)
                        : null,
                    trailing: isOwner
                        ? Chip(
                            label: const Text('Owner'),
                            backgroundColor: cs.primary.withValues(alpha: 0.1),
                            labelStyle: TextStyle(
                              color: cs.primary,
                              fontSize: 11,
                            ),
                          )
                        : isAdminUser
                        ? Chip(
                            label: const Text('Admin'),
                            backgroundColor: cs.tertiary.withValues(alpha: 0.1),
                            labelStyle: TextStyle(
                              color: cs.tertiary,
                              fontSize: 11,
                            ),
                          )
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _SliverTabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) => false;
}

class _GroupPostCard extends StatelessWidget {
  final PostModel post;
  const _GroupPostCard({required this.post});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author row
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: cs.primary.withValues(alpha: 0.15),
                  backgroundImage: (post.authorPhotoUrl ?? '').isNotEmpty
                      ? NetworkImage(post.authorPhotoUrl!)
                      : null,
                  child: (post.authorPhotoUrl ?? '').isEmpty
                      ? Icon(Icons.person_rounded, size: 18, color: cs.primary)
                      : null,
                ),
                const SizedBox(width: DesignTokens.space2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.displayNameOrUsername,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DesignTokens.space2),
            // Content
            if (post.content.isNotEmpty)
              Text(post.content, style: theme.textTheme.bodyMedium),
            // Media preview (single image)
            if (post.mediaUrls.isNotEmpty) ...[
              const SizedBox(height: DesignTokens.space2),
              ClipRRect(
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                child: Image.network(
                  post.mediaUrls.first,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ],
            const SizedBox(height: DesignTokens.space2),
            // Engagement
            Row(
              children: [
                Icon(
                  Icons.favorite_outline_rounded,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.likesCount}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: DesignTokens.space4),
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.commentsCount}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: DesignTokens.space4),
                Icon(
                  Icons.repeat_rounded,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.repostsCount}',
                  style: theme.textTheme.bodySmall?.copyWith(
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

class _GroupComposerDialog extends ConsumerStatefulWidget {
  final String groupId;
  const _GroupComposerDialog({required this.groupId});

  @override
  ConsumerState<_GroupComposerDialog> createState() =>
      _GroupComposerDialogState();
}

class _GroupComposerDialogState extends ConsumerState<_GroupComposerDialog> {
  final _controller = TextEditingController();
  bool _posting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    setState(() => _posting = true);
    try {
      await ref
          .read(postRepositoryProvider)
          .createPost(
            authorUid: user.uid,
            authorUsername: user.email?.split('@').first ?? 'member',
            authorDisplayName: user.displayName ?? 'Member',
            authorPhotoUrl: user.photoURL,
            content: text,
            groupId: widget.groupId,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _posting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not publish post. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Post to group'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 5,
        decoration: const InputDecoration(
          hintText: "What's on your mind?",
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _posting ? null : _post,
          child: _posting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Post'),
        ),
      ],
    );
  }
}
