import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/analytics/event_tracker.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';

import '../models/search_models.dart';
import '../repositories/recent_search_store.dart';
import '../repositories/search_repository.dart';

class SearchNotifier extends StateNotifier<SearchState> {
  final SearchRepository _repository;
  final RecentSearchStore _recentSearchStore;
  final String? Function() _currentUid;
  final EventTracker? _eventTracker;
  int _searchGeneration = 0;

  SearchNotifier(
    this._repository, {
    RecentSearchStore? recentSearchStore,
    String? Function()? currentUid,
    EventTracker? eventTracker,
  })  : _recentSearchStore = recentSearchStore ?? RecentSearchStore(),
        _currentUid = currentUid ?? (() => null),
        _eventTracker = eventTracker,
        super(SearchState.initial());

  String? get _uid {
    final value = _currentUid()?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  void setQuery(String query) {
    state = state.copyWith(query: query, clearActionError: true);
    if (normalizeSearchQuery(query).isEmpty) _clearActiveSearch();
  }

  void setSelectedFilter(SearchFilterType filter) {
    state = state.copyWith(selectedFilter: filter, clearActionError: true);
    if (normalizeSearchQuery(state.query).isNotEmpty) {
      unawaited(search());
    }
  }

  void addRecentSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final newSearch = RecentSearch(query: trimmed, timestamp: DateTime.now());
    final filtered = state.recentSearches
        .where((search) => search.query.toLowerCase() != trimmed.toLowerCase())
        .toList();
    final updated = [newSearch, ...filtered].take(10).toList();
    state = state.copyWith(recentSearches: updated);
    unawaited(_recentSearchStore.save(updated).catchError((Object _) {
      if (mounted) {
        state = state.copyWith(
          actionError: 'Recent searches could not be saved on this device.',
        );
      }
    }));
  }

  void clearRecentSearches() {
    state = state.copyWith(recentSearches: []);
    unawaited(_recentSearchStore.save([]).catchError((Object _) {}));
  }

  void removeRecentSearch(String query) {
    final updated = state.recentSearches
        .where((search) => search.query.toLowerCase() != query.toLowerCase())
        .toList();
    state = state.copyWith(recentSearches: updated);
    unawaited(_recentSearchStore.save(updated).catchError((Object _) {}));
  }

  Future<void> initialize() async {
    final recentSearches = await _recentSearchStore.load();
    if (!mounted) return;
    state = state.copyWith(recentSearches: recentSearches);
    await loadDiscovery();
  }

  Future<void> loadDiscovery() async {
    state = state.copyWith(
      isDiscoveryLoading: true,
      clearDiscoveryError: true,
      clearActionError: true,
    );
    try {
      final currentUid = _uid;
      final results = await Future.wait<List<Object>>([
        _repository.getTrendingSearches(),
        _repository.getPopularHashtags(),
        _repository.getRecommendedAccounts(currentUid: currentUid),
        _repository.getRecommendedCommunities(currentUid: currentUid),
      ]);
      if (!mounted) return;
      state = state.copyWith(
        trendingSearches: results[0] as List<TrendingSearch>,
        popularHashtags: results[1] as List<PopularHashtag>,
        recommendedAccounts: results[2] as List<RecommendedAccount>,
        recommendedCommunities: results[3] as List<Community>,
        isDiscoveryLoading: false,
        clearDiscoveryError: true,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        isDiscoveryLoading: false,
        discoveryError: 'Unable to load search discoveries. Please try again.',
      );
    }
  }

  Future<void> loadSuggestedQueries() async {
    try {
      final queries = await _repository.getSuggestedQueries(state.query);
      if (mounted) state = state.copyWith(suggestedQueries: queries);
    } catch (_) {
      if (mounted) state = state.copyWith(suggestedQueries: []);
    }
  }

  void _clearActiveSearch() {
    _searchGeneration++;
    state = state.copyWith(
      clearSearchResults: true,
      isSearchLoading: false,
      clearSearchError: true,
    );
  }

  Future<void> search({String? query}) async {
    final effectiveQuery = (query ?? state.query).trim();
    final normalizedQuery = normalizeSearchQuery(effectiveQuery);
    state = state.copyWith(
      query: effectiveQuery,
      clearSearchError: true,
      clearActionError: true,
    );
    if (normalizedQuery.isEmpty) {
      _clearActiveSearch();
      return;
    }

    final generation = ++_searchGeneration;
    state = state.copyWith(isSearchLoading: true);
    try {
      final results = await _repository.search(
        rawQuery: effectiveQuery,
        filter: state.selectedFilter,
        currentUid: _uid,
      );
      if (!mounted || generation != _searchGeneration) return;
      state = state.copyWith(
        searchResults: results,
        isSearchLoading: false,
        clearSearchError: true,
      );
      // Feed-ranking event: a search interaction (spec §3). Stores the
      // normalized query (truncated) so top topics can be derived.
      _eventTracker?.logAndFlush(
        FeedEventType.search,
        normalizedQuery.length > 64
            ? normalizedQuery.substring(0, 64)
            : normalizedQuery,
        'search',
        context: {'filter': state.selectedFilter.name},
      );
    } catch (_) {
      if (!mounted || generation != _searchGeneration) return;
      state = state.copyWith(
        isSearchLoading: false,
        searchError: 'Unable to complete this search. Please try again.',
      );
    }
  }

  Future<void> toggleFollow(RecommendedAccount account) async {
    final currentUid = _uid;
    if (currentUid == null) {
      state = state.copyWith(actionError: 'Sign in to follow accounts.');
      return;
    }
    if (state.pendingFollowUids.contains(account.uid)) return;

    state = state.copyWith(
      pendingFollowUids: {...state.pendingFollowUids, account.uid},
      clearActionError: true,
    );
    try {
      final result = await _repository.toggleFollow(
        account: account,
        currentUid: currentUid,
      );
      if (!mounted) return;
      final updated = account.copyWith(
        isFollowing: result == FollowActionResult.following,
        isFollowRequested: result == FollowActionResult.requested,
        followerCount: result == FollowActionResult.following
            ? account.followerCount + 1
            : result == FollowActionResult.none && account.isFollowing
                ? (account.followerCount - 1).clamp(0, 1 << 31)
                : account.followerCount,
      );
      state = state.copyWith(
        recommendedAccounts: _replaceAccount(
          state.recommendedAccounts,
          updated,
        ),
        searchResults: _replaceResultAccount(state.searchResults, updated),
        clearActionError: true,
      );
    } catch (error) {
      if (mounted) {
        state = state.copyWith(
          actionError: error is StateError
              ? error.message
              : 'Unable to update follow. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        state = state.copyWith(
          pendingFollowUids: {...state.pendingFollowUids}..remove(account.uid),
        );
      }
    }
  }

  List<RecommendedAccount> _replaceAccount(
    List<RecommendedAccount> accounts,
    RecommendedAccount updated,
  ) {
    return accounts
        .map((account) => account.uid == updated.uid ? updated : account)
        .toList();
  }

  SearchResults? _replaceResultAccount(
    SearchResults? results,
    RecommendedAccount updated,
  ) {
    if (results == null) return null;
    return SearchResults(
      query: results.query,
      filter: results.filter,
      accounts: _replaceAccount(results.accounts, updated),
      posts: results.posts,
      hashtags: results.hashtags,
      communities: results.communities,
      hashtagCountsFromRecentPosts: results.hashtagCountsFromRecentPosts,
    );
  }

  Future<void> toggleMembership(Community community) async {
    final currentUid = _uid;
    if (currentUid == null) {
      state = state.copyWith(
          actionError: 'Sign in to join groups and communities.');
      return;
    }
    if (!community.canToggleMembership ||
        state.pendingMembershipIds.contains(community.id)) {
      return;
    }

    state = state.copyWith(
      pendingMembershipIds: {...state.pendingMembershipIds, community.id},
      clearActionError: true,
    );
    try {
      await _repository.toggleMembership(
        community: community,
        currentUid: currentUid,
      );
      if (!mounted) return;
      final updated = community.copyWith(
        isJoined: !community.isJoined,
        memberCount: community.isJoined
            ? (community.memberCount - 1).clamp(0, 1 << 31)
            : community.memberCount + 1,
      );
      state = state.copyWith(
        recommendedCommunities: _replaceCommunity(
          state.recommendedCommunities,
          updated,
        ),
        searchResults: _replaceResultCommunity(state.searchResults, updated),
        clearActionError: true,
      );
    } catch (error) {
      if (mounted) {
        state = state.copyWith(
          actionError: error is StateError
              ? error.message
              : 'Unable to update membership. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        state = state.copyWith(
          pendingMembershipIds: {...state.pendingMembershipIds}
            ..remove(community.id),
        );
      }
    }
  }

  List<Community> _replaceCommunity(
    List<Community> communities,
    Community updated,
  ) {
    return communities
        .map((community) => community.id == updated.id ? updated : community)
        .toList();
  }

  SearchResults? _replaceResultCommunity(
    SearchResults? results,
    Community updated,
  ) {
    if (results == null) return null;
    return SearchResults(
      query: results.query,
      filter: results.filter,
      accounts: results.accounts,
      posts: results.posts,
      hashtags: results.hashtags,
      communities: _replaceCommunity(results.communities, updated),
      hashtagCountsFromRecentPosts: results.hashtagCountsFromRecentPosts,
    );
  }

  void clearActionError() {
    state = state.copyWith(clearActionError: true);
  }
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository();
});

final recentSearchStoreProvider = Provider<RecentSearchStore>((ref) {
  return RecentSearchStore();
});

final searchNotifierProvider =
    StateNotifierProvider<SearchNotifier, SearchState>((ref) {
  final repository = ref.watch(searchRepositoryProvider);
  return SearchNotifier(
    repository,
    recentSearchStore: ref.watch(recentSearchStoreProvider),
    currentUid: () => ref.read(authRepositoryProvider).currentUser?.uid,
    eventTracker: ref.read(eventTrackerProvider),
  );
});

final searchQueryProvider = Provider<String>((ref) {
  return ref.watch(searchNotifierProvider.select((state) => state.query));
});

final selectedFilterProvider = Provider<SearchFilterType>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.selectedFilter));
});

final recentSearchesProvider = Provider<List<RecentSearch>>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.recentSearches));
});

final trendingSearchesProvider = Provider<List<TrendingSearch>>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.trendingSearches));
});

final suggestedQueriesProvider = Provider<List<SuggestedQuery>>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.suggestedQueries));
});

final popularHashtagsProvider = Provider<List<PopularHashtag>>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.popularHashtags));
});

final recommendedAccountsProvider = Provider<List<RecommendedAccount>>((ref) {
  return ref.watch(
      searchNotifierProvider.select((state) => state.recommendedAccounts));
});

final recommendedCommunitiesProvider = Provider<List<Community>>((ref) {
  return ref.watch(
      searchNotifierProvider.select((state) => state.recommendedCommunities));
});

final searchResultsProvider = Provider<SearchResults?>((ref) {
  return ref
      .watch(searchNotifierProvider.select((state) => state.searchResults));
});

final isSearchLoadingProvider = Provider<bool>((ref) {
  return ref.watch(searchNotifierProvider.select((state) => state.isLoading));
});
