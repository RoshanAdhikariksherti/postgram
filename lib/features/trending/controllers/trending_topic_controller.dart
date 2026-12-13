import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/trending/models/trending_topic_model.dart';
import 'package:postgram/features/trending/repositories/trending_repository.dart';

/// State for trending topics.
class TrendingTopicState {
  const TrendingTopicState({
    this.topicList = const TrendingTopicList(),
    this.selectedCategory = TrendingCategory.forYou,
    this.searchQuery,
    this.isRefreshing = false,
  });

  final TrendingTopicList topicList;
  final TrendingCategory selectedCategory;
  final String? searchQuery;
  final bool isRefreshing;

  /// Topics after applying the active category and search query.
  List<TrendingTopic> get filteredTopics {
    var topics = topicList.topics;
    if (selectedCategory != TrendingCategory.forYou) {
      topics = topics.where((t) => t.category == selectedCategory).toList();
    }
    final query = searchQuery?.trim().toLowerCase();
    if (query != null && query.isNotEmpty) {
      topics = topics.where((t) {
        return t.name.toLowerCase().contains(query) ||
            t.description.toLowerCase().contains(query) ||
            t.hashtags.any((h) => h.toLowerCase().contains(query));
      }).toList();
    }
    return topics;
  }

  List<TrendingTopic> get categoryTopics {
    if (selectedCategory == TrendingCategory.forYou) return topicList.topics;
    return topicList.topics
        .where((t) => t.category == selectedCategory)
        .toList();
  }

  bool get hasMore => false;

  TrendingTopicState copyWith({
    TrendingTopicList? topicList,
    TrendingCategory? selectedCategory,
    String? searchQuery,
    bool? isRefreshing,
  }) {
    return TrendingTopicState(
      topicList: topicList ?? this.topicList,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }
}

final trendingTopicControllerProvider =
    StateNotifierProvider<TrendingTopicController, TrendingTopicState>((ref) {
  return TrendingTopicController(ref.read(trendingRepositoryProvider));
});

class TrendingTopicController extends StateNotifier<TrendingTopicState> {
  TrendingTopicController(this._repository) : super(const TrendingTopicState());

  final TrendingRepository _repository;

  /// Loads the freshest hashtags and applies [category].
  Future<void> loadTopics(TrendingCategory category) async {
    state = state.copyWith(
      selectedCategory: category,
      topicList: state.topicList.copyWith(
        isLoading: true,
        category: category,
        error: null,
      ),
    );
    try {
      final topics = await _repository.fetchTrendingTopics();
      if (!mounted) return;
      state = state.copyWith(
        topicList: TrendingTopicList(
          topics: topics,
          category: category,
          isLoading: false,
          lastUpdated: DateTime.now(),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        topicList: state.topicList.copyWith(
          isLoading: false,
          error: 'Failed to load topics',
        ),
      );
    }
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query.isEmpty ? null : query);
  }

  void selectCategory(TrendingCategory category) {
    state = state.copyWith(
      selectedCategory: category,
      searchQuery: null,
    );
    loadTopics(category);
  }

  Future<void> refresh() async {
    state = state.copyWith(isRefreshing: true);
    await loadTopics(state.selectedCategory);
    if (!mounted) return;
    state = state.copyWith(isRefreshing: false);
  }

  Future<void> loadMore() => refresh();

  TrendingTopic? getTopic(String id) {
    for (final topic in state.topicList.topics) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  TrendingCategory get selectedCategory => state.selectedCategory;

  String? get searchQuery => state.searchQuery;

  bool get isRefreshing => state.isRefreshing;

  DateTime? get lastUpdated => state.topicList.lastUpdated;

  String? get error => state.topicList.error;

  bool get isLoading => state.topicList.isLoading;
}

final selectedCategoryProvider =
    StateProvider<TrendingCategory>((ref) => TrendingCategory.forYou);
