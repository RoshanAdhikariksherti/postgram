import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/search/models/search_models.dart';
import 'package:postgram/features/search/providers/search_provider.dart';
import 'package:postgram/core/theme/design_tokens.dart';

// ─────────────────────────────────────────────
// SEARCH HASHTAGS DARK SCREEN (a 49.png)
// Real hashtag results from the shared search notifier.
// ─────────────────────────────────────────────

class SearchHashtagsDarkScreen extends ConsumerStatefulWidget {
  final String query;
  const SearchHashtagsDarkScreen({super.key, this.query = '#Travel'});

  @override
  ConsumerState<SearchHashtagsDarkScreen> createState() =>
      _SearchHashtagsDarkScreenState();
}

class _SearchHashtagsDarkScreenState
    extends ConsumerState<SearchHashtagsDarkScreen> {
  int _selectedTab = 2; // Hashtags tab
  final List<String> _tabs = ['Top', 'Latest', 'Hashtags'];
  final Set<String> _following = {};

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M posts';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K posts';
    return '$n posts';
  }

  List<PopularHashtag> _visibleHashtags(SearchResults? results) {
    final all = results?.hashtags ?? <PopularHashtag>[];
    final q = widget.query.replaceAll('#', '').toLowerCase();
    final matched =
        all.where((h) => h.tag.toLowerCase().contains(q)).toList();
    return matched.isNotEmpty ? matched : all;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final darkBg = p.background;
    final cardBg = p.card;
    final primaryViolet = p.brand;
    final lightText = p.textPrimary;

    final results = ref.watch(searchResultsProvider);
    final hashtags = _visibleHashtags(results);

    return Scaffold(
      backgroundColor: darkBg,
      bottomNavigationBar: const PostgramNavHost(activeIndex: 1),
      body: CustomScrollView(
        slivers: [
          // Dark Header
          SliverAppBar(
            backgroundColor: darkBg,
            elevation: 0,
            pinned: true,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded,
                  color: lightText, size: 20),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/search'),
            ),
            title: Container(
              height: 42,
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                readOnly: true,
                onTap: () => context.go('/search'),
                style: TextStyle(color: lightText),
                decoration: InputDecoration(
                  hintText: widget.query,
                  hintStyle: TextStyle(color: lightText, fontSize: 15),
                  prefixIcon:
                      Icon(Icons.search, color: context.palette.textMuted, size: 20),
                  suffixIcon:
                      Icon(Icons.cancel, color: context.palette.textMuted, size: 18),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.border),
                  color: p.subtle,
                ),
                child: Icon(Icons.tune, color: lightText, size: 18),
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
                          border: Border(
                            bottom: BorderSide(
                              color: isSelected
                                  ? primaryViolet
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _tabs[index],
                            style: TextStyle(
                              color: isSelected ? lightText : context.palette.textMuted,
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

          // List of hashtag cards (real)
          if (hashtags.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.tag, size: 56, color: context.palette.textMuted),
                    const SizedBox(height: 12),
                    Text('No hashtags found',
                        style: TextStyle(color: lightText, fontSize: 15)),
                    const SizedBox(height: 6),
                    Text('Try a different search',
                        style: TextStyle(color: context.palette.textMuted, fontSize: 12)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final tag = hashtags[index].tag;
                    final isFollowing = _following.contains(tag);
                    final isTrending = index < 3;
                    final related = hashtags
                        .where((h) => h.tag != tag)
                        .take(3)
                        .map((h) => '#${h.tag}')
                        .join('  ');

                    return GestureDetector(
                      onTap: () => context.push('/hashtag/$tag'),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border:
                              Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row with cover, tag, trending and follow
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Cover tile (deterministic gradient)
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    gradient: LinearGradient(
                                      colors: [
                                        primaryViolet.withValues(alpha: 0.9),
                                        p.link
                                            .withValues(alpha: 0.7),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  child: const Center(
                                    child: Icon(Icons.tag,
                                        color: Colors.white, size: 28),
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Tag details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '#$tag',
                                        style: TextStyle(
                                          color: lightText,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Text(
                                            _fmtCount(
                                                hashtags[index].postCount),
                                            style: TextStyle(
                                                color: context.palette.textMuted,
                                                fontSize: 12),
                                          ),
                                          const SizedBox(width: 6),
                                          if (isTrending)
                                            Container(
                                              padding: const EdgeInsets
                                                  .symmetric(
                                                  horizontal: 6,
                                                  vertical: 2),
                                              decoration: BoxDecoration(
                                                color: p.brand
                                                    .withValues(alpha: 0.25),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Row(
                                                children: [
                                                  Icon(Icons.trending_up,
                                                      size: 12,
                                                      color: Color(
                                                          0xFFC4B5FD)),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'Trending',
                                                    style: TextStyle(
                                                      color:
                                                          Color(0xFFC4B5FD),
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        related.isNotEmpty
                                            ? 'Related topics: $related'
                                            : 'Explore posts with #$tag',
                                        style: TextStyle(
                                            color: p.textMuted,
                                            fontSize: 11),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),

                                // Follow button & menu
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Icon(Icons.more_horiz,
                                        color: context.palette.textMuted, size: 18),
                                    const SizedBox(height: 10),
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          if (isFollowing) {
                                            _following.remove(tag);
                                          } else {
                                            _following.add(tag);
                                          }
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(16),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isFollowing
                                              ? p.hover
                                              : primaryViolet,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Text(
                                          isFollowing ? 'Following' : 'Follow',
                                          style: TextStyle(
                                            color: isFollowing
                                                ? lightText
                                                : Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: hashtags.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
