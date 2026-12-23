import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/features/profiles/widgets/profile_media_grid_item.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/shared/models/user_profile.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:postgram/core/theme/app_text_styles.dart';

/// Reactive signed-in identity used to select owner-only profile actions.
final currentProfileUserIdProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider).valueOrNull?.uid;
});

typedef ProfileFollowKey = ({String currentUid, String targetUid});

final profileRequestProvider = StreamProvider.autoDispose
    .family<bool, ProfileFollowKey>((ref, key) {
      return ref
          .watch(followRepositoryProvider)
          .isFollowRequestedStream(key.currentUid, key.targetUid);
    });

final profileFollowProvider = StreamProvider.autoDispose
    .family<bool, ProfileFollowKey>((ref, key) {
      return ref
          .watch(followRepositoryProvider)
          .isFollowingStream(key.currentUid, key.targetUid);
    });

/// Profile Screen with cover photo, stats, and Firestore-backed content tabs.
class ProfileScreen extends ConsumerStatefulWidget {
  final String uid;

  const ProfileScreen({super.key, required this.uid});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late TabController _tabController;
  bool _isFollowActionPending = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    // Feed-ranking event: visiting ANOTHER user's profile (spec §3). Logged once
    // per screen instance; self-visits are not counted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final viewer = ref.read(currentProfileUserIdProvider);
      if (viewer != null && viewer.isNotEmpty && viewer != widget.uid) {
        ref.read(eventTrackerProvider).logAndFlush(
              FeedEventType.profileVisit,
              widget.uid,
              'profile',
            );
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(currentProfileUserIdProvider);
    final profileAsync = ref.watch(profileStreamProvider(widget.uid));
    final isOwnProfile = currentUid != null && currentUid == widget.uid;
    final backgroundColor = context.palette.background;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark
        ? context.palette.surface
        : context.palette.card;
    return Scaffold(
      backgroundColor: backgroundColor,
      key: _scaffoldKey,
      endDrawer: _buildProfileDrawer(context, isOwnProfile),
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const AppLogoTitle(title: 'Profile'),
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _buildErrorState(
          title: 'Unable to load profile',
          onRetry: () => ref.invalidate(profileStreamProvider(widget.uid)),
        ),
        data: (profile) {
          if (widget.uid.isEmpty || profile == null) {
            return _buildEmptyState(
              icon: Icons.person_off_outlined,
              title: 'Profile not found',
              message: 'This profile may have been removed or is unavailable.',
            );
          }

          final postsAsync = ref.watch(profilePostsProvider(widget.uid));
          final canSeePrivate =
              !profile.isPrivate ||
              isOwnProfile ||
              (currentUid != null &&
                  currentUid.isNotEmpty &&
                  (ref
                          .watch(
                            profileFollowProvider((
                              currentUid: currentUid,
                              targetUid: profile.uid,
                            )),
                          )
                          .valueOrNull ??
                      false));
          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: _buildCoverPhoto(context, profile, isOwnProfile),
              ),
              SliverToBoxAdapter(
                child: _buildProfileHeader(context, profile, isOwnProfile),
              ),
              if (!isOwnProfile && profile.isPrivate && !canSeePrivate)
                SliverToBoxAdapter(
                  child: _buildPrivateNotice(context, profile, currentUid),
                ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _ProfileTabBarDelegate(
                  child: _buildTabBar(context, surfaceColor),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                canSeePrivate
                    ? _buildPostsTab(context, surfaceColor, postsAsync)
                    : _buildLockedTab(context, 'posts'),
                canSeePrivate
                    ? _buildRepliesTab(context, surfaceColor, profile)
                    : _buildLockedTab(context, 'replies'),
                canSeePrivate
                    ? _buildMediaTab(context, surfaceColor, postsAsync, profile)
                    : _buildLockedTab(context, 'media'),
                canSeePrivate
                    ? _buildFollowersTab(context, surfaceColor)
                    : _buildLockedTab(context, 'followers'),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileDrawer(BuildContext context, bool isOwnProfile) {
    void go(String route) {
      Navigator.of(context).pop();
      context.push(route);
    }

    Widget item(
      IconData icon,
      String title,
      String route, {
      String? subtitle,
      int? badge,
    }) {
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: (badge != null && badge > 0)
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.palette.brand,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              )
            : null,
        onTap: () => go(route),
      );
    }

    Widget section(String title) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: context.palette.textMuted,
          ),
        ),
      );
    }

    final pendingRequests = isOwnProfile
        ? (ref.watch(followRequestsCountProvider(widget.uid)).valueOrNull ?? 0)
        : 0;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            if (isOwnProfile) ...[
              section('Your content'),
              item(Icons.bookmark_border_rounded, 'Saved', '/bookmarks'),
              item(Icons.play_circle_outline_rounded, 'Saved reels', '/saved-reels'),
              item(
                Icons.collections_bookmark_outlined,
                'Collections',
                '/collections',
              ),
              item(Icons.archive_outlined, 'Story archive', '/stories/archive'),
              item(Icons.drafts_outlined, 'Drafts', '/drafts'),
              item(
                Icons.schedule_rounded,
                'Scheduled posts',
                '/scheduled-posts',
              ),
              item(Icons.insights_outlined, 'Creator tools', '/creator'),
            ],
            section('Connections'),
            if (isOwnProfile) ...[
              item(Icons.people_alt_outlined, 'Followers', '/followers'),
              item(
                Icons.person_add_alt_1_outlined,
                'Follow requests',
                '/follow-requests',
                badge: pendingRequests,
              ),
              item(
                Icons.star_outline_rounded,
                'Close friends',
                '/close-friends',
              ),
            ],
            item(Icons.groups_outlined, 'Groups', '/groups'),
            item(Icons.stars_outlined, 'Popular accounts', '/popular-accounts'),
            item(Icons.person_search_outlined, 'Find people', '/find-people'),
            section('Profession'),
            item(Icons.forum_outlined, 'Communities', '/communities'),
            section('Business'),
            item(Icons.campaign_outlined, 'Channels', '/channels'),
            item(Icons.shopping_bag_outlined, 'Shop', '/shops'),
            item(Icons.storefront_outlined, 'Market', '/market'),
            section('Discover'),
            item(Icons.trending_up_rounded, 'Trending', '/trending'),
            item(Icons.tag_rounded, 'Hashtags', '/hashtags'),
            section('App'),
            item(
              Icons.notifications_none_rounded,
              'Notifications',
              '/notifications',
            ),
            if (isOwnProfile)
              item(
                Icons.manage_accounts_outlined,
                'Profile settings',
                '/profile-settings',
              ),
            item(
              Icons.settings_rounded,
              'Settings',
              '/settings',
              subtitle: 'Theme, privacy, security and preferences',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverPhoto(
    BuildContext context,
    UserProfile profile,
    bool isOwnProfile,
  ) {
    final coverUrl = profile.coverUrl;
    final hasCover = coverUrl != null && coverUrl.isNotEmpty;
    final topInset = MediaQuery.paddingOf(context).top;
    final coverHeight = 204.0 + topInset;
    const avatarOverlap = 46.0;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 360 ? 12.0 : 20.0;
    final avatarSize = width < 360 ? 80.0 : 96.0;
    return SizedBox(
      height: coverHeight + avatarOverlap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: avatarOverlap,
            child: hasCover
                ? CachedNetworkImage(
                  imageUrl: coverUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 1080,
                  placeholder: (context, url) => _buildCoverPlaceholder(),
                  errorWidget: (context, url, error) =>
                      _buildCoverPlaceholder(),
                )
                : _buildCoverPlaceholder(),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.black.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 12,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  if (!isOwnProfile) ...[
                    _coverActionButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  const Spacer(),
                  if (!isOwnProfile)
                    _coverActionButton(
                      icon: Icons.more_horiz_rounded,
                      tooltip: 'More profile options',
                      onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: horizontalPadding,
            bottom: 0,
            child: GestureDetector(
              onTap: isOwnProfile
                  ? () => context.push(
                      '/edit-profile-photo',
                      extra: {'currentPhotoUrl': profile.photoUrl},
                    )
                  : () => context.push(
                      '/avatar-lightbox',
                      extra: {
                        'userName': profile.displayNameOrUsername,
                        'userHandle': profile.username,
                        'caption': profile.bio ?? '',
                        'location': profile.location ?? '',
                        'imageUrl': profile.photoUrl,
                      },
                    ),
              child: Container(
                width: avatarSize,
                height: avatarSize,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.palette.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: AvatarWidget(
                    photoUrl: profile.photoUrl,
                    name: profile.displayNameOrUsername,
                    radius: avatarSize / 2 - 3,
                  ),
                ),
              ),
            ),
          ),
          if (isOwnProfile)
            Positioned(
              right: 16,
              bottom: avatarOverlap + 12,
              child: _coverActionButton(
                icon: Icons.photo_camera_outlined,
                tooltip: 'Change cover photo',
                onTap: () => context.push(
                  '/edit-cover',
                  extra: {'currentCoverUrl': profile.coverUrl},
                ),
              ),
            ),
          Positioned(
            left: horizontalPadding + avatarSize + 10,
            right: horizontalPadding,
            top: coverHeight - 24,
            child: _buildProfileStats(context, profile),
          ),
        ],
      ),
    );
  }

  Widget _coverActionButton({
    required IconData icon,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip ?? '',
        child: Material(
          color: Colors.black.withValues(alpha: 0.38),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, size: 19, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverPlaceholder() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8B72C8), Color(0xFF44345E), Color(0xFF211C2D)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: 34,
            bottom: 18,
            child: Icon(
              Icons.landscape_rounded,
              size: 104,
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(
    BuildContext context,
    UserProfile profile,
    bool isOwnProfile,
  ) {
    final bio = (profile.bio ?? '').trim();
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    final horizontalPadding = MediaQuery.sizeOf(context).width < 360
        ? 12.0
        : 20.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  profile.displayNameOrUsername,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: onSurface,
                  ),
                ),
              ),
              if (profile.isVerified) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.verified_rounded,
                  size: 22,
                  color: context.palette.brand,
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '@${profile.username}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, color: muted),
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              bio,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: onSurface),
            ),
          ],
          if ((profile.location ?? '').trim().isNotEmpty ||
              (profile.website ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                if ((profile.location ?? '').trim().isNotEmpty)
                  _profileMetaItem(
                    icon: Icons.location_on_outlined,
                    text: profile.location!.trim(),
                    color: muted,
                  ),
                if ((profile.website ?? '').trim().isNotEmpty)
                  InkWell(
                    onTap: () => _openWebsite(profile.website!),
                    borderRadius: BorderRadius.circular(4),
                    child: _profileMetaItem(
                      icon: Icons.link_rounded,
                      text: _displayWebsite(profile.website!),
                      color: context.palette.brand,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (isOwnProfile) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ElevatedButton(
                        onPressed: () => context.push('/edit-profile'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Edit Profile',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: context.palette.textPrimary,
                      side: BorderSide(color: context.palette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Icon(Icons.more_horiz_rounded, size: 22),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 44,
                    child: _buildFollowButton(
                      profile,
                      ref.read(currentProfileUserIdProvider),
                      onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/messaging/new-chat',
                        extra: {
                          'targetUid': profile.uid,
                          'targetName': profile.displayName,
                          'targetPhotoUrl': profile.photoUrl,
                        },
                      ),
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Message'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: onSurface,
                        side: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    context.push('/profile/${widget.uid}/mutual-followers'),
                icon: const Icon(Icons.people_outline_rounded, size: 18),
                label: const Text('Mutual followers'),
                style: TextButton.styleFrom(foregroundColor: muted),
              ),
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push(
                '/profile/${widget.uid}/pinned',
                extra: {
                  'username': profile.username,
                  'displayName': profile.displayName,
                },
              ),
              icon: const Icon(Icons.push_pin_outlined, size: 18),
              label: const Text('Pinned posts'),
              style: TextButton.styleFrom(foregroundColor: muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileMetaItem({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 12.5, color: color)),
      ],
    );
  }

  String _displayWebsite(String website) {
    return website
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst(RegExp(r'/+$'), '');
  }

  Future<void> _openWebsite(String website) async {
    final value = website.trim();
    final uri = Uri.tryParse(
      value.startsWith('http://') || value.startsWith('https://')
          ? value
          : 'https://$value',
    );
    var opened = false;
    try {
      opened =
          uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this website.')),
      );
    }
  }

  Widget _buildProfileStats(BuildContext context, UserProfile profile) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    // Live counts sourced from the actual followers/following subcollections
    // (never drift). While a stream is still loading, fall back to the
    // denormalized profile field so the row renders immediately.
    final liveFollowers =
        ref.watch(profileFollowersCountProvider(widget.uid)).valueOrNull ??
        profile.followersCount;
    final liveFollowing =
        ref.watch(profileFollowingCountProvider(widget.uid)).valueOrNull ??
        profile.followingCount;
    return Row(
      children: [
        _buildProfileStat(
          profile.postsCount,
          'Posts',
          () => _tabController.animateTo(0),
          muted,
        ),
        _statDivider(),
        _buildProfileStat(
          liveFollowers,
          'Followers',
          () => context.push('/profile/${widget.uid}/followers'),
          muted,
        ),
        _statDivider(),
        _buildProfileStat(
          liveFollowing,
          'Following',
          () => context.push('/profile/${widget.uid}/following'),
          muted,
        ),
      ],
    );
  }

  Widget _buildProfileStat(
    int value,
    String label,
    VoidCallback onTap,
    Color muted,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Text(
                NumberFormat.decimalPattern().format(value),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 11.5, color: muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statDivider() {
    return Container(
      width: 1,
      height: 34,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }

  Widget _buildFollowButton(
    UserProfile profile,
    String? currentUid,
    Color textColor,
  ) {
    if (currentUid == null || currentUid.isEmpty) {
      return const OutlinedButton(onPressed: null, child: Text('Follow'));
    }

    final key = (currentUid: currentUid, targetUid: widget.uid);
    final followAsync = ref.watch(profileFollowProvider(key));
    return followAsync.when(
      loading: () => const OutlinedButton(
        onPressed: null,
        child: SizedBox(
          height: 18,
          width: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (error, stackTrace) => OutlinedButton.icon(
        onPressed: () => ref.invalidate(profileFollowProvider(key)),
        icon: const Icon(Icons.refresh, size: 18),
        label: const Text('Retry'),
        style: OutlinedButton.styleFrom(foregroundColor: textColor),
      ),
      data: (isFollowing) => OutlinedButton(
        onPressed: _isFollowActionPending
            ? null
            : () => _toggleFollow(
                currentUid: currentUid,
                isFollowing: isFollowing,
                isTargetPrivate: profile.isPrivate,
              ),
        style: OutlinedButton.styleFrom(
          foregroundColor: isFollowing ? textColor : context.palette.brand,
          side: BorderSide(
            color: isFollowing ? context.palette.border : context.palette.brand,
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          _isFollowActionPending
              ? 'Please wait…'
              : isFollowing
              ? 'Following'
              : 'Follow',
          style: AppTextStyles.labelLarge.copyWith(
            color: isFollowing ? textColor : context.palette.brand,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildPrivateNotice(
    BuildContext context,
    UserProfile profile,
    String? currentUid,
  ) {
    final hasSession = currentUid != null && currentUid.isNotEmpty;
    final key = hasSession
        ? (currentUid: currentUid, targetUid: widget.uid)
        : null;
    final requested = key == null
        ? false
        : (ref.watch(profileRequestProvider(key)).valueOrNull ?? false);
    final following = key == null
        ? false
        : (ref.watch(profileFollowProvider(key)).valueOrNull ?? false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          children: [
            Icon(Icons.lock_rounded, size: 26, color: context.palette.brand),
            const SizedBox(height: 8),
            Text(
              'This account is private',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Follow this account to see their posts and updates.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: context.palette.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed:
                    !hasSession ||
                        _isFollowActionPending ||
                        following ||
                        requested
                    ? null
                    : () => _toggleFollow(
                        currentUid: currentUid,
                        isFollowing: false,
                        isTargetPrivate: true,
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.brand,
                  disabledBackgroundColor: context.palette.brandSoft,
                  foregroundColor: Colors.white,
                  disabledForegroundColor: context.palette.brand,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isFollowActionPending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        requested ? Icons.check_rounded : Icons.send_rounded,
                        size: 18,
                      ),
                label: Text(
                  requested ? 'Requested' : 'Request to Follow',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar(BuildContext context, Color surfaceColor) {
    return Container(
      height: 50,
      color: surfaceColor,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelPadding: const EdgeInsets.symmetric(horizontal: 18),
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: context.palette.brand, width: 3),
          insets: const EdgeInsets.symmetric(horizontal: 12),
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: context.palette.border,
        labelColor: context.palette.brand,
        unselectedLabelColor: context.palette.textMuted,
        labelStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        tabs: const [
          Tab(text: 'Posts'),
          Tab(text: 'Replies'),
          Tab(text: 'Media'),
          Tab(text: 'Followers'),
        ],
      ),
    );
  }

  Widget _buildLockedTab(BuildContext context, String kind) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 34),
          decoration: BoxDecoration(
            color: context.palette.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.palette.border),
          ),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: context.palette.brandSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: 28,
                  color: context.palette.brand,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                kind == 'posts'
                    ? 'This account\'s posts are private'
                    : 'This account\'s photos are private',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Follow this account to see their posts, photos and updates.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: context.palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPostsTab(
    BuildContext context,
    Color surfaceColor,
    AsyncValue<List<PostModel>> postsAsync,
  ) {
    return _buildPostGrid(
      context: context,
      surfaceColor: surfaceColor,
      postsAsync: postsAsync,
      emptyTitle: 'No posts yet',
      emptyMessage: 'Posts published by this profile will appear here.',
      errorTitle: 'Unable to load posts',
      onRetry: () => ref.invalidate(profilePostsProvider(widget.uid)),
    );
  }

  Widget _buildPostGrid({
    required BuildContext context,
    required Color surfaceColor,
    required AsyncValue<List<PostModel>> postsAsync,
    required String emptyTitle,
    required String emptyMessage,
    required String errorTitle,
    required VoidCallback onRetry,
  }) {
    return Container(
      color: surfaceColor,
      child: postsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            _buildErrorState(title: errorTitle, onRetry: onRetry),
        data: (posts) {
          if (posts.isEmpty) {
            return _buildEmptyState(
              icon: Icons.grid_view_outlined,
              title: emptyTitle,
              message: emptyMessage,
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 600
                  ? 4
                  : constraints.maxWidth < 240
                  ? 2
                  : 3;
              return GridView.builder(
                padding: const EdgeInsets.all(4),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: posts.length,
                itemBuilder: (context, index) {
                  if (index >= posts.length - 6) {
                    unawaited(
                      ref
                          .read(profilePostsProvider(widget.uid).notifier)
                          .loadMore(),
                    );
                  }
                  return _buildPostItem(context, posts[index]);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPostItem(BuildContext context, PostModel post) {
    final imageUrl = _firstMediaUrl(post);
    final hasVideo = post.videoUrl != null && post.videoUrl!.isNotEmpty;

    return InkWell(
      onTap: () => context.push('/post/${Uri.encodeComponent(post.id)}'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imageUrl != null)
            CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              // Grid tiles are tiny; decode at thumbnail size instead of the
              // full-resolution upload (big profile-screen speedup).
              memCacheWidth: 400,
              maxWidthDiskCache: 720,
              placeholder: (context, url) => Container(
                color: context.palette.textMuted.withValues(alpha: 0.1),
              ),
              errorWidget: (context, url, error) => _buildPostFallback(post),
            )
          else
            _buildPostFallback(post),
          if (hasVideo)
            const Center(
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: Icon(Icons.play_arrow, color: Colors.white),
              ),
            ),
          if (post.mediaUrls.length > 1)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${post.mediaUrls.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPostFallback(PostModel post) {
    final hasVideo = post.videoUrl != null && post.videoUrl!.isNotEmpty;
    final content = post.content.trim();
    return Container(
      color: context.palette.textMuted.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            hasVideo ? Icons.videocam_outlined : Icons.text_snippet_outlined,
            color: context.palette.brand,
            size: 30,
          ),
          if (!hasVideo && content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              content,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRepliesTab(
    BuildContext context,
    Color surfaceColor,
    UserProfile profile,
  ) {
    final repliesAsync = ref.watch(profileRepliesProvider(widget.uid));
    return Container(
      color: surfaceColor,
      child: repliesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _buildErrorState(
          title: 'Unable to load replies',
          onRetry: () => ref.invalidate(profileRepliesProvider(widget.uid)),
        ),
        data: (replies) {
          if (replies.isEmpty) {
            return _buildEmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'No replies yet',
              message: 'Replies posted by this profile will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: replies.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) =>
                _buildReplyItem(context, replies[index], profile),
          );
        },
      ),
    );
  }

  Widget _buildReplyItem(
    BuildContext context,
    CommentModel reply,
    UserProfile profile,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: reply.postId.isEmpty
            ? null
            : () => context.push('/post/${Uri.encodeComponent(reply.postId)}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarWidget(
                    photoUrl: reply.authorPhotoUrl ?? profile.photoUrl,
                    name: reply.authorDisplayName.isNotEmpty
                        ? reply.displayNameOrUsername
                        : profile.displayName,
                    radius: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reply.displayNameOrUsername.isEmpty
                          ? 'Reply'
                          : reply.displayNameOrUsername,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    _formatTimeAgo(reply.createdAt),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(reply.content, style: AppTextStyles.bodyMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.favorite_border, size: 16),
                  const SizedBox(width: 4),
                  Text('${reply.likesCount}'),
                  const Spacer(),
                  if (reply.postId.isNotEmpty) ...[
                    const Text('View post'),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaTab(
    BuildContext context,
    Color surfaceColor,
    AsyncValue<List<PostModel>> postsAsync,
    UserProfile profile,
  ) {
    final reelsAsync = ref.watch(userReelsProvider(widget.uid));
    final posts = postsAsync.valueOrNull;
    final reels = reelsAsync.valueOrNull;
    if ((posts == null && postsAsync.isLoading) ||
        (reels == null && reelsAsync.isLoading)) {
      return const Center(child: CircularProgressIndicator());
    }
    if (posts == null && reels == null) {
      return _buildErrorState(
        title: 'Unable to load media',
        onRetry: () {
          ref.invalidate(profilePostsProvider(widget.uid));
          ref.invalidate(userReelsProvider(widget.uid));
        },
      );
    }
    final media = ref.watch(profileMediaProvider(widget.uid));
    return Container(
      color: surfaceColor,
      child: media.isEmpty
          ? _buildEmptyState(
              icon: Icons.photo_library_outlined,
              title: 'No media yet',
              message: 'Images, GIFs, videos and reels will appear here.',
            )
          : Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push(
                      '/profile/${widget.uid}/media',
                      extra: {
                        'username': profile.username,
                        'displayName': profile.displayName,
                        'avatarUrl': profile.photoUrl,
                        'postsCount': profile.postsCount,
                        // Pass the same live follower/following counts the
                        // header shows (not the denormalized fields) so the
                        // media screen's fallback frame can never disagree.
                        'followersCount':
                            ref
                                .watch(
                                  profileFollowersCountProvider(widget.uid),
                                )
                                .valueOrNull ??
                            profile.followersCount,
                        'followingCount':
                            ref
                                .watch(
                                  profileFollowingCountProvider(widget.uid),
                                )
                                .valueOrNull ??
                            profile.followingCount,
                        'mediaCount': media.length,
                      },
                    ),
                    child: const Text('View all'),
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(4),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                          childAspectRatio: 1,
                        ),
                    itemCount: media.length,
                    itemBuilder: (context, index) {
                      if (index >= media.length - 6) {
                        unawaited(
                          ref
                              .read(profilePostsProvider(widget.uid).notifier)
                              .loadMore(),
                        );
                        unawaited(
                          ref
                              .read(userReelsProvider(widget.uid).notifier)
                              .loadMore(),
                        );
                      }
                      final item = media[index];
                      return ProfileMediaGridItem(
                        media: item,
                        onTap: () => context.push(
                          item.isReel
                              ? '/reels/${Uri.encodeComponent(item.postId)}'
                              : '/post/${Uri.encodeComponent(item.postId)}',
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFollowersTab(BuildContext context, Color surfaceColor) {
    final followersAsync = ref.watch(profileFollowersProvider(widget.uid));
    return Container(
      color: surfaceColor,
      child: followersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _buildErrorState(
          title: 'Unable to load followers',
          onRetry: () => ref.invalidate(profileFollowersProvider(widget.uid)),
        ),
        data: (followers) {
          if (followers.isEmpty) {
            return _buildEmptyState(
              icon: Icons.people_outline_rounded,
              title: 'No followers yet',
              message: 'People who follow this profile will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: followers.length,
            separatorBuilder: (context, index) =>
                Divider(height: 1, indent: 64, color: context.palette.border),
            itemBuilder: (context, index) {
              final follower = followers[index];
              return ListTile(
                onTap: () => context.push('/profile/${follower.uid}'),
                leading: AvatarWidget(
                  photoUrl: follower.photoUrl,
                  name: follower.displayNameOrUsername,
                  radius: 22,
                ),
                title: Text(
                  follower.displayNameOrUsername,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: follower.bio?.trim().isNotEmpty == true
                    ? Text(
                        follower.bio!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                trailing: follower.isVerified
                    ? Icon(
                        Icons.verified_rounded,
                        color: context.palette.brand,
                        size: 18,
                      )
                    : null,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 48,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState({
    required String title,
    required VoidCallback onRetry,
  }) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 48,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFollow({
    required String currentUid,
    required bool isFollowing,
    required bool isTargetPrivate,
  }) async {
    if (_isFollowActionPending) return;
    setState(() => _isFollowActionPending = true);
    final repository = ref.read(followRepositoryProvider);
    try {
      if (isFollowing) {
        await repository.unfollowUser(
          currentUid: currentUid,
          targetUid: widget.uid,
        );
      } else {
        await repository.followUser(
          currentUid: currentUid,
          targetUid: widget.uid,
          isTargetPrivate: isTargetPrivate,
        );
      }
      if (!mounted) return;
      ref.invalidate(
        profileFollowProvider((currentUid: currentUid, targetUid: widget.uid)),
      );
      ref.invalidate(profileStreamProvider(widget.uid));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFollowing
                ? 'Unfollowed this profile.'
                : isTargetPrivate
                ? 'Follow request sent.'
                : 'Following this profile.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update follow status. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isFollowActionPending = false);
    }
  }

  String? _firstMediaUrl(PostModel post) {
    for (final url in post.mediaUrls) {
      if (url.isNotEmpty) return url;
    }
    return null;
  }

  String _formatTimeAgo(DateTime date) {
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 60) return '${difference.inMinutes}m';
    if (difference.inHours < 24) return '${difference.inHours}h';
    if (difference.inDays < 7) return '${difference.inDays}d';
    if (difference.inDays < 30) return '${(difference.inDays / 7).floor()}w';
    if (difference.inDays < 365) return '${(difference.inDays / 30).floor()}m';
    return '${(difference.inDays / 365).floor()}y';
  }
}

class _ProfileTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _ProfileTabBarDelegate({required this.child});

  final Widget child;

  @override
  double get minExtent => 50;

  @override
  double get maxExtent => 50;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _ProfileTabBarDelegate oldDelegate) =>
      oldDelegate.child != child;
}
