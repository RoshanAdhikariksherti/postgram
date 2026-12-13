import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/shared/models/post_model.dart';
import 'package:postgram/core/design_system/components/postgram_nav_bar.dart';

import '../models/search_models.dart';
import '../providers/search_provider.dart';
import '../repositories/search_repository.dart';
import '../widgets/widgets.dart';
import 'package:postgram/core/theme/design_tokens.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(searchNotifierProvider.notifier).initialize();
      }
    });
    _searchFocusNode.requestFocus();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    final notifier = ref.read(searchNotifierProvider.notifier);
    notifier.setQuery(query);
    _debounce?.cancel();
    if (normalizeSearchQuery(query).isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) notifier.search(query: query);
    });
  }

  void _onSubmitted(String query) {
    _debounce?.cancel();
    final notifier = ref.read(searchNotifierProvider.notifier);
    notifier.setQuery(query);
    if (normalizeSearchQuery(query).isEmpty) return;
    notifier.addRecentSearch(query);
    notifier.search(query: query);
    _searchFocusNode.unfocus();
  }

  void _onClearQuery() {
    _debounce?.cancel();
    _searchController.clear();
    ref.read(searchNotifierProvider.notifier).setQuery('');
  }

  void _onCancel() {
    context.pop();
  }

  void _onFilterSelected(SearchFilterType filter) {
    ref.read(searchNotifierProvider.notifier).setSelectedFilter(filter);
  }

  void _openQuery(String query, {SearchFilterType? filter}) {
    _debounce?.cancel();
    _searchController.text = query;
    final notifier = ref.read(searchNotifierProvider.notifier);
    notifier.setQuery(query);
    notifier.addRecentSearch(query);
    notifier.setSelectedFilter(
      filter ?? ref.read(searchNotifierProvider).selectedFilter,
    );
  }

  void _onRemoveRecentSearch(String query) {
    ref.read(searchNotifierProvider.notifier).removeRecentSearch(query);
  }

  void _onClearAllRecent() {
    ref.read(searchNotifierProvider.notifier).clearRecentSearches();
  }

  Future<void> _onFollowAccount(RecommendedAccount account) async {
    await ref.read(searchNotifierProvider.notifier).toggleFollow(account);
  }

  Future<void> _onJoinCommunity(Community community) async {
    await ref.read(searchNotifierProvider.notifier).toggleMembership(community);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchNotifierProvider);
    final hasQuery = normalizeSearchQuery(state.query).isNotEmpty;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: context.palette.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: context.palette.textPrimary,
            size: 24,
          ),
          onPressed: _onCancel,
        ),
        title: PostgramSearchBar(
          controller: _searchController,
          hintText: 'Search Postgram',
          onChanged: _onQueryChanged,
          onSubmitted: _onSubmitted,
          onClear: _onClearQuery,
        ),
        actions: [
          TextButton(
            onPressed: _onCancel,
            child: Text(
              'Cancel',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: context.palette.brand,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: DesignTokens.space2),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: DesignTokens.space2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: SearchFilterType.values.map((filter) {
                return Expanded(
                  child: _FilterTile(
                    filter: filter,
                    isSelected: filter == state.selectedFilter,
                    onTap: () => _onFilterSelected(filter),
                  ),
                );
              }).toList(),
            ),
          ),
          if (state.actionError != null)
            _StatusBanner(
              message: state.actionError!,
              isError: true,
              onDismiss: () =>
                  ref.read(searchNotifierProvider.notifier).clearActionError(),
            ),
          if (!hasQuery && state.discoveryError != null)
            _StatusBanner(
              message: state.discoveryError!,
              isError: true,
              onRetry: () =>
                  ref.read(searchNotifierProvider.notifier).loadDiscovery(),
            ),
          Expanded(
            child: hasQuery
                ? _buildActiveSearch(state)
                : _buildDiscovery(state),
          ),
        ],
      ),
      bottomNavigationBar: const PostgramNavHost(activeIndex: 1),
    );
  }

  Widget _buildActiveSearch(SearchState state) {
    final results = state.searchResults;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space4,
        DesignTokens.space3,
        DesignTokens.space4,
        DesignTokens.space6,
      ),
      children: [
        Text(
          'Results for "${state.query.trim()}"',
          style: Theme.of(context).textTheme.titleMedium,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: DesignTokens.space1),
        Text(
          _filterHint(state.selectedFilter),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: DesignTokens.space3),
        if (state.isSearchLoading)
          const Padding(
            padding: EdgeInsets.all(DesignTokens.space6),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.searchError != null)
          _MessageState(
            icon: Icons.error_outline,
            title: 'Search unavailable',
            message: state.searchError!,
            actionLabel: 'Try again',
            onAction: () => ref.read(searchNotifierProvider.notifier).search(),
          )
        else if (results == null || results.isEmpty)
          _MessageState(
            icon: Icons.search_off_rounded,
            title: 'No ${state.selectedFilter.label.toLowerCase()} found',
            message: _emptySearchMessage(state.selectedFilter),
          )
        else ...[
          Text(
            '${results.length} ${results.length == 1 ? 'result' : 'results'}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: DesignTokens.space2),
          ..._buildResultItems(state, results),
          if (state.selectedFilter == SearchFilterType.hashtags &&
              results.hashtagCountsFromRecentPosts)
            Padding(
              padding: const EdgeInsets.only(top: DesignTokens.space3),
              child: Text(
                'Counts reflect matching posts in the latest 30 posts because '
                'hashtag catalog data is unavailable.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (state.selectedFilter == SearchFilterType.communities)
            Padding(
              padding: const EdgeInsets.only(top: DesignTokens.space3),
              child: Text(
                'Channels are read-only in search. Group and community actions '
                'update your membership.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _buildResultItems(SearchState state, SearchResults results) {
    switch (state.selectedFilter) {
      case SearchFilterType.people:
        return results.accounts
            .map(
              (account) => RecommendedAccountItem(
                account: account,
                isPending: state.pendingFollowUids.contains(account.uid),
                onFollow: () => _onFollowAccount(account),
              ),
            )
            .toList();
      case SearchFilterType.posts:
      case SearchFilterType.media:
        return results.posts
            .map(
              (post) => _PostSearchResult(
                post: post,
                onTap: () => context.push('/post/${post.id}', extra: post),
              ),
            )
            .toList();
      case SearchFilterType.hashtags:
        return results.hashtags
            .map(
              (hashtag) => PopularHashtagItem(
                hashtag: hashtag,
                onTap: () => _openQuery(
                  '#${hashtag.tag}',
                  filter: SearchFilterType.posts,
                ),
              ),
            )
            .toList();
      case SearchFilterType.communities:
        return results.communities
            .map(
              (community) => RecommendedCommunityItem(
                community: community,
                isPending: state.pendingMembershipIds.contains(community.id),
                onJoin: community.canToggleMembership
                    ? () => _onJoinCommunity(community)
                    : null,
              ),
            )
            .toList();
    }
  }

  String _filterHint(SearchFilterType filter) {
    switch (filter) {
      case SearchFilterType.people:
        return 'Username prefix search';
      case SearchFilterType.posts:
        return 'Searches the latest 30 posts';
      case SearchFilterType.hashtags:
        return 'Hashtag catalog and recent-post matches';
      case SearchFilterType.media:
        return 'Media posts within the latest 30 posts';
      case SearchFilterType.communities:
        return 'Recent groups, channels and communities';
    }
  }

  String _emptySearchMessage(SearchFilterType filter) {
    switch (filter) {
      case SearchFilterType.people:
        return 'Try a different username prefix.';
      case SearchFilterType.posts:
      case SearchFilterType.media:
        return 'Try another term. Post search is limited to the latest 30 posts.';
      case SearchFilterType.hashtags:
        return 'Try another hashtag prefix.';
      case SearchFilterType.communities:
        return 'Try another group, channel or community name.';
    }
  }

  Widget _buildDiscovery(SearchState state) {
    final hasDiscoveryData = state.recentSearches.isNotEmpty;
    if (state.isDiscoveryLoading && !hasDiscoveryData) {
      return const Center(child: CircularProgressIndicator());
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.space2,
        DesignTokens.space3,
        DesignTokens.space2,
        DesignTokens.space6,
      ),
      child: _buildRecentSearchesSection(state.recentSearches),
    );
  }

  Widget _buildRecentSearchesSection(List<RecentSearch> searches) {
    if (searches.isEmpty) return const SizedBox.shrink();
    return _SectionContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchSectionHeader(
            title: 'Recent Searches',
            onSeeMore: _onClearAllRecent,
            seeMoreText: 'Clear all',
          ),
          ...searches.map(
            (search) => RecentSearchItem(
              search: search,
              onTap: () => _openQuery(search.query),
              onRemove: () => _onRemoveRecentSearch(search.query),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionContainer extends StatelessWidget {
  final Widget child;

  const _SectionContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
      ),
      child: child,
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String message;
  final bool isError;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  const _StatusBanner({
    required this.message,
    required this.isError,
    this.onRetry,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(
        horizontal: DesignTokens.space4,
        vertical: DesignTokens.space2,
      ),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Dismiss',
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 18),
            ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(DesignTokens.space6),
      child: Column(
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: DesignTokens.space3),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: DesignTokens.space2),
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: DesignTokens.space3),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _PostSearchResult extends StatelessWidget {
  final PostModel post;
  final VoidCallback onTap;

  const _PostSearchResult({required this.post, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: DesignTokens.space3),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundImage: post.authorPhotoUrl != null
                        ? NetworkImage(post.authorPhotoUrl!)
                        : null,
                    child: post.authorPhotoUrl == null
                        ? const Icon(Icons.person_outline)
                        : null,
                  ),
                  const SizedBox(width: DesignTokens.space3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.displayNameOrUsername,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _formatDate(post.createdAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (post.content.isNotEmpty) ...[
                const SizedBox(height: DesignTokens.space3),
                Text(
                  post.content,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (post.mediaUrls.isNotEmpty) ...[
                const SizedBox(height: DesignTokens.space3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  child: Image.network(
                    post.mediaUrls.first,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 80,
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Center(
                        child: Icon(Icons.image_not_supported),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: DesignTokens.space3),
              Text(
                '${post.likesCount} likes · ${post.commentsCount} comments · '
                '${post.repostsCount} reposts',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 60) return '${difference.inMinutes}m';
    if (difference.inHours < 24) return '${difference.inHours}h';
    if (difference.inDays < 7) return '${difference.inDays}d';
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _FilterTile extends StatelessWidget {
  const _FilterTile({
    required this.filter,
    required this.isSelected,
    required this.onTap,
  });

  final SearchFilterType filter;
  final bool isSelected;
  final VoidCallback onTap;

  static final Map<SearchFilterType, (IconData, String)> _spec = {
    SearchFilterType.people: (Icons.person_outline_rounded, 'People'),
    SearchFilterType.posts: (Icons.article_outlined, 'Posts'),
    SearchFilterType.hashtags: (Icons.tag_rounded, 'Hashtags'),
    SearchFilterType.media: (Icons.image_outlined, 'Media'),
    SearchFilterType.communities: (Icons.groups_2_outlined, 'Communities'),
  };

  @override
  Widget build(BuildContext context) {
    final spec = _spec[filter]!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 46,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF6425ED)
                    : const Color(0xFFF1ECFC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                spec.$1,
                size: 22,
                color: isSelected ? Colors.white : const Color(0xFF4B3B7A),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              spec.$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF6425ED)
                    : const Color(0xFF5B5573),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
