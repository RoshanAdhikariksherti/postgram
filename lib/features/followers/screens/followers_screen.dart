import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Followers/Following Screen - Shows users who follow or are followed by the target user
class FollowersScreen extends ConsumerStatefulWidget {
  final String uid;
  final bool showFollowers;

  const FollowersScreen({
    super.key,
    required this.uid,
    this.showFollowers = true,
  });

  @override
  ConsumerState<FollowersScreen> createState() => _FollowersScreenState();
}

class _FollowersScreenState extends ConsumerState<FollowersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<UserProfile> _filteredUsers(List<UserProfile> users) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return users;
    return users.where((u) {
      return u.displayNameOrUsername.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _refresh() async {
    if (widget.showFollowers) {
      ref.invalidate(profileFollowersProvider(widget.uid));
    } else {
      ref.invalidate(profileFollowingProvider(widget.uid));
    }
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final isOwnProfile = currentUser != null && currentUser.uid == widget.uid;
    final listAsync = widget.showFollowers
        ? ref.watch(profileFollowersProvider(widget.uid))
        : ref.watch(profileFollowingProvider(widget.uid));
    final allUsers = listAsync.valueOrNull ?? const <UserProfile>[];
    final filtered = _filteredUsers(allUsers);

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitleWithLogo(
          child: Text(
            widget.showFollowers ? 'Followers' : 'Following',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          if (isOwnProfile && widget.showFollowers)
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              tooltip: 'Follow requests',
              onPressed: () => context.push('/follow-requests'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (allUsers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.space4,
                DesignTokens.space2,
                DesignTokens.space4,
                DesignTokens.space1,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.showFollowers ? 'followers' : 'following'}...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
                  ),
                  isDense: true,
                ),
              ),
            ),
          Expanded(
            child: listAsync.isLoading && allUsers.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : allUsers.isEmpty
                    ? _buildEmptyState()
                    : filtered.isEmpty
                        ? Center(
                            child: Text(
                              'No matching accounts',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : _buildUserList(isOwnProfile, filtered),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(DesignTokens.space6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 80),
                Icon(
                  widget.showFollowers
                      ? Icons.people_outline_rounded
                      : Icons.person_search_outlined,
                  size: 64,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(height: DesignTokens.space4),
                Text(
                  widget.showFollowers
                      ? 'No followers yet'
                      : 'Not following anyone',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: DesignTokens.space2),
                Text(
                  widget.showFollowers
                      ? 'When people follow you, they\'ll appear here'
                      : 'People you follow will appear here',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserList(bool isOwnProfile, List<UserProfile> users) {
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
        itemCount: users.length,
        separatorBuilder: (context, index) => Divider(
          height: DesignTokens.hairline,
          thickness: DesignTokens.hairline,
          color: Theme.of(context).colorScheme.outlineVariant,
          indent: DesignTokens.space6 + 6,
        ),
        itemBuilder: (context, index) {
          final user = users[index];
          return _FollowerItem(
            user: user,
            isOwnProfile: isOwnProfile,
            showFollowButton: !isOwnProfile && widget.showFollowers,
            currentUserId: currentUser?.uid,
            onFollowToggle: (follow) async {
              if (currentUser == null) return;
              try {
                final repository = ref.read(followRepositoryProvider);
                if (follow) {
                  await repository.followUser(
                    currentUid: currentUser.uid,
                    targetUid: user.uid,
                    isTargetPrivate: user.isPrivate,
                  );
                } else {
                  await repository.unfollowUser(
                    currentUid: currentUser.uid,
                    targetUid: user.uid,
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Action failed: $e')),
                  );
                }
              }
            },
            onRemove: isOwnProfile && widget.showFollowers
                ? (uid) async {
                    try {
                      final repository = ref.read(followRepositoryProvider);
                      await repository.removeFollower(
                        currentUid: currentUser!.uid,
                        followerUid: uid,
                      );
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to remove: $e')),
                        );
                      }
                    }
                  }
                : null,
          );
        },
      ),
    );
  }
}

/// Individual follower/following list item
class _FollowerItem extends ConsumerWidget {
  final UserProfile user;
  final bool isOwnProfile;
  final bool showFollowButton;
  final String? currentUserId;
  final Future<void> Function(bool follow)? onFollowToggle;
  final Future<void> Function(String uid)? onRemove;

  const _FollowerItem({
    required this.user,
    required this.isOwnProfile,
    this.showFollowButton = false,
    this.currentUserId,
    this.onFollowToggle,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isCurrentUser = currentUserId == user.uid;

    return StreamBuilder<bool>(
      stream: currentUserId != null
          ? ref
              .watch(followRepositoryProvider)
              .isFollowingStream(currentUserId!, user.uid)
          : Stream.value(false),
      builder: (context, snapshot) {
        final isFollowing = snapshot.data ?? false;

        return InkWell(
          onTap: () => context.push('/profile/${user.uid}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space4,
              vertical: DesignTokens.space2,
            ),
            child: Row(
              children: [
                AvatarWidget(
                  photoUrl: user.photoUrl,
                  name: user.displayNameOrUsername,
                  radius: 24,
                  onTap: () => context.push('/profile/${user.uid}'),
                ),
                const SizedBox(width: DesignTokens.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.displayNameOrUsername,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (user.isVerified) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.verified_rounded,
                              color: cs.primary,
                              size: 16,
                            ),
                          ],
                        ],
                      ),
                      if (user.username.isNotEmpty)
                        Text(
                          '@${user.username}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (user.bio != null && user.bio!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          user.bio!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isCurrentUser)
                  _buildActionButton(
                    context,
                    isFollowing,
                    isOwnProfile,
                    showFollowButton,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    bool isFollowing,
    bool isOwnProfile,
    bool showFollowButton,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (isOwnProfile && onRemove != null) {
      return IconButton(
        icon: Icon(Icons.more_vert_rounded, color: cs.onSurfaceVariant),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (context) => SafeArea(
              child: Wrap(
                children: [
                  ListTile(
                    leading: Icon(Icons.person_remove_rounded, color: cs.error),
                    title: const Text('Remove'),
                    textColor: cs.error,
                    onTap: () {
                      Navigator.pop(context);
                      onRemove!(user.uid);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.cancel_rounded),
                    title: const Text('Cancel'),
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    if (showFollowButton && onFollowToggle != null) {
      return FilledButton(
        onPressed: () => onFollowToggle!(!isFollowing),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
          backgroundColor: isFollowing
              ? cs.surfaceContainerHighest
              : cs.primary,
          foregroundColor: isFollowing ? cs.onSurface : Colors.white,
        ),
        child: Text(
          isFollowing ? 'Following' : 'Follow',
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: isFollowing ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
