import 'package:flutter/material.dart';
import 'package:postgram/core/widgets/app_logo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';
import 'package:postgram/features/search/models/search_models.dart';
import 'package:postgram/features/search/providers/search_provider.dart';
import 'package:postgram/core/theme/design_tokens.dart';

// ─────────────────────────────────────────────
// RECENT SEARCHES SCREEN
// Real on-device history from the shared search notifier (RecentSearchStore).
// Items are grouped by the kind of query the user actually searched.
// ─────────────────────────────────────────────

enum _SearchItemType { person, hashtag, query }

_SearchItemType _typeOf(String query) {
  final q = query.trim();
  if (q.startsWith('@')) return _SearchItemType.person;
  if (q.startsWith('#')) return _SearchItemType.hashtag;
  return _SearchItemType.query;
}

String _relTime(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${time.day}/${time.month}/${time.year}';
}

class RecentSearchesScreen extends ConsumerStatefulWidget {
  const RecentSearchesScreen({super.key});

  @override
  ConsumerState<RecentSearchesScreen> createState() =>
      _RecentSearchesScreenState();
}

class _RecentSearchesScreenState extends ConsumerState<RecentSearchesScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSearch(String query) {
    final notifier = ref.read(searchNotifierProvider.notifier);
    notifier.setQuery(query);
    notifier.search(query: query);
    context.go('/search');
  }

  @override
  Widget build(BuildContext context) {
    const primaryViolet = Color(0xFF6425ED);

    final searches = ref.watch(recentSearchesProvider);
    final people =
        searches.where((s) => _typeOf(s.query) == _SearchItemType.person);
    final hashtags =
        searches.where((s) => _typeOf(s.query) == _SearchItemType.hashtag);
    final others =
        searches.where((s) => _typeOf(s.query) == _SearchItemType.query);

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: context.palette.textPrimary, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: AppBarTitleWithLogo(child: Text(
          'Recent Searches',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        )),
        centerTitle: true,
        actions: [
          if (searches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: TextButton(
                onPressed: () =>
                    ref.read(searchNotifierProvider.notifier).clearRecentSearches(),
                child: const Text(
                  'Clear All',
                  style: TextStyle(
                    color: primaryViolet,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            // Search bar
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                onSubmitted: (q) {
                  if (q.trim().isNotEmpty) _openSearch(q.trim());
                },
                decoration: InputDecoration(
                  hintText: 'Search again...',
                  hintStyle:
                      TextStyle(color: context.palette.textSecondary, fontSize: 15),
                  prefixIcon: Icon(Icons.search,
                      color: context.palette.textSecondary, size: 22),
                  suffixIcon: const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: Icon(Icons.mic_outlined,
                        color: primaryViolet, size: 22),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 20),

            if (searches.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Column(
                  children: [
                    Icon(Icons.search_off_rounded,
                        size: 48, color: context.palette.textSecondary),
                    const SizedBox(height: 12),
                    Text(
                      'No recent searches yet',
                      style:
                          TextStyle(color: context.palette.textSecondary, fontSize: 15),
                    ),
                  ],
                ),
              )
            else ...[
              _buildSection(context,
                  label: 'People', items: people.toList()),
              const SizedBox(height: 14),
              _buildSection(context,
                  label: 'Hashtags', items: hashtags.toList()),
              const SizedBox(height: 14),
              _buildSection(context,
                  label: 'Searches', items: others.toList()),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 0),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String label,
    required List<RecentSearch> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              label,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF0EDF9)),
          ...items.map((item) {
            final type = _typeOf(item.query);
            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              onTap: () => _openSearch(item.query),
              leading: _buildItemIcon(type),
              title: Text(
                item.query,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                _subtitleOf(type),
                style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.access_time, size: 13, color: context.palette.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    _relTime(item.timestamp),
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => ref
                        .read(searchNotifierProvider.notifier)
                        .removeRecentSearch(item.query),
                    child: Icon(Icons.close, size: 18, color: context.palette.textSecondary),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  String _subtitleOf(_SearchItemType type) {
    switch (type) {
      case _SearchItemType.person:
        return 'People';
      case _SearchItemType.hashtag:
        return 'Hashtag';
      case _SearchItemType.query:
        return 'Search';
    }
  }

  Widget _buildItemIcon(_SearchItemType type) {
    const primaryViolet = Color(0xFF6425ED);
    switch (type) {
      case _SearchItemType.person:
        return const CircleAvatar(
          radius: 22,
          backgroundColor: Color(0xFFECE6F8),
          child: Icon(Icons.person, color: primaryViolet, size: 22),
        );
      case _SearchItemType.hashtag:
        return const CircleAvatar(
          radius: 22,
          backgroundColor: Color(0xFFECE6F8),
          child: Text('#',
              style: TextStyle(
                  color: primaryViolet,
                  fontSize: 20,
                  fontWeight: FontWeight.w700)),
        );
      case _SearchItemType.query:
        return const CircleAvatar(
          radius: 22,
          backgroundColor: Color(0xFFECE6F8),
          child: Icon(Icons.search, color: primaryViolet, size: 20),
        );
    }
  }
}
