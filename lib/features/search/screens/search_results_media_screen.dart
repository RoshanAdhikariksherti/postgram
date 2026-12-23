import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/search/providers/search_provider.dart';
import 'package:postgram/features/search/models/search_models.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

// ─────────────────────────────────────────────
// SEARCH RESULTS – MEDIA TAB (a 48)
// Real query results: media posts returned by the shared search notifier.
// ─────────────────────────────────────────────

class SearchResultsMediaScreen extends ConsumerStatefulWidget {
  final String query;
  const SearchResultsMediaScreen({
    super.key,
    this.query = 'Mountain Photography',
  });

  @override
  ConsumerState<SearchResultsMediaScreen> createState() =>
      _SearchResultsMediaScreenState();
}

class _SearchResultsMediaScreenState
    extends ConsumerState<SearchResultsMediaScreen> {
  int _selectedTab = 4; // Media tab index

  final List<String> _tabs = ['Top', 'People', 'Posts', 'Hashtags', 'Media'];

  @override
  void initState() {
    super.initState();
    // Self-contained deep link: run a media search for the incoming query.
    Future.microtask(() {
      final notifier = ref.read(searchNotifierProvider.notifier);
      notifier.setQuery(widget.query);
      notifier.setSelectedFilter(SearchFilterType.media);
    });
  }

  String _relTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }

  // Best-effort thumbnail for a media post (first image, else empty for a
  // video/placeholder tile).
  String _thumbnailOf(PostModel post) {
    if (post.mediaUrls.isNotEmpty) return post.mediaUrls.first;
    return '';
  }

  String? _badgeTypeOf(PostModel post) {
    if (post.videoUrl != null && post.videoUrl!.isNotEmpty) return 'video';
    if (post.mediaUrls.length > 1) return 'gallery';
    return null;
  }

  String? _badgeOf(PostModel post) {
    if (_badgeTypeOf(post) == 'gallery') return '${post.mediaUrls.length}';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);

    final results = ref.watch(searchResultsProvider);
    final posts = results?.posts ?? <PostModel>[];
    final isLoading = ref.watch(isSearchLoadingProvider);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: context.palette.surface,
            elevation: 0,
            pinned: true,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: context.palette.textPrimary,
                size: 20,
              ),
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
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: context.palette.textSecondary,
                    size: 20,
                  ),
                  suffixIcon: Icon(
                    Icons.close,
                    color: context.palette.textSecondary,
                    size: 18,
                  ),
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
                      onTap: () {
                        if (index == 2) {
                          context.push('/search-results-posts', extra: widget.query);
                        } else if (index == 3) {
                          context.push('/search-hashtags-dark', extra: widget.query);
                        } else if (index == 0 || index == 1) {
                          context.go('/search');
                        } else {
                          setState(() => _selectedTab = index);
                        }
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: isSelected
                                  ? primaryViolet
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _tabs[index],
                            style: TextStyle(
                              color: isSelected
                                  ? primaryViolet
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
          if (isLoading && posts.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: primaryViolet),
              ),
            )
          else if (posts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No media found for "${widget.query}"',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(2),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                  childAspectRatio: 0.75,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final post = posts[index];
                  final thumb = _thumbnailOf(post);
                  final badgeType = _badgeTypeOf(post);
                  final badge = _badgeOf(post);

                  return GestureDetector(
                    onTap: () => context.push('/post/${post.id}'),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: thumb.isNotEmpty
                              ? Image.network(
                                  thumb,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: const Color(0xFFECE6F8),
                                    child: Icon(
                                      Icons.broken_image,
                                      color: context.palette.textSecondary,
                                    ),
                                  ),
                                )
                              : Container(
                                  color: context.palette.textPrimary,
                                  child: Icon(
                                    badgeType == 'video'
                                        ? Icons.play_circle_outline
                                        : Icons.image_outlined,
                                    color: Colors.white54,
                                    size: 32,
                                  ),
                                ),
                        ),
                        // gallery / video badge (top right)
                        if (badgeType != null)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: context.palette.textSecondary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    badgeType == 'video'
                                        ? Icons.play_arrow_rounded
                                        : Icons.photo_library_outlined,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  if (badge != null) ...[
                                    const SizedBox(width: 3),
                                    Text(
                                      badge,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),

                        // User info (bottom)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [Colors.black87, Colors.transparent],
                              ),
                            ),
                            padding: const EdgeInsets.fromLTRB(6, 16, 6, 6),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 10,
                                  backgroundColor: const Color(0xFF6425ED),
                                  backgroundImage:
                                      (post.authorPhotoUrl ?? '').isNotEmpty
                                      ? NetworkImage(post.authorPhotoUrl!)
                                      : null,
                                  child: (post.authorPhotoUrl ?? '').isNotEmpty
                                      ? null
                                      : const Icon(
                                          Icons.person,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        post.displayNameOrUsername,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        _relTime(post.createdAt),
                                        style: const TextStyle(
                                          color: Color(0xFFCDCAD9),
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }, childCount: posts.length),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }
}
