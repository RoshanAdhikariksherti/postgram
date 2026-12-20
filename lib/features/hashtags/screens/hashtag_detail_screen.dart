import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/hashtags/repositories/hashtag_repository.dart';
import 'package:postgram/features/posts/widgets/post_text.dart';
import 'package:postgram/core/design_system/icons.dart';

import 'package:postgram/core/design_system/typography.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// HASHTAG DETAIL SCREEN
/// ============================================================================
///
/// Screen displaying posts for a specific hashtag with topic info and tabs.
///
/// ============================================================================

/// Model for hashtag topic information
class HashtagTopic {
  final String name;
  final String description;
  final String? bannerImageUrl;
  final int postCount;
  final int followerCount;
  final bool isFollowing;

  const HashtagTopic({
    required this.name,
    required this.description,
    this.bannerImageUrl,
    required this.postCount,
    required this.followerCount,
    this.isFollowing = false,
  });
}

/// Tab types for hashtag content
enum HashtagTab { top, latest, media, people }

class HashtagDetailScreen extends ConsumerStatefulWidget {
  const HashtagDetailScreen({super.key, required this.hashtag});

  final String hashtag;

  @override
  ConsumerState<HashtagDetailScreen> createState() =>
      _HashtagDetailScreenState();
}

class _HashtagDetailScreenState extends ConsumerState<HashtagDetailScreen> {
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  HashtagTab _selectedTab = HashtagTab.top;
  bool _isFollowing = false;

  static const int _pageSize = 20;
  int _fetchedCount = _pageSize;
  bool _hasMore = true;

  late HashtagTopic _topic = const HashtagTopic(
    name: '#',
    description: '',
    postCount: 0,
    followerCount: 0,
  );

  // Posts tagged with this hashtag (source list for the active sort).
  final List<PostModel> _posts = [];

  final ScrollController _scrollController = ScrollController();

  String get _tag =>
      widget.hashtag.replaceAll('#', '').toLowerCase().trim();

  /// Sort key for the active tab: Top = trending (likes), Latest = recency.
  /// Media and People reuse the currently loaded list and filter in memory.
  String get _sortBy =>
      _selectedTab == HashtagTab.latest ? 'latest' : 'trending';

  @override
  void initState() {
    super.initState();
    _topic = HashtagTopic(
      name: _tag,
      description: '',
      postCount: 0,
      followerCount: 0,
    );
    _scrollController.addListener(_onScroll);
    _loadData();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (current >= max - 400 && !_loadingMore && _hasMore) {
      _loadMore();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
      _fetchedCount = _pageSize;
      _hasMore = true;
    });
    try {
      final repository = ref.read(hashtagRepositoryProvider);
      final hashtag = await repository.getHashtag(_tag);
      final posts = await repository.getPostsForHashtag(
        hashtag: _tag,
        sortBy: _sortBy,
        limit: _fetchedCount,
      );
      if (!mounted) return;
      setState(() {
        _topic = HashtagTopic(
          name: hashtag?.name ?? _tag,
          description: (hashtag?.description?.trim().isNotEmpty ?? false)
              ? hashtag!.description!
              : 'Posts tagged #$_tag',
          bannerImageUrl: hashtag?.bannerImageUrl,
          postCount: hashtag?.postCount ?? posts.length,
          followerCount: hashtag?.followerCount ?? 0,
          isFollowing: _isFollowing,
        );
        _posts
          ..clear()
          ..addAll(posts);
        _hasMore = posts.length >= _fetchedCount;
        _loading = false;
      });
      final uid = ref.read(authRepositoryProvider).currentUser?.uid;
      if (uid != null) {
        final following = await repository.isFollowingHashtag(_tag, uid);
        if (mounted) setState(() => _isFollowing = following);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load #$_tag.';
      });
    }
  }

  /// Load more posts for the active sort by widening the fetch window.
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final repository = ref.read(hashtagRepositoryProvider);
      final next = _fetchedCount + _pageSize;
      final posts = await repository.getPostsForHashtag(
        hashtag: _tag,
        sortBy: _sortBy,
        limit: next,
      );
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(posts);
        _fetchedCount = next;
        _hasMore = posts.length >= next;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _toggleFollow() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to follow hashtags')),
      );
      return;
    }
    final tag = widget.hashtag.replaceAll('#', '').toLowerCase();
    final repository = ref.read(hashtagRepositoryProvider);
    final next = !_isFollowing;
    setState(() {
      _isFollowing = next;
      _topic = HashtagTopic(
        name: _topic.name,
        description: _topic.description,
        bannerImageUrl: _topic.bannerImageUrl,
        postCount: _topic.postCount,
        followerCount: next
            ? _topic.followerCount + 1
            : (_topic.followerCount - 1).clamp(0, 1 << 31),
        isFollowing: next,
      );
    });
    try {
      if (next) {
        await repository.followHashtag(tag, uid);
      } else {
        await repository.unfollowHashtag(tag, uid);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isFollowing = !next;
        _topic = HashtagTopic(
          name: _topic.name,
          description: _topic.description,
          bannerImageUrl: _topic.bannerImageUrl,
          postCount: _topic.postCount,
          followerCount: _topic.followerCount,
          isFollowing: !next,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update following')),
      );
    }
  }

  void _selectTab(HashtagTab tab) {
    if (tab == _selectedTab) return;
    setState(() => _selectedTab = tab);
    // Top and Latest hit different sort orders, so re-query the backend.
    // Media and People are derived from the loaded posts in the view layer.
    if (tab == HashtagTab.top || tab == HashtagTab.latest) {
      _loadData();
    }
  }

  String _formatNumber(int number) {
    if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  String _formatTimeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else {
      return '${(difference.inDays / 7).toStringAsFixed(0)}w';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!_loading && _error != null) {
      return Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.background,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/search'),
          ),
          title: AppBarTitleWithLogo(
            child: Text('#${widget.hashtag.replaceAll('#', '')}'),
          ),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(PostgramSpacing.space5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.palette.textSecondary),
                ),
                const SizedBox(height: PostgramSpacing.space3),
                FilledButton(onPressed: _loadData, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    if (_loading) {
      return Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.background,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/search'),
          ),
          title: AppBarTitleWithLogo(
            child: Text('#${widget.hashtag.replaceAll('#', '')}'),
          ),
          centerTitle: true,
        ),
        body: Center(
          child: CircularProgressIndicator(color: context.palette.brand),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            size: PostgramIcons.md,
            color: isDark ? context.palette.card : context.palette.textPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Postgram',
            style: PostgramTypography.heading2Style(
              context,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ).copyWith(fontWeight: PostgramTypography.weightBold),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(PostgramSpacing.space2),
              decoration: BoxDecoration(
                color: context.palette.brandSoft,
                borderRadius: BorderRadius.circular(PostgramSpacing.space3),
              ),
              child: Icon(
                Icons.upload_rounded,
                size: PostgramIcons.sm,
                color: context.palette.brand,
              ),
            ),
            onPressed: () => context.go('/create-post'),
          ),
          IconButton(
            icon: Icon(
              Icons.more_vert_rounded,
              size: PostgramIcons.md,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ),
            onPressed: () => copyShareLink(
              context,
              '/hashtag/${Uri.encodeComponent(widget.hashtag)}',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Hashtag Banner
            _buildHashtagBanner(context, isDark),

            // Tab Bar
            _buildTabBar(context, isDark),

            // Tab content
            Expanded(child: _buildTabBody(context, isDark)),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBody(BuildContext context, bool isDark) {
    if (_posts.isEmpty) {
      return _buildEmptyTab(context);
    }
    switch (_selectedTab) {
      case HashtagTab.media:
        return _buildMediaGrid(context, isDark);
      case HashtagTab.people:
        return _buildPeopleList(context, isDark);
      case HashtagTab.top:
      case HashtagTab.latest:
        return _buildPostsList(context, isDark);
    }
  }

  Widget _buildEmptyTab(BuildContext context) {
    final (icon, title, subtitle) = switch (_selectedTab) {
      HashtagTab.media => (
          Icons.photo_library_outlined,
          'No media yet',
          'Photo and video posts tagged #$_tag appear here.',
        ),
      HashtagTab.people => (
          Icons.people_outline_rounded,
          'No contributors yet',
          'People who post with #$_tag appear here.',
        ),
      _ => (
          Icons.tag_rounded,
          'No posts for #$_tag yet',
          'Posts using this hashtag will appear here.',
        ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(PostgramSpacing.space5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: context.palette.brand),
            const SizedBox(height: PostgramSpacing.space3),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: PostgramSpacing.space1),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostsList(BuildContext context, bool isDark) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.screenPaddingHorizontal,
        ),
        itemCount: _posts.length + (_loadingMore || !_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _posts.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(
                vertical: PostgramSpacing.space4,
              ),
              child: Center(
                child: _loadingMore
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.palette.brand,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            );
          }
          return _buildPostCard(context, isDark, _posts[index]);
        },
      ),
    );
  }

  Widget _buildMediaGrid(BuildContext context, bool isDark) {
    final mediaPosts = _posts
        .where((post) => post.mediaUrls.isNotEmpty || post.videoUrl != null)
        .toList();
    if (mediaPosts.isEmpty) return _buildEmptyTab(context);
    return RefreshIndicator(
      onRefresh: _loadData,
      child: GridView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(PostgramSpacing.space3),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: mediaPosts.length,
        itemBuilder: (context, index) {
          final post = mediaPosts[index];
          final url = post.mediaUrls.isNotEmpty
              ? post.mediaUrls.first
              : post.videoUrl!;
          return GestureDetector(
            onTap: () => context.push('/post/${post.id}', extra: post),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(PostgramSpacing.space3),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: isDark
                      ? context.palette.surface
                      : context.palette.subtle,
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: context.palette.textMuted,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPeopleList(BuildContext context, bool isDark) {
    final byUid = <String, PostModel>{};
    for (final post in _posts) {
      if (post.authorUid.isNotEmpty) {
        byUid.putIfAbsent(post.authorUid, () => post);
      }
    }
    if (byUid.isEmpty) return _buildEmptyTab(context);
    final people = byUid.values.toList();
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(
          horizontal: PostgramSpacing.screenPaddingHorizontal,
          vertical: PostgramSpacing.space2,
        ),
        itemCount: people.length,
        itemBuilder: (context, index) {
          final post = people[index];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AvatarWidget(
              photoUrl: post.authorPhotoUrl,
              name: post.authorDisplayName,
              radius: 22,
            ),
            title: Text(
              post.displayNameOrUsername,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: post.authorUsername.isNotEmpty
                ? Text('@${post.authorUsername}')
                : null,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/profile/${post.authorUid}'),
          );
        },
      ),
    );
  }

  Widget _buildHashtagBanner(BuildContext context, bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
        vertical: PostgramSpacing.space3,
      ),
      padding: const EdgeInsets.all(PostgramSpacing.space4),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space4),
        border: Border.all(color: context.palette.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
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
                      '#${_topic.name}',
                      style: PostgramTypography.heading2Style(
                        context,
                        color: isDark
                            ? context.palette.card
                            : context.palette.textPrimary,
                      ).copyWith(fontWeight: PostgramTypography.weightBold),
                    ),
                    const SizedBox(height: PostgramSpacing.space1),
                    Text(
                      _topic.description,
                      style: PostgramTypography.bodyStyle(
                        context,
                        color: context.palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: PostgramSpacing.space3),
                    Row(
                      children: [
                        Icon(
                          Icons.post_add_rounded,
                          size: PostgramIcons.sm,
                          color: context.palette.brand,
                        ),
                        const SizedBox(width: PostgramSpacing.space1),
                        Text(
                          '${_formatNumber(_topic.postCount)} Posts',
                          style: PostgramTypography.captionStyle(
                            context,
                            color: context.palette.textMuted,
                          ),
                        ),
                        const SizedBox(width: PostgramSpacing.space3),
                        Icon(
                          Icons.people_rounded,
                          size: PostgramIcons.sm,
                          color: context.palette.brand,
                        ),
                        const SizedBox(width: PostgramSpacing.space1),
                        Text(
                          '${_formatNumber(_topic.followerCount)} Following',
                          style: PostgramTypography.captionStyle(
                            context,
                            color: context.palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_topic.bannerImageUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(PostgramSpacing.space3),
                  child: Image.network(
                    _topic.bannerImageUrl!,
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
                ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space3),
          Container(
            width: double.infinity,
            height: 40,
            decoration: BoxDecoration(
              color: context.palette.brand,
              borderRadius: BorderRadius.circular(PostgramSpacing.space3),
              boxShadow: [
                BoxShadow(
                  color: context.palette.brand.withValues(alpha: 0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _toggleFollow,
                borderRadius: BorderRadius.circular(PostgramSpacing.space3),
                child: Center(
                  child: Text(
                    _isFollowing ? 'Following' : 'Follow Topic',
                    style: PostgramTypography.labelStyle(
                      context,
                      color: context.palette.card,
                    ).copyWith(fontWeight: PostgramTypography.weightBold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PostgramSpacing.screenPaddingHorizontal,
      ),
      child: Row(
        children: [
          _buildTabButton(context, isDark, HashtagTab.top, 'Top'),
          const SizedBox(width: PostgramSpacing.space4),
          _buildTabButton(context, isDark, HashtagTab.latest, 'Latest'),
          const SizedBox(width: PostgramSpacing.space4),
          _buildTabButton(context, isDark, HashtagTab.media, 'Media'),
          const SizedBox(width: PostgramSpacing.space4),
          _buildTabButton(context, isDark, HashtagTab.people, 'People'),
        ],
      ),
    );
  }

  Widget _buildTabButton(
    BuildContext context,
    bool isDark,
    HashtagTab tab,
    String label,
  ) {
    final isSelected = _selectedTab == tab;

    return GestureDetector(
      onTap: () => _selectTab(tab),
      child: Column(
        children: [
          Text(
            label,
            style:
                PostgramTypography.labelStyle(
                  context,
                  color: isSelected
                      ? context.palette.brand
                      : (context.palette.textMuted),
                ).copyWith(
                  fontWeight: isSelected
                      ? PostgramTypography.weightBold
                      : PostgramTypography.weightRegular,
                ),
          ),
          const SizedBox(height: PostgramSpacing.space1),
          if (isSelected)
            Container(
              height: 2,
              width: 40,
              decoration: BoxDecoration(
                color: context.palette.brand,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          if (!isSelected)
            Container(height: 2, width: 40, color: Colors.transparent),
        ],
      ),
    );
  }

  Widget _buildPostCard(BuildContext context, bool isDark, PostModel post) {
    return Container(
      margin: const EdgeInsets.only(bottom: PostgramSpacing.space3),
      padding: const EdgeInsets.all(PostgramSpacing.space3),
      decoration: BoxDecoration(
        color: isDark ? context.palette.surface : context.palette.card,
        borderRadius: BorderRadius.circular(PostgramSpacing.space3),
        border: Border.all(color: context.palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // User info
          Row(
            children: [
              AvatarWidget(
                photoUrl: post.authorPhotoUrl,
                name: post.authorDisplayName,
                radius: 20,
              ),
              const SizedBox(width: PostgramSpacing.space2),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        post.displayNameOrUsername,
                        style: PostgramTypography.labelStyle(
                          context,
                          color: isDark
                              ? context.palette.card
                              : context.palette.textPrimary,
                        ).copyWith(fontWeight: PostgramTypography.weightBold),
                      ),
                      if (post.authorIsVerified)
                        Icon(
                          Icons.check_circle_rounded,
                          size: PostgramIcons.xs,
                          color: context.palette.brand,
                        ),
                    ],
                  ),
                  Text(
                    _formatTimeAgo(post.createdAt),
                    style: PostgramTypography.captionStyle(
                      context,
                      color: context.palette.textMuted,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: PostgramIcons.sm,
                  color: context.palette.textMuted,
                ),
                onPressed: () => copyShareLink(context, '/post/${post.id}'),
              ),
            ],
          ),
          const SizedBox(height: PostgramSpacing.space2),

          // Post content
          PostText(
            post.content,
            style: PostgramTypography.bodyStyle(
              context,
              color: isDark
                  ? context.palette.card
                  : context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: PostgramSpacing.space2),

          // Hashtags
          Wrap(
            spacing: PostgramSpacing.space2,
            children: post.hashtags.map((hashtag) {
              return Text(
                '#$hashtag',
                style: PostgramTypography.labelStyle(
                  context,
                  color: context.palette.brand,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: PostgramSpacing.space3),

          // Media
          if (post.mediaUrls.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(PostgramSpacing.space3),
              child: Image.network(
                post.mediaUrls.first,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 200,
                    color: isDark
                        ? context.palette.surface
                        : context.palette.subtle,
                    child: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.palette.brand,
                        ),
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: isDark
                      ? context.palette.surface
                      : context.palette.subtle,
                ),
              ),
            ),
          if (post.mediaUrls.isNotEmpty)
            const SizedBox(height: PostgramSpacing.space3),

          // Engagement stats
          Row(
            children: [
              _buildEngagementButton(
                context,
                isDark,
                Icons.favorite_border_rounded,
                post.likesCount,
              ),
              const SizedBox(width: PostgramSpacing.space3),
              _buildEngagementButton(
                context,
                isDark,
                Icons.chat_bubble_outline_rounded,
                post.commentsCount,
              ),
              const SizedBox(width: PostgramSpacing.space3),
              _buildEngagementButton(
                context,
                isDark,
                Icons.cached_rounded,
                post.repostsCount,
              ),
              const SizedBox(width: PostgramSpacing.space3),
              _buildEngagementButton(
                context,
                isDark,
                Icons.remove_red_eye_rounded,
                post.viewsCount,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEngagementButton(
    BuildContext context,
    bool isDark,
    IconData icon,
    int count,
  ) {
    return Row(
      children: [
        Icon(icon, size: PostgramIcons.sm, color: context.palette.textMuted),
        const SizedBox(width: PostgramSpacing.space1),
        Text(
          _formatNumber(count),
          style: PostgramTypography.captionStyle(
            context,
            color: context.palette.textMuted,
          ),
        ),
      ],
    );
  }
}
