import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Mutual Followers Screen
/// Real data: people the resolved user follows who follow them back.
class MutualFollowersScreen extends ConsumerStatefulWidget {
  /// Target user. When empty, the signed-in user's mutuals are shown.
  final String targetUid;

  const MutualFollowersScreen({super.key, this.targetUid = ''});

  @override
  ConsumerState<MutualFollowersScreen> createState() =>
      _MutualFollowersScreenState();
}

class _MutualFollowersScreenState extends ConsumerState<MutualFollowersScreen> {
  String _uid = '';
  List<UserProfile> _mutual = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _uid = widget.targetUid.isNotEmpty
        ? widget.targetUid
        : ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    _loadMutual();
  }

  Future<void> _loadMutual() async {
    try {
      final repo = ref.read(followRepositoryProvider);
      final results = await Future.wait([
        repo.getFollowers(_uid, limit: 100),
        repo.getFollowing(_uid, limit: 100),
      ]);
      final followers = results[0];
      final following = results[1];
      final followerIds = followers.map((u) => u.uid).toSet();
      final mutual =
          following.where((u) => followerIds.contains(u.uid)).toList();
      if (mounted) {
        setState(() {
          _mutual = mutual;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileStreamProvider(_uid));
    final currentUid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
    final isOwnProfile = currentUid.isNotEmpty && currentUid == _uid;
    final name = profileAsync.value?.displayName ?? '';

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.palette.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: const Text(
            'Mutual Followers',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadMutual,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Target User Header
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: context.palette.subtle,
                    backgroundImage:
                        (profileAsync.value?.photoUrl ?? '').isNotEmpty
                            ? NetworkImage(profileAsync.value!.photoUrl!)
                            : null,
                    child: (profileAsync.value?.photoUrl ?? '').isNotEmpty
                        ? null
                        : Icon(
                            Icons.person,
                            color: context.palette.textSecondary,
                            size: 32,
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            if (profileAsync.value?.isVerified ?? false) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified,
                                color: Color(0xFF6D28D9),
                                size: 18,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Summary text
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 16,
                    color: context.palette.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: isOwnProfile
                          ? 'You have '
                          : '${name.isNotEmpty ? name : 'This account'} has ',
                    ),
                    TextSpan(
                      text: '${_mutual.length} mutual followers',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF6D28D9),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isOwnProfile
                    ? 'These people follow you and you follow them back.'
                    : 'People who follow each other with this account.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.palette.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // White Card with Followers List
              Container(
                decoration: BoxDecoration(
                  color: context.palette.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: context.palette.border),
                ),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF6D28D9),
                          ),
                        ),
                      )
                    : _mutual.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                'No mutual followers yet.',
                                style: TextStyle(
                                  color: context.palette.textSecondary,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _mutual.length > 6 ? 6 : _mutual.length,
                            separatorBuilder: (_, __) =>
                                Divider(height: 1, color: context.palette.border),
                            itemBuilder: (context, index) {
                              final user = _mutual[index];
                              return InkWell(
                                onTap: () =>
                                    context.push('/profile/${user.uid}'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: context.palette.subtle,
                                        backgroundImage:
                                            (user.photoUrl ?? '').isNotEmpty
                                                ? NetworkImage(user.photoUrl!)
                                                : null,
                                        child: (user.photoUrl ?? '').isNotEmpty
                                            ? null
                                            : Text(
                                                user.displayName.isNotEmpty
                                                    ? user.displayName[0]
                                                    : '?',
                                                style: const TextStyle(
                                                  color: Color(0xFF6D28D9),
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    user.displayName,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                                if (user.isVerified) ...[
                                                  const SizedBox(width: 4),
                                                  const Icon(
                                                    Icons.verified,
                                                    size: 14,
                                                    color: Color(0xFF6D28D9),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (currentUid.isNotEmpty &&
                                          currentUid != user.uid)
                                        _followToggle(user, currentUid),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              const SizedBox(height: 20),

              if (_mutual.length > 6)
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/profile/$_uid/following'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF6D28D9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View all ${_mutual.length} mutual followers',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right, size: 18),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _followToggle(UserProfile user, String currentUid) {
    return StreamBuilder<bool>(
      stream: ref
          .watch(followRepositoryProvider)
          .isFollowingStream(currentUid, user.uid),
      builder: (context, snap) {
        final isFollowing = snap.data ?? false;
        return OutlinedButton(
          onPressed: () async {
            try {
              final repo = ref.read(followRepositoryProvider);
              if (isFollowing) {
                await repo.unfollowUser(
                  currentUid: currentUid,
                  targetUid: user.uid,
                );
              } else {
                await repo.followUser(
                  currentUid: currentUid,
                  targetUid: user.uid,
                  isTargetPrivate: user.isPrivate,
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to update follow: $e')),
                );
              }
            }
          },
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Color(0xFF6D28D9)),
            foregroundColor: const Color(0xFF6D28D9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            minimumSize: const Size(90, 32),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isFollowing ? 'Following' : 'Follow',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                isFollowing
                    ? Icons.keyboard_arrow_down
                    : Icons.person_add_alt_1,
                size: 16,
              ),
            ],
          ),
        );
      },
    );
  }
}
