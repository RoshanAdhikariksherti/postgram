import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Followers/Following Screen - Shows users who follow or are followed by the current user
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
  final List<UserProfile> _users = [];
  bool _isLoading = true;
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    try {
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (currentUser == null) {
        setState(() => _isLoading = false);
        return;
      }

      final repository = ref.read(followRepositoryProvider);
      List<UserProfile> users;

      if (widget.showFollowers) {
        users = await repository.getFollowers(
          widget.uid,
          lastDocument: _lastDocument,
        );
      } else {
        users = await repository.getFollowing(
          widget.uid,
          lastDocument: _lastDocument,
        );
      }

      // The repository does not expose a cursor, so de-dupe by uid and stop
      // paging once a page adds nothing new (prevents repeated first pages).
      final known = _users.map((u) => u.uid).toSet();
      final fresh = users.where((u) => !known.contains(u.uid)).toList();
      setState(() {
        _users.addAll(fresh);
        _hasMore = users.length >= 20 && fresh.isNotEmpty;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load: $e')));
      }
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading || !_hasMore) return;
    await _loadUsers();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(authRepositoryProvider).currentUser;
    final isOwnProfile = currentUser != null && currentUser.uid == widget.uid;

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
      body: _users.isEmpty && _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
          ? _buildEmptyState()
          : _buildUserList(isOwnProfile),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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
    );
  }

  Widget _buildUserList(bool isOwnProfile) {
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollEndNotification &&
            notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 100) {
          _loadMore();
        }
        return false;
      },
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: DesignTokens.space2),
        itemCount: _users.length + (_hasMore ? 1 : 0),
        separatorBuilder: (context, index) => Divider(
          height: DesignTokens.hairline,
          thickness: DesignTokens.hairline,
          color: Theme.of(context).colorScheme.outlineVariant,
          indent: DesignTokens.space6 + 6,
        ),
        itemBuilder: (context, index) {
          if (index == _users.length) {
            return const Padding(
              padding: EdgeInsets.all(DesignTokens.space4),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final user = _users[index];
          return _FollowerItem(
            user: user,
            isOwnProfile: isOwnProfile,
            showFollowButton: !isOwnProfile && widget.showFollowers,
            currentUserId: currentUser?.uid,
            onFollowToggle: (follow) async {
              if (currentUser == null) return;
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
              setState(() {});
            },
            onRemove: isOwnProfile && widget.showFollowers
                ? (uid) async {
                    final repository = ref.read(followRepositoryProvider);
                    await repository.removeFollower(
                      currentUid: currentUser!.uid,
                      followerUid: uid,
                    );
                    setState(() {
                      _users.removeWhere((u) => u.uid == uid);
                    });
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

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: DesignTokens.space4),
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
                        Text(
                          user.displayNameOrUsername,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
