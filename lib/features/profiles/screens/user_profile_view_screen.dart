import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/profiles/widgets/profile_media_grid_item.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// User Profile View Screen (Denver, CO) matching a (71).png
/// Real Firestore-backed profile: live header, follow state and content tabs.
class UserProfileViewScreen extends ConsumerStatefulWidget {
  /// Target user. When empty, the signed-in user's own profile is shown.
  final String uid;

  const UserProfileViewScreen({super.key, this.uid = ''});

  @override
  ConsumerState<UserProfileViewScreen> createState() =>
      _UserProfileViewScreenState();
}

class _UserProfileViewScreenState extends ConsumerState<UserProfileViewScreen> {
  int _selectedTabIndex = 0;
  String _uid = '';

  @override
  void initState() {
    super.initState();
    _uid = widget.uid.isNotEmpty
        ? widget.uid
        : ref.read(authRepositoryProvider).currentUser?.uid ?? '';
  }

  Future<void> _showMoreSheet() async {
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    final isOwn = _uid == currentUid;
    final palette = context.palette;
    final messenger = ScaffoldMessenger.of(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.link_rounded, color: palette.textPrimary),
              title: Text(
                'Copy profile link',
                style: TextStyle(color: palette.textPrimary),
              ),
              onTap: () {
                Clipboard.setData(
                  ClipboardData(text: 'postgram://profile/$_uid'),
                );
                Navigator.of(sheetContext).pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Profile link copied')),
                );
              },
            ),
            if (!isOwn && currentUid.isNotEmpty)
              ListTile(
                leading: Icon(Icons.block_rounded, color: palette.negative),
                title: Text('Block', style: TextStyle(color: palette.negative)),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  try {
                    await ref
                        .read(followRepositoryProvider)
                        .blockUser(currentUid: currentUid, targetUid: _uid);
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('User blocked')),
                    );
                    context.pop();
                  } catch (_) {
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Could not block. Try again.'),
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileStreamProvider(_uid));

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
          child: Text(
            profileAsync.value?.displayNameOrUsername ?? '',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.palette.textPrimary,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.notifications_none_rounded,
              color: context.palette.brand,
            ),
            onPressed: () => context.push('/notifications'),
          ),
          IconButton(
            icon: Icon(Icons.more_horiz, color: context.palette.textPrimary),
            onPressed: _showMoreSheet,
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
        error: (e, _) => Center(
          child: Text(
            'Could not load profile.',
            style: TextStyle(color: context.palette.textSecondary),
          ),
        ),
        data: (profile) {
          final p = profile;
          // CustomScrollView + slivers so the tab content lays out lazily
          // inside the shared scroll viewport (a shrinkWrap list in a
          // SingleChildScrollView builds every child eagerly → scroll jank).
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(p)),
              // Keep the section tabs reachable on narrow screens.
              SliverToBoxAdapter(
                child: Container(
                  color: context.palette.surface,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _tab(0, 'Posts'),
                        _tab(1, 'Replies'),
                        _tab(2, 'Media'),
                        _tab(3, 'Followers'),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Divider(height: 1, color: context.palette.border),
              ),
              ..._buildTabContent(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(UserProfile? p) {
    final name = p?.displayNameOrUsername ?? '';
    final handle = p?.username ?? '';
    final isSelf = _uid == ref.read(authRepositoryProvider).currentUser?.uid;

    return Container(
      color: context.palette.surface,
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: (p?.photoUrl ?? '').isEmpty
                    ? null
                    : () => context.push(
                        '/avatar-lightbox',
                        extra: {
                          'userName': name,
                          'userHandle': handle,
                          'caption': p?.bio ?? '',
                          'location': p?.location ?? '',
                          'imageUrl': p?.photoUrl,
                        },
                      ),
                child: CircleAvatar(
                  radius: 40,
                  backgroundColor: context.palette.brand,
                  backgroundImage: (p?.photoUrl ?? '').isNotEmpty
                      ? NetworkImage(p!.photoUrl!)
                      : null,
                  child: (p?.photoUrl ?? '').isNotEmpty
                      ? null
                      : Icon(
                          Icons.person,
                          color: context.palette.onBrand,
                          size: 48,
                        ),
                ),
              ),
              SizedBox(width: 16),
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
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: context.palette.textPrimary,
                            ),
                          ),
                        ),
                        if (p?.isVerified ?? false) ...[
                          SizedBox(width: 6),
                          Icon(
                            Icons.verified,
                            size: 18,
                            color: context.palette.brand,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '@$handle',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.palette.textSecondary,
                      ),
                    ),
                    SizedBox(height: 4),
                    if ((p?.location ?? '').isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: context.palette.textSecondary,
                          ),
                          SizedBox(width: 3),
                          Text(
                            p!.location!,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          if ((p?.bio ?? '').isNotEmpty) ...[
            Text(
              p!.bio!,
              style: TextStyle(
                fontSize: 14.5,
                color: context.palette.textSecondary,
              ),
            ),
            SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: _stat(
                  // Live follower/following from the actual subcollections
                  // (source of truth), so this screen matches ProfileScreen and
                  // can never drift from the denormalized fields. postsCount is
                  // the server-side increment-maintained value.
                  '${ref.watch(profileFollowersCountProvider(_uid)).valueOrNull ?? (p?.followersCount ?? 0)}',
                  'Followers',
                ),
              ),
              SizedBox(width: 24),
              Expanded(
                child: _stat(
                  '${ref.watch(profileFollowingCountProvider(_uid)).valueOrNull ?? (p?.followingCount ?? 0)}',
                  'Following',
                ),
              ),
              SizedBox(width: 24),
              Expanded(child: _stat('${p?.postsCount ?? 0}', 'Posts')),
            ],
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: isSelf
                    ? _editButton()
                    : _followButton(p?.isPrivate ?? false),
              ),
              SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push(
                    '/messaging/new-chat',
                    extra: {
                      'targetUid': _uid,
                      'targetName': name,
                      'targetPhotoUrl': p?.photoUrl,
                    },
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.palette.textPrimary,
                    side: BorderSide(color: context.palette.borderStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    'Message',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _editButton() {
    return ElevatedButton(
      onPressed: () => context.push('/edit-profile'),
      style: ElevatedButton.styleFrom(
        backgroundColor: context.palette.brand,
        foregroundColor: context.palette.onBrand,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: EdgeInsets.symmetric(vertical: 12),
        elevation: 0,
      ),
      child: Text(
        'Edit Profile',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _followButton(bool isTargetPrivate) {
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    return StreamBuilder<bool>(
      stream: ref
          .watch(followRepositoryProvider)
          .isFollowingStream(currentUid, _uid),
      builder: (context, snap) {
        final isFollowing = snap.data ?? false;
        return ElevatedButton(
          onPressed: () async {
            final repo = ref.read(followRepositoryProvider);
            if (isFollowing) {
              await repo.unfollowUser(currentUid: currentUid, targetUid: _uid);
            } else {
              await repo.followUser(
                currentUid: currentUid,
                targetUid: _uid,
                isTargetPrivate: isTargetPrivate,
              );
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: isFollowing
                ? context.palette.border
                : context.palette.brand,
            foregroundColor: isFollowing
                ? context.palette.textPrimary
                : context.palette.onBrand,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: EdgeInsets.symmetric(vertical: 12),
            elevation: 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  isFollowing ? 'Following' : 'Follow',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              SizedBox(width: 4),
              Icon(
                isFollowing
                    ? Icons.keyboard_arrow_down
                    : Icons.person_add_alt_1,
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildTabContent() {
    switch (_selectedTabIndex) {
      case 0:
        return _postsList(ref.watch(profilePostsProvider(_uid)));
      case 1:
        return _repliesList(ref.watch(profileRepliesProvider(_uid)));
      case 2:
        return _mediaGrid(
          ref.watch(profilePostsProvider(_uid)),
          ref.watch(userReelsProvider(_uid)),
        );
      default:
        return _followersList(ref.watch(profileFollowersProvider(_uid)));
    }
  }

  List<Widget> _mediaGrid(
    AsyncValue<List<PostModel>> postsAsync,
    AsyncValue<List<ReelModel>> reelsAsync,
  ) {
    final posts = postsAsync.valueOrNull;
    final reels = reelsAsync.valueOrNull;
    if ((posts == null && postsAsync.isLoading) ||
        (reels == null && reelsAsync.isLoading)) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            ),
          ),
        ),
      ];
    }
    if (posts == null && reels == null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Could not load profile media.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
          ),
        ),
      ];
    }
    final media = ref.watch(profileMediaProvider(_uid));
    if (media.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'No photos, GIFs, videos or reels yet.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(4),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              if (i >= media.length - 3) {
                unawaited(
                  ref.read(profilePostsProvider(_uid).notifier).loadMore(),
                );
                unawaited(
                  ref.read(userReelsProvider(_uid).notifier).loadMore(),
                );
              }
              final item = media[i];
              return ProfileMediaGridItem(
                media: item,
                onTap: () => context.push(
                  item.isReel
                      ? '/reels/${Uri.encodeComponent(item.postId)}'
                      : '/post/${Uri.encodeComponent(item.postId)}',
                ),
              );
            },
            childCount: media.length,
          ),
        ),
      ),
    ];
  }

  List<Widget> _followersList(AsyncValue<List<UserProfile>> async) {
    return async.when(
      loading: () => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            ),
          ),
        ),
      ],
      error: (e, _) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Could not load followers.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
          ),
        ),
      ],
      data: (followers) {
        if (followers.isEmpty) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No followers yet.',
                    style: TextStyle(color: context.palette.textSecondary),
                  ),
                ),
              ),
            ),
          ];
        }
        // Lazily built sliver: a user with hundreds of followers no longer
        // builds every ListTile + decodes every avatar up front.
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final user = followers[i];
                  final hasPhoto = (user.photoUrl ?? '').isNotEmpty;
                  return RepaintBoundary(
                    child: ListTile(
                      onTap: () => context.push('/profile/${user.uid}'),
                      leading: CircleAvatar(
                        backgroundColor: context.palette.brand,
                        backgroundImage: hasPhoto
                            ? CachedNetworkImageProvider(
                                user.photoUrl!,
                                maxWidth: 120,
                                maxHeight: 120,
                              )
                            : null,
                        child: hasPhoto
                            ? null
                            : Icon(Icons.person, color: context.palette.onBrand),
                      ),
                      title: Text(
                        user.displayNameOrUsername,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: user.isVerified
                          ? Icon(
                              Icons.verified,
                              color: context.palette.brand,
                              size: 18,
                            )
                          : null,
                    ),
                  );
                },
                childCount: followers.length,
              ),
            ),
          ),
        ];
      },
    );
  }

  List<Widget> _postsList(AsyncValue<List<PostModel>> async) {
    return async.when(
      loading: () => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            ),
          ),
        ),
      ],
      error: (e, _) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Could not load posts.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
          ),
        ),
      ],
      data: (posts) {
        if (posts.isEmpty) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No posts yet.',
                    style: TextStyle(color: context.palette.textSecondary),
                  ),
                ),
              ),
            ),
          ];
        }
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  if (i >= posts.length - 3) {
                    unawaited(
                      ref.read(profilePostsProvider(_uid).notifier).loadMore(),
                    );
                  }
                  return RepaintBoundary(child: _feedPostCard(posts[i]));
                },
                childCount: posts.length,
              ),
            ),
          ),
        ];
      },
    );
  }

  List<Widget> _repliesList(AsyncValue<List<CommentModel>> async) {
    return async.when(
      loading: () => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.brand),
            ),
          ),
        ),
      ],
      error: (e, _) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Could not load replies.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
          ),
        ),
      ],
      data: (replies) {
        if (replies.isEmpty) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No replies yet.',
                    style: TextStyle(color: context.palette.textSecondary),
                  ),
                ),
              ),
            ),
          ];
        }
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => RepaintBoundary(child: _replyCard(replies[i])),
                childCount: replies.length,
              ),
            ),
          ),
        ];
      },
    );
  }

  Widget _replyCard(CommentModel c) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.subtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.reply_rounded, size: 16, color: context.palette.brand),
              SizedBox(width: 6),
              Text(
                'Reply · ${_relTime(c.createdAt)}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: context.palette.textMuted,
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            c.content,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: context.palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: context.palette.textPrimary,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: context.palette.textSecondary),
        ),
      ],
    );
  }

  Widget _tab(int index, String label) {
    final isSelected = _selectedTabIndex == index;
    return SizedBox(
      width: 96,
      child: InkWell(
        onTap: () => setState(() => _selectedTabIndex = index),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? context.palette.brand
                      : context.palette.textSecondary,
                ),
              ),
            ),
            Container(
              height: 3,
              decoration: BoxDecoration(
                color: isSelected ? context.palette.brand : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedPostCard(PostModel post) {
    final imageCount = post.mediaUrls.length;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.palette.subtle),
        boxShadow: [
          BoxShadow(
            color: context.palette.shadow,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: context.palette.brand,
                backgroundImage: (post.authorPhotoUrl ?? '').isNotEmpty
                    ? NetworkImage(post.authorPhotoUrl!)
                    : null,
                child: (post.authorPhotoUrl ?? '').isNotEmpty
                    ? null
                    : Text(
                        (post.displayNameOrUsername.isNotEmpty
                            ? post.displayNameOrUsername[0]
                            : '?'),
                        style: TextStyle(
                          color: context.palette.onBrand,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          post.displayNameOrUsername,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      SizedBox(width: 4),
                      if (post.authorIsVerified)
                        Icon(
                          Icons.verified,
                          size: 14,
                          color: context.palette.brand,
                        ),
                    ],
                  ),
                  Text(
                    _relTime(post.createdAt),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.palette.textMuted,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.more_horiz, color: context.palette.textMuted),
                onPressed: () => context.push('/post/${post.id}'),
              ),
            ],
          ),
          SizedBox(height: 10),
          if (post.content.isNotEmpty) ...[
            Text(
              post.content,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: context.palette.textSecondary,
              ),
            ),
            SizedBox(height: 12),
          ],

          // Image Gallery (real media)
          if (imageCount == 1)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: post.mediaUrls.first,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                memCacheWidth: 1080,
                errorWidget: (_, __, ___) => Container(
                  height: 160,
                  color: context.palette.border,
                  child: Icon(
                    Icons.landscape_rounded,
                    size: 48,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            )
          else if (imageCount > 1)
            Row(
              children: List.generate(imageCount > 4 ? 4 : imageCount, (i) {
                return Expanded(
                  child: Container(
                    height: 80,
                    margin: EdgeInsets.only(right: i < imageCount - 1 ? 6 : 0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: CachedNetworkImageProvider(post.mediaUrls[i]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              }),
            ),
          SizedBox(height: 12),

          // Post metrics bar (real counts)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _metric(Icons.favorite_border_rounded, post.likesCount),
              _metric(Icons.chat_bubble_outline_rounded, post.commentsCount),
              _metric(Icons.repeat_rounded, post.repostsCount),
              _metric(Icons.remove_red_eye_outlined, post.viewsCount),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(IconData icon, int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: context.palette.textSecondary),
        SizedBox(width: 4),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 12.5,
            color: context.palette.textSecondary,
          ),
        ),
      ],
    );
  }
}
