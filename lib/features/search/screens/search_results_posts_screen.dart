import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/features/search/providers/search_provider.dart';
import 'package:postgram/shared/utils/share_utils.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';

// ─────────────────────────────────────────────
// SEARCH RESULTS – POSTS TAB (a 50)
// ─────────────────────────────────────────────

class SearchResultsPostsScreen extends ConsumerStatefulWidget {
  final String query;
  const SearchResultsPostsScreen({super.key, this.query = 'Flutter'});

  @override
  ConsumerState<SearchResultsPostsScreen> createState() =>
      _SearchResultsPostsScreenState();
}

class _SearchResultsPostsScreenState extends ConsumerState<SearchResultsPostsScreen> {
  int _selectedTab = 3; // Posts tab index (Top, Latest, People, Posts)

  final List<String> _tabs = ['Top', 'Latest', 'People', 'Posts'];

  List<Map<String, dynamic>> get _posts {
    final results = ref.watch(searchResultsProvider);
    final posts = List.of(results?.posts ?? []);
    if (_selectedTab == 0) {
      posts.sort((a, b) => (b.likesCount + b.commentsCount + b.repostsCount)
          .compareTo(a.likesCount + a.commentsCount + a.repostsCount));
    } else if (_selectedTab == 1) {
      posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return posts.map((p) => {
      'id': p.id,
      'username': p.authorUsername,
      'displayName': p.authorDisplayName,
      'avatarUrl': p.authorPhotoUrl ?? '',
      'time': _relTime(p.createdAt),
      'caption': p.content,
      'imageUrl': p.mediaUrls.isNotEmpty ? p.mediaUrls.first : '',
      'likes': p.likesCount,
      'comments': p.commentsCount.toString(),
      'reposts': p.repostsCount.toString(),
      'likedByUids': p.likedByUids,
    }).toList();
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }

  void _openPost(String postId) {
    if (postId.isEmpty) return;
    context.push('/post/$postId');
  }

  final Map<String, bool> _likedOverrides = {};

  Future<void> _toggleLike(String postId, bool currentlyLiked) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      context.go('/login');
      return;
    }
    setState(() => _likedOverrides[postId] = !currentlyLiked);
    try {
      await ref.read(postRepositoryProvider).toggleLike(
            postId: postId,
            userId: uid,
          );
    } catch (_) {
      if (mounted) {
        setState(() => _likedOverrides[postId] = currentlyLiked);
      }
    }
  }
  final TextEditingController _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: context.palette.surface,
            elevation: 0.5,
            pinned: true,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded,
                  color: context.palette.textPrimary, size: 20),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/search'),
            ),
            title: Container(
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F0F9),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                readOnly: true,
                onTap: () => context.go('/search'),
                decoration: InputDecoration(
                  hintText: widget.query,
                  hintStyle: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon:
                      Icon(Icons.search, color: context.palette.textSecondary, size: 20),
                  suffixIcon:
                      Icon(Icons.close, color: context.palette.textSecondary, size: 18),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            actions: [
              GestureDetector(
                onTap: () => context.go('/search'),
                child: Container(
                  margin: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE0DAF0)),
                    color: context.palette.surface,
                  ),
                  child: const Icon(Icons.tune, color: primaryViolet, size: 18),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(44),
              child: Row(
                children: List.generate(_tabs.length, (index) {
                  final isSelected = index == _selectedTab;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = index),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color:
                              isSelected ? primaryViolet : Colors.transparent,
                          borderRadius:
                              isSelected ? BorderRadius.circular(8) : null,
                        ),
                        margin: isSelected
                            ? const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 6)
                            : EdgeInsets.zero,
                        child: Center(
                          child: Text(
                            _tabs[index],
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF8E88A0),
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final post = _posts[index];
                final postId = post['id'] as String;
                final uid = ref.read(authRepositoryProvider).currentUser?.uid;
                final likedByUids = post['likedByUids'] as List<String>;
                final serverLiked = uid != null && likedByUids.contains(uid);
                final isLiked = _likedOverrides[postId] ?? serverLiked;
                final baseLikes = post['likes'] as int;
                final displayLikes = baseLikes +
                    (isLiked == serverLiked ? 0 : (isLiked ? 1 : -1));

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFFECE6F8),
                              backgroundImage:
                                  (post['avatarUrl'] as String).isNotEmpty
                                      ? NetworkImage(
                                          post['avatarUrl'] as String)
                                      : null,
                              child: (post['avatarUrl'] as String).isNotEmpty
                                  ? null
                                  : Text(
                                      (post['displayName'] as String)
                                              .isNotEmpty
                                          ? (post['displayName'] as String)
                                              .substring(0, 1)
                                          : '?',
                                      style: const TextStyle(
                                        color: primaryViolet,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        post['username'] as String,
                                        style: TextStyle(
                                          color: context.palette.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.verified,
                                          color: primaryViolet, size: 14),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      Text(
                                        '${post['displayName']} · ${post['time']}',
                                        style: TextStyle(
                                            color: context.palette.textSecondary, fontSize: 12),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(Icons.public,
                                          size: 12, color: context.palette.textSecondary),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => copyShareLink(context, '/post/$postId'),
                              child: Icon(Icons.more_horiz, color: context.palette.textSecondary),
                            ),
                          ],
                        ),
                      ),

                      // Body text
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          post['caption'] as String,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),

                      // Image
                      if ((post['imageUrl'] as String).isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          height: 180,
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: context.palette.surface,
                            borderRadius: BorderRadius.circular(12),
                            image: DecorationImage(
                              image: NetworkImage(post['imageUrl'] as String),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ],

                      // Engagement row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                        child: Row(
                          children: [
                            _engagementBtn(
                              icon: isLiked
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: isLiked ? Colors.red : context.palette.textSecondary,
                              label: '${displayLikes < 0 ? 0 : displayLikes}',
                              onTap: () => _toggleLike(postId, isLiked),
                            ),
                            const SizedBox(width: 16),
                            _engagementBtn(
                              icon: Icons.chat_bubble_outline,
                              color: context.palette.textSecondary,
                              label: '${post['comments']}',
                              onTap: () => _openPost(post['id'] as String),
                            ),
                            const SizedBox(width: 16),
                            _engagementBtn(
                              icon: Icons.repeat_rounded,
                              color: context.palette.textSecondary,
                              label: '${post['reposts']}',
                              onTap: () => _openPost(post['id'] as String),
                            ),
                            const SizedBox(width: 16),
                            _engagementBtn(
                              icon: Icons.share_outlined,
                              color: context.palette.textSecondary,
                              label: '',
                              onTap: () => _openPost(post['id'] as String),
                            ),
                          ],
                        ),
                      ),

                      // Comment input bar
                      GestureDetector(
                        onTap: () => _openPost(postId),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        height: 38,
                        decoration: BoxDecoration(
                          color: context.palette.background,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE6E0F4)),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(width: 14),
                            Text(
                              'Aa',
                              style: TextStyle(color: context.palette.textSecondary, fontSize: 13),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Add a comment...',
                                style:
                                    TextStyle(color: context.palette.textSecondary, fontSize: 13),
                              ),
                            ),
                            Icon(Icons.camera_alt_outlined,
                                color: context.palette.textSecondary, size: 18),
                            const SizedBox(width: 10),
                            Icon(Icons.emoji_emotions_outlined,
                                color: context.palette.textSecondary, size: 18),
                            const SizedBox(width: 10),
                          ],
                        ),
                        ),
                      ),
                    ],
                  ),
                );
              },
              childCount: _posts.length,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }

  Widget _engagementBtn({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
