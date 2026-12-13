import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/explore/models/explore_models.dart';
import 'package:postgram/features/explore/repositories/explore_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Repository provider
final exploreRepositoryProvider = Provider<ExploreRepository>((ref) {
  return ExploreRepository(FirebaseFirestore.instance);
});

/// Trending topics provider
final trendingTopicsProvider =
    FutureProvider.autoDispose<List<TrendingTopic>>((ref) {
  return ref.watch(exploreRepositoryProvider).fetchTrendingTopics();
});

/// Popular accounts provider
final popularAccountsProvider =
    FutureProvider.autoDispose<List<PopularAccount>>((ref) {
  return ref.watch(exploreRepositoryProvider).fetchPopularAccounts();
});

/// Discover posts provider
final discoverPostsProvider =
    FutureProvider.autoDispose.family<List<DiscoverPost>, DiscoverFilter>(
        (ref, filter) {
  return ref.watch(exploreRepositoryProvider).fetchDiscoverPosts(filter: filter);
});
