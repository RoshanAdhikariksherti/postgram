import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/hashtags/repositories/hashtag_repository.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';

/// Realtime-backed hashtag/topic detail. No sample posts or fabricated counts.
class TopicDetailScreen extends ConsumerStatefulWidget {
  const TopicDetailScreen({
    super.key,
    required this.topicName,
    this.bannerDescription,
    this.postCount,
    this.followerCount,
  });

  final String topicName;
  final String? bannerDescription;
  final String? postCount;
  final String? followerCount;

  @override
  ConsumerState<TopicDetailScreen> createState() => _TopicDetailScreenState();
}

class _TopicDetailScreenState extends ConsumerState<TopicDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<PostModel> _posts = const [];
  bool _loading = true;
  bool _following = false;
  String? _error;
  String? _uid;

  String get _tag => widget.topicName.toLowerCase().replaceAll('#', '').trim();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this)..addListener(_onTabChanged);
    _uid = ref.read(authRepositoryProvider).currentUser?.uid;
    _load();
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabs.indexIsChanging) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(hashtagRepositoryProvider);
      final posts = await repository.getPostsForHashtag(
        hashtag: _tag,
        sortBy: _tabs.index == 0 ? 'trending' : 'latest',
        limit: 40,
      );
      final uid = _uid;
      final following = uid == null
          ? false
          : await repository.isFollowingHashtag(_tag, uid);
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _following = following;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _toggleFollow() async {
    final uid = _uid;
    if (uid == null) {
      context.go('/login');
      return;
    }
    final wasFollowing = _following;
    setState(() => _following = !wasFollowing);
    try {
      final repository = ref.read(hashtagRepositoryProvider);
      if (wasFollowing) {
        await repository.unfollowHashtag(_tag, uid);
      } else {
        await repository.followHashtag(_tag, uid);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _following = wasFollowing);
      _showMessage('Could not update hashtag follow: $error');
    }
  }

  Future<void> _share() async {
    await Clipboard.setData(
      ClipboardData(
        text: 'https://postgram.app/hashtag/${Uri.encodeComponent(_tag)}',
      ),
    );
    if (mounted) _showMessage('Hashtag link copied.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  int _count(PostModel post, String key, {String? legacy}) {
    final value =
        post.toMap()[key] ?? (legacy == null ? null : post.toMap()[legacy]);
    return value is num ? value.toInt() : 0;
  }

  DateTime _created(PostModel post) {
    final raw = post.createdAt;
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = _tabs.index;
    final posts = selectedTab == 2
        ? _posts
              .where(
                (post) => post.mediaUrls.isNotEmpty || post.videoUrl != null,
              )
              .toList()
        : _posts;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(
          child: Text(
            'Postgram',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _share,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            onPressed: _showTopicMenu,
            icon: const Icon(Icons.more_horiz_rounded),
          ),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(child: _topicBanner()),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TopicTabBarDelegate(
              TabBar(
                controller: _tabs,
                labelColor: context.palette.brand,
                unselectedLabelColor: context.palette.textSecondary,
                indicatorColor: context.palette.brand,
                tabs: const [
                  Tab(text: 'Top'),
                  Tab(text: 'Latest'),
                  Tab(text: 'Media'),
                  Tab(text: 'People'),
                ],
              ),
            ),
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _empty(
                icon: Icons.cloud_off_rounded,
                title: 'Could not load topic',
                subtitle: _error!,
                action: TextButton(
                  onPressed: _load,
                  child: const Text('Retry'),
                ),
              )
            : selectedTab == 3
            ? _peopleList(posts)
            : selectedTab == 2
            ? _mediaGrid(posts)
            : posts.isEmpty
            ? _empty(
                icon: Icons.tag_rounded,
                title: 'No posts for #$_tag yet',
                subtitle: 'Posts using this hashtag will appear here.',
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: posts.length,
                  itemBuilder: (context, index) => _postCard(posts[index]),
                ),
              ),
      ),
    );
  }

  Widget _topicBanner() => Container(
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        colors: [Color(0xFF26194B), Color(0xFF7246CC)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '#$_tag',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.bannerDescription?.trim().isNotEmpty == true
              ? widget.bannerDescription!
              : 'Discover posts and people using this hashtag.',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Text(
          '${_posts.length} posts',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _toggleFollow,
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.surface,
              foregroundColor: const Color(0xFF5424B8),
            ),
            child: Text(_following ? 'Following' : 'Follow Hashtag'),
          ),
        ),
      ],
    ),
  );

  Widget _postCard(PostModel post) {
    final media = post.mediaUrls.isNotEmpty
        ? post.mediaUrls.first
        : post.videoUrl;
    final date = _created(post);
    final age = DateTime.now().difference(date);
    final time = age.inDays > 0
        ? '${age.inDays}d'
        : age.inHours > 0
        ? '${age.inHours}h'
        : '${age.inMinutes.clamp(1, 59)}m';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: context.palette.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            context.push('/post/${Uri.encodeComponent(post.id)}', extra: post),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: post.authorPhotoUrl?.isNotEmpty == true
                        ? NetworkImage(post.authorPhotoUrl!)
                        : null,
                    child: post.authorPhotoUrl?.isNotEmpty == true
                        ? null
                        : Text(
                            post.authorDisplayName.isEmpty
                                ? '?'
                                : post.authorDisplayName[0].toUpperCase(),
                          ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.displayNameOrUsername,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          time,
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (post.authorIsVerified)
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF3978E8),
                      size: 16,
                    ),
                ],
              ),
              if (post.content.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    post.content,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (media?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(
                        media!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xFFEDEAF5),
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                '${_count(post, 'likesCount')} likes  ·  ${_count(post, 'commentsCount')} comments  ·  ${_count(post, 'repostsCount')} reposts',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mediaGrid(List<PostModel> posts) {
    final mediaPosts = posts
        .where((post) => post.mediaUrls.isNotEmpty || post.videoUrl != null)
        .toList();
    if (mediaPosts.isEmpty) {
      return _empty(
        icon: Icons.photo_library_outlined,
        title: 'No media yet',
        subtitle: 'Photo and video posts tagged #$_tag appear here.',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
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
          onTap: () => context.push(
            '/post/${Uri.encodeComponent(post.id)}',
            extra: post,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: Color(0xFFEDEAF5),
                child: Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _peopleList(List<PostModel> posts) {
    final byUid = <String, PostModel>{};
    for (final post in posts) {
      if (post.authorUid.isNotEmpty) {
        byUid.putIfAbsent(post.authorUid, () => post);
      }
    }
    if (byUid.isEmpty) {
      return _empty(
        icon: Icons.people_outline_rounded,
        title: 'No contributors yet',
        subtitle: 'People who post with #$_tag will appear here.',
      );
    }
    return ListView(
      children: [
        for (final post in byUid.values)
          ListTile(
            leading: CircleAvatar(
              backgroundImage: post.authorPhotoUrl?.isNotEmpty == true
                  ? NetworkImage(post.authorPhotoUrl!)
                  : null,
              child: post.authorPhotoUrl?.isNotEmpty == true
                  ? null
                  : Text(
                      post.authorDisplayName.isEmpty
                          ? '?'
                          : post.authorDisplayName[0].toUpperCase(),
                    ),
            ),
            title: Text(post.displayNameOrUsername),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () =>
                context.push('/profile/${Uri.encodeComponent(post.authorUid)}'),
          ),
      ],
    );
  }

  Widget _empty({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: context.palette.brand, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary),
          ),
          if (action != null) action,
        ],
      ),
    ),
  );

  void _showTopicMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.refresh_rounded),
              title: const Text('Refresh topic'),
              onTap: () {
                Navigator.pop(context);
                _load();
              },
            ),
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: const Text('Share hashtag'),
              onTap: () {
                Navigator.pop(context);
                _share();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _TopicTabBarDelegate(this.tabBar);
  final TabBar tabBar;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(color: context.palette.surface, child: tabBar);
  @override
  double get maxExtent => tabBar.preferredSize.height;
  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  bool shouldRebuild(covariant _TopicTabBarDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar;
}
