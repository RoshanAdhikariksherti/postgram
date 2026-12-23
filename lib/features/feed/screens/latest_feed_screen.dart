import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:postgram/core/design_system/colors.dart';
import 'package:postgram/core/design_system/components/loading.dart';
import 'package:postgram/core/effects/press_scale.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/core/utils/constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/providers/feed_provider.dart';
import 'package:postgram/features/feed/repositories/feed_repository.dart';
import 'package:postgram/features/feed/widgets/feed_header.dart';
import 'package:postgram/features/feed/widgets/feed_post_card.dart';
import 'package:postgram/features/feed/widgets/home_story_rail.dart';
import 'package:postgram/features/feed/widgets/home_trending_section.dart';
import 'package:postgram/features/feed/widgets/home_popular_accounts.dart';
import 'package:postgram/features/feed/widgets/home_channels_section.dart';
import 'package:postgram/features/posts/widgets/post_menu_bottom_sheet.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/reels/providers/reel_providers.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:postgram/features/feed/screens/filter/models/feed_filter.dart';
import 'package:postgram/features/feed/screens/filter/providers/feed_filter_provider.dart';
import 'package:postgram/features/feed/screens/filter/providers/filtered_feed_provider.dart';
import 'package:postgram/features/followers/repositories/follow_repository.dart';
import 'package:postgram/shared/models/post_model.dart';

final _followingUidsProvider = FutureProvider.autoDispose<Set<String>>((
  ref,
) async {
  final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  if (uid.isEmpty) return <String>{};
  final people = await ref.watch(followRepositoryProvider).getFollowing(uid);
  return people.map((person) => person.uid).toSet();
});

/// ============================================================================
/// LATEST FEED SCREEN
/// ============================================================================
///
/// Main feed with Trending, Reels, For You, Following, and Gaming tabs.
/// Displays posts in a scrollable list with the design matching the screenshot
///
/// ============================================================================

class LatestFeedScreen extends ConsumerStatefulWidget {
  const LatestFeedScreen({super.key});

  @override
  ConsumerState<LatestFeedScreen> createState() => _LatestFeedScreenState();
}

class _LatestFeedScreenState extends ConsumerState<LatestFeedScreen> {
  final ScrollController _scrollController = ScrollController();

  /// When true, the "Channels" feed tab replaces the posts list with the
  /// channel category rail and channel list.
  bool _showChannels = false;
  bool _showPollsOnly = false;

  bool _showNewPostsButton = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Show "Showing new posts" button when user scrolls down.
    // Guard against redundant setState: firing it on every scroll frame
    // rebuilds the whole screen (story rail, tabs, all post cards) and
    // makes the feed visibly janky.
    final shouldShow = _scrollController.position.pixels > 100;
    if (shouldShow == _showNewPostsButton) return;
    setState(() => _showNewPostsButton = shouldShow);
  }

  void _switchTab(FeedTab tab) {
    setState(() {
      _showChannels = false;
      _showPollsOnly = false;
    });
    ref.read(feedTabProvider.notifier).state = tab;
    ref.read(latestPostsProvider.notifier).loadInitial(tab: tab);
  }

  void _refresh() {
    final tab = ref.read(feedTabProvider);
    if (ref.read(feedFilterProvider).hasFilters) {
      ref.invalidate(serverFilteredFeedProvider);
      return;
    }
    ref.read(latestPostsProvider.notifier).loadInitial(tab: tab);
  }

  String? get _currentUserId =>
      ref.read(authRepositoryProvider).currentUser?.uid;

  PostModel _toSharedPost(FeedPost post) {
    final currentUserId = _currentUserId;
    final mediaUrls = <String>[
      if (post.imageUrl?.isNotEmpty ?? false) post.imageUrl!,
      ...?post.carouselUrls,
      if (post.audioThumbnail?.isNotEmpty ?? false) post.audioThumbnail!,
      if (post.videoThumbnail?.isNotEmpty ?? false) post.videoThumbnail!,
    ];

    return PostModel(
      id: post.id,
      authorUid: post.userId,
      authorUsername: post.username,
      authorDisplayName: post.displayNameOrUsername,
      authorPhotoUrl: post.userAvatar,
      authorIsVerified: post.isVerified,
      content: post.caption,
      mediaUrls: mediaUrls,
      videoUrl: post.videoUrl,
      pollId: post.pollId,
      hashtags: post.allHashtags,
      location: post.location,
      audience: post.isPublic ? 'public' : 'private',
      likesCount: post.likeCount,
      commentsCount: post.commentCount,
      repostsCount: post.shareCount,
      likedByUids: post.isLiked && currentUserId != null ? [currentUserId] : [],
      repostedByUids: post.isReposted && currentUserId != null
          ? [currentUserId]
          : [],
      createdAt: post.createdAt,
    );
  }

  void _openPost(FeedPost post) {
    // Reels injected into the For You feed switch to the Reels tab in the
    // bottom navigation and play there inside the vertical reels feed
    // (Instagram-style), instead of pushing a separate full-screen viewer.
    // Regular posts open the post detail.
    if (post.isReel) {
      ref.read(reelFocusRequestProvider.notifier).state = post.id;
      context.go('/reels');
      return;
    }
    context.push(
      '/post/${Uri.encodeComponent(post.id)}',
      extra: _toSharedPost(post),
    );
  }

  void _openComments(FeedPost post) {
    context.push(
      '/post/${Uri.encodeComponent(post.id)}/comments',
      extra: {'post': _toSharedPost(post)},
    );
  }

  void _openAuthorProfile(FeedPost post) {
    if (post.userId.isEmpty) {
      _showFeedback('This author profile is unavailable.');
      return;
    }
    context.push('/profile/${Uri.encodeComponent(post.userId)}');
  }

  Future<void> _toggleLike(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) {
      _showFeedback('Sign in to like posts.');
      return;
    }
    try {
      await ref.read(latestPostsProvider.notifier).likePost(post.id, userId);
    } catch (_) {
      if (mounted) _showFeedback('Could not update this like. Try again.');
    }
  }

  Future<void> _toggleLove(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) {
      _showFeedback('Sign in to love posts.');
      return;
    }
    try {
      await ref.read(latestPostsProvider.notifier).lovePost(post.id, userId);
    } catch (_) {
      if (mounted) _showFeedback('Could not update this love. Try again.');
    }
  }

  Future<void> _toggleRepost(FeedPost post) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      _showFeedback('Sign in to repost.');
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.repeat_rounded),
              title: Text(post.isReposted ? 'Undo repost' : 'Repost'),
              onTap: () => Navigator.pop(ctx, 'repost'),
            ),
            ListTile(
              leading: const Icon(Icons.format_quote_rounded),
              title: const Text('Quote'),
              subtitle: const Text('Add your comment to this post'),
              onTap: () => Navigator.pop(ctx, 'quote'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'quote') {
      context.push('/quote-post?id=${post.id}');
      return;
    }
    try {
      final reposted = await ref
          .read(latestPostsProvider.notifier)
          .repostPost(
            post.id,
            user.uid,
            actorUsername: user.email?.split('@').first ?? '',
            actorDisplayName: user.displayName ?? 'User',
            actorPhotoUrl: user.photoURL,
          );
      if (mounted) {
        _showFeedback(reposted ? 'Post reposted.' : 'Repost removed.');
      }
    } catch (_) {
      if (mounted) _showFeedback('Could not repost this post. Try again.');
    }
  }

  Future<void> _toggleSave(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) {
      _showFeedback('Sign in to save posts.');
      return;
    }
    try {
      final saved = await ref
          .read(latestPostsProvider.notifier)
          .savePost(post.id, userId);
      if (mounted) _showFeedback(saved ? 'Post saved.' : 'Bookmark removed.');
    } catch (_) {
      if (mounted) {
        _showFeedback('Could not update this bookmark. Please try again.');
      }
    }
  }

  Future<void> _sharePost(FeedPost post) async {
    final path = post.isReel
        ? '/reels/${Uri.encodeComponent(post.id)}'
        : '/post/${Uri.encodeComponent(post.id)}';
    final postUrl = '${AppConstants.deepLinkPrefix}$path';
    final shareText = post.caption.trim().isEmpty
        ? 'Check out this post on Postgram:\n$postUrl'
        : '${post.caption.trim()}\n\n$postUrl';

    try {
      await SharePlus.instance.share(
        ShareParams(text: shareText, title: 'Share Postgram post'),
      );
    } catch (_) {
      if (!mounted) return;
      _showFeedback('Could not open the share sheet.');
    }
  }

  Future<void> _showPostMenu(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) {
      _showFeedback('Sign in to manage posts.');
      return;
    }
    final isOwnPost = post.userId == userId;
    final canManageAuthor = !isOwnPost && post.userId.isNotEmpty;
    var isFollowing = false;
    if (canManageAuthor) {
      try {
        isFollowing = await ref
            .read(followRepositoryProvider)
            .isFollowing(userId, post.userId);
      } catch (_) {
        if (mounted) _showFeedback('Could not load post options.');
        return;
      }
    }
    if (!mounted) return;

    await PostMenuBottomSheet.show(
      context,
      postId: post.id,
      authorUsername: post.username,
      authorDisplayName: post.displayNameOrUsername,
      isSaved: post.isSaved,
      isFollowing: isFollowing,
      isOwnPost: !canManageAuthor,
      onSavePressed: () => _toggleSave(post),
      onUnfollowPressed: isFollowing ? () => _unfollowAuthor(post) : null,
      onSnoozePressed: canManageAuthor ? () => _snoozeAuthor(post) : null,
      onReportPressed: () => _reportPost(post),
      onMutePressed: canManageAuthor ? () => _muteAuthor(post) : null,
      onNotInterestedPressed: canManageAuthor
          ? () => _notInterested(post)
          : null,
      onHidePressed: () => _hidePost(post),
      onDeletePressed: isOwnPost ? () => _deletePost(post) : null,
      onPinPressed: isOwnPost ? () => _togglePin(post) : null,
      onCopyLinkPressed: () => copyShareLink(context, '/post/${post.id}'),
    );
  }

  /// Deletes one of my own posts.
  Future<void> _deletePost(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(postRepositoryProvider)
          .deletePost(postId: post.id, authorUid: userId);
      if (!mounted) return;
      _showFeedback('Post deleted.');
      _refresh();
    } catch (error) {
      if (!mounted) return;
      _showFeedback('Could not delete the post: $error');
    }
  }

  /// Pins or unpins one of my own posts.
  Future<void> _togglePin(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      final pinned = await ref
          .read(postRepositoryProvider)
          .togglePin(postId: post.id, authorUid: userId);
      if (!mounted) return;
      _showFeedback(pinned ? 'Post pinned to your profile.' : 'Post unpinned.');
      _refresh();
    } catch (error) {
      if (!mounted) return;
      _showFeedback('Could not pin the post: $error');
    }
  }

  Future<void> _unfollowAuthor(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(followRepositoryProvider)
          .unfollowUser(currentUid: userId, targetUid: post.userId);
      if (!mounted) return;
      _showFeedback('You unfollowed ${post.displayNameOrUsername}.');
      _refresh();
    } catch (_) {
      if (mounted) _showFeedback('Could not unfollow this account.');
    }
  }

  Future<void> _snoozeAuthor(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(feedRepositoryProvider)
          .snoozeAuthor(userId: userId, authorId: post.userId);
      if (!mounted) return;
      _showFeedback(
        'Posts from ${post.displayNameOrUsername} snoozed for 30 days.',
      );
      _refresh();
    } catch (_) {
      if (mounted) _showFeedback('Could not snooze this account.');
    }
  }

  Future<void> _muteAuthor(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(feedRepositoryProvider)
          .muteAuthor(userId: userId, authorId: post.userId);
      if (!mounted) return;
      _showFeedback('${post.displayNameOrUsername} muted.');
      _refresh();
    } catch (_) {
      if (mounted) _showFeedback('Could not mute this account.');
    }
  }

  /// Negative-feedback signal: hides this post from the viewer's feed and
  /// records a `not_interested` event (spec §3/§5).
  Future<void> _notInterested(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(feedRepositoryProvider)
          .markNotInterested(userId: userId, postId: post.id);
      ref
          .read(eventTrackerProvider)
          .logAndFlush(FeedEventType.notInterested, post.id, 'post');
      if (!mounted) return;
      _showFeedback('You will see fewer posts like this.');
      _refresh();
    } catch (_) {
      if (mounted) _showFeedback('Could not update your preferences.');
    }
  }

  /// Explicitly hides a single post and records a `hide` event (spec §3).
  Future<void> _hidePost(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    try {
      await ref
          .read(feedRepositoryProvider)
          .hidePost(userId: userId, postId: post.id);
      ref
          .read(eventTrackerProvider)
          .logAndFlush(FeedEventType.hide, post.id, 'post');
      if (!mounted) return;
      _showFeedback('Post hidden.');
      _refresh();
    } catch (_) {
      if (mounted) _showFeedback('Could not hide this post.');
    }
  }

  Future<void> _reportPost(FeedPost post) async {
    final userId = _currentUserId;
    if (userId == null) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Report post'),
        children:
            [
                  'Spam',
                  'Harassment or bullying',
                  'Hate speech',
                  'Nudity or sexual content',
                  'Misinformation',
                  'Something else',
                ]
                .map(
                  (reason) => SimpleDialogOption(
                    onPressed: () => Navigator.of(context).pop(reason),
                    child: Text(reason),
                  ),
                )
                .toList(),
      ),
    );
    if (reason == null || !mounted) return;

    try {
      await ref
          .read(feedRepositoryProvider)
          .reportPost(
            postId: post.id,
            reporterId: userId,
            authorId: post.userId,
            reason: reason,
          );
      if (!mounted) return;
      _showFeedback(
        'Report submitted. Thank you for helping keep Postgram safe.',
      );
    } catch (_) {
      if (mounted) {
        _showFeedback('Could not submit your report. Please try again.');
      }
    }
  }

  void _showFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<FeedPost> _applyFeedFilter(
    List<FeedPost> posts,
    FeedFilter filter,
    Set<String> followingUids,
  ) {
    if (!filter.hasFilters) return posts;
    final now = DateTime.now();
    final DateTime? start = switch (filter.dateRange) {
      DateRange.today => DateTime(now.year, now.month, now.day),
      DateRange.thisWeek => now.subtract(const Duration(days: 7)),
      DateRange.thisMonth => DateTime(now.year, now.month, 1),
      DateRange.anyTime => null,
    };
    return posts.where((post) {
      final hasPhoto =
          (post.imageUrl?.isNotEmpty ?? false) ||
          (post.carouselUrls?.isNotEmpty ?? false);
      final hasVideo = post.mediaType == PostMediaType.video;
      final hasMedia = hasPhoto || hasVideo;
      final hasPoll = post.pollId?.isNotEmpty ?? false;
      switch (filter.contentType) {
        case ContentType.all:
          break;
        case ContentType.text:
          if (hasMedia || hasPoll) return false;
        case ContentType.photos:
          if (!hasPhoto) return false;
        case ContentType.videos:
          if (!hasVideo) return false;
        case ContentType.polls:
          if (!hasPoll) return false;
        case ContentType.links:
          if (!post.caption.toLowerCase().contains('http')) return false;
      }
      if (filter.mediaOnly && !hasMedia) return false;
      if (filter.followingOnly && !followingUids.contains(post.userId)) {
        return false;
      }
      if (filter.selectedPeople.isNotEmpty &&
          !filter.selectedPeople.contains(post.username)) {
        return false;
      }
      if (filter.selectedHashtags.isNotEmpty) {
        final tags = (post.hashtags ?? <String>[])
            .map((tag) => tag.toLowerCase().replaceAll('#', ''))
            .toSet();
        if (!filter.selectedHashtags.any(tags.contains)) return false;
      }
      if (start != null && post.createdAt.isBefore(start)) return false;
      return true;
    }).toList();
  }

  bool _isGamingPost(FeedPost post) {
    const gamingTags = {
      'gaming',
      'gamer',
      'game',
      'games',
      'esports',
      'playstation',
      'xbox',
      'nintendo',
      'pubg',
      'valorant',
      'minecraft',
      'fortnite',
      'mobilelegends',
    };
    final hashtags = post.allHashtags
        .map((tag) => tag.toLowerCase().replaceAll('#', ''))
        .toSet();
    if (hashtags.any(gamingTags.contains)) return true;

    return RegExp(
      r'\b(gaming|gamer|games?|esports|playstation|xbox|nintendo|pubg|valorant|minecraft|fortnite|mobile legends)\b',
    ).hasMatch(post.caption.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentTab = ref.watch(feedTabProvider);
    final filter = ref.watch(feedFilterProvider);
    // When filters are active, drive the list from a real server-side Firestore
    // query (whole collection) instead of only trimming the loaded window.
    final postsAsync = filter.hasFilters
        ? ref.watch(serverFilteredFeedProvider)
        : ref.watch(latestPostsProvider);
    final followingUids =
        ref.watch(_followingUidsProvider).valueOrNull ?? <String>{};
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: context.palette.background,
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        color: context.palette.brand,
        child: Column(
          children: [
            // Branded header and feed tabs.
            const FeedHeader(),

            Expanded(
              child: Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // Stories scroll away with the feed (tap Your story for Story/Note chooser).
                      const SliverToBoxAdapter(
                        child: HomeStoryRail(
                          showHeader: false,
                          showSeeAll: false,
                        ),
                      ),

                      // Segmented pill feed filter pinned under the app bar.
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _PinnedTabsDelegate(
                          child: _buildFeedTabs(currentTab, theme),
                        ),
                      ),

                      // Popular accounts (randomly ordered) shown ONLY inside For You tab.
                      if (!_showChannels &&
                          !_showPollsOnly &&
                          currentTab == FeedTab.forYou)
                        const SliverToBoxAdapter(child: HomePopularAccounts()),

                      // Trending topics, in random order, only inside the #Trending tab.
                      if (!_showChannels &&
                          !_showPollsOnly &&
                          currentTab == FeedTab.latest)
                        const SliverToBoxAdapter(
                          child: HomeTrendingSection(shuffle: true),
                        ),

                      // Posts list (rendered as slivers in the same scroll view)
                      _showChannels
                          ? const SliverToBoxAdapter(
                              child: HomeChannelsSection(),
                            )
                          : postsAsync.when(
                              loading: () => const SliverToBoxAdapter(
                                child: Column(
                                  children: [
                                    PostgramListItemPlaceholder(lines: 3),
                                    PostgramListItemPlaceholder(lines: 3),
                                    PostgramListItemPlaceholder(lines: 2),
                                  ],
                                ),
                              ),
                              error: (error, stack) => SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(
                                  child: Text(
                                    'Failed to load posts: $error',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: context.palette.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                              data: (allPosts) {
                                final filteredPosts = _applyFeedFilter(
                                  allPosts,
                                  filter,
                                  followingUids,
                                );
                                final posts = _showPollsOnly
                                    ? filteredPosts
                                          .where(
                                            (p) =>
                                                p.pollId?.isNotEmpty ?? false,
                                          )
                                          .toList()
                                    : currentTab == FeedTab.gaming
                                    ? filteredPosts
                                          .where(_isGamingPost)
                                          .toList()
                                    : filteredPosts;
                                if (posts.isEmpty) {
                                  return SliverFillRemaining(
                                    hasScrollBody: false,
                                    child: Center(
                                      child: Text(
                                        'No posts yet. Check back later!',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: isDark
                                                  ? context.palette.textMuted
                                                  : PostgramColors
                                                        .textMutedLight,
                                            ),
                                      ),
                                    ),
                                  );
                                }

                                return SliverList(
                                  delegate: SliverChildBuilderDelegate((
                                    context,
                                    index,
                                  ) {
                                    if (index == posts.length) {
                                      // "Showing new posts" button
                                      if (_showNewPostsButton) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: DesignTokens.space4,
                                          ),
                                          child: Center(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal:
                                                        DesignTokens.space6,
                                                    vertical:
                                                        DesignTokens.space3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: PostgramColors
                                                    .primaryViolet
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      DesignTokens.radiusFull,
                                                    ),
                                                border: Border.all(
                                                  color: PostgramColors
                                                      .primaryViolet
                                                      .withValues(alpha: 0.3),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.flash_on_rounded,
                                                    color: PostgramColors
                                                        .primaryViolet,
                                                    size: 16,
                                                  ),
                                                  const SizedBox(
                                                    width: DesignTokens.space2,
                                                  ),
                                                  Text(
                                                    'Showing new posts',
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: PostgramColors
                                                              .primaryViolet,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox(
                                        height: DesignTokens.space8,
                                      );
                                    }

                                    final post = posts[index];
                                    final isReel = post.isReel;
                                    return RepaintBoundary(
                                      child: FeedPostCard(
                                        post: post,
                                        onTap: () => _openPost(post),
                                        // Reel interactions (like/comment/save)
                                        // belong to the reel viewer, so the card
                                        // only routes taps here and keeps the
                                        // counts read-only.
                                        onLike: isReel ? null : () => _toggleLike(post),
                                        onLove:
                                            isReel ? null : () => _toggleLove(post),
                                        // Double-tap only likes; it never unlikes.
                                        onDoubleTapLike: isReel || post.isLiked
                                            ? null
                                            : () => _toggleLike(post),
                                        onComment:
                                            isReel ? null : () => _openComments(post),
                                        onRepost:
                                            isReel ? null : () => _toggleRepost(post),
                                        onRepostsTap: isReel
                                            ? null
                                            : () => context.push(
                                                  '/post/${post.id}/reposts',
                                                ),
                                        onShare: () => _sharePost(post),
                                        onSave:
                                            isReel ? null : () => _toggleSave(post),
                                        onMorePressed: isReel
                                            ? null
                                            : () => _showPostMenu(post),
                                        onUserTap: () =>
                                            _openAuthorProfile(post),
                                        isRecommended:
                                            post.userId != currentUid &&
                                            !followingUids.contains(
                                              post.userId,
                                            ),
                                      ),
                                    );
                                  }, childCount: posts.length + 1),
                                );
                              },
                            ),
                    ],
                  ),
                  // Soft fade under the app bar so content does not cut off hard.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              (context.palette.background),
                              (context.palette.background).withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Thin grey border line under the app bar.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 1,
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.grey.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedTabs(FeedTab currentTab, ThemeData theme) {
    final palette = context.palette;
    final items = <(String, bool, VoidCallback)>[
      (
        'For You',
        !_showChannels && !_showPollsOnly && currentTab == FeedTab.forYou,
        () => _switchTab(FeedTab.forYou),
      ),
      (
        'Following',
        !_showChannels && !_showPollsOnly && currentTab == FeedTab.following,
        () => _switchTab(FeedTab.following),
      ),
      (
        'Polls',
        !_showChannels && _showPollsOnly,
        () => setState(() {
          _showChannels = false;
          _showPollsOnly = true;
        }),
      ),
      (
        '#Trending',
        !_showChannels && !_showPollsOnly && currentTab == FeedTab.latest,
        () => _switchTab(FeedTab.latest),
      ),
      (
        'Channels',
        _showChannels,
        () => setState(() {
          _showChannels = true;
          _showPollsOnly = false;
        }),
      ),
      (
        'Gaming',
        !_showChannels && !_showPollsOnly && currentTab == FeedTab.gaming,
        () => _switchTab(FeedTab.gaming),
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in items)
                      _buildTab(item.$1, item.$2, item.$3, theme),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _showPollsOnly
                ? 'Polls'
                : _showChannels
                ? 'Live'
                : 'Latest',
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(
    String label,
    bool isSelected,
    VoidCallback onTap,
    ThemeData theme,
  ) {
    final palette = context.palette;
    return PressScale(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.short),
          curve: Motion.standard,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? palette.brand : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? palette.onBrand
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _PinnedTabsDelegate extends SliverPersistentHeaderDelegate {
  _PinnedTabsDelegate({required this.child});

  final Widget child;
  static const double _extent = 58;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  bool shouldRebuild(covariant _PinnedTabsDelegate oldDelegate) =>
      oldDelegate.child != child;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: context.palette.background,
      child: SizedBox.expand(child: child),
    );
  }
}
