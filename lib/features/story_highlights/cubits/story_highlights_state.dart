part of 'story_highlights_cubit.dart';

/// Story Highlights Status
enum StoryHighlightsStatus {
  initial,
  loading,
  loaded,
  saving,
  deleting,
  error,
  searching,
}

/// Story Highlights State
class StoryHighlightsState extends Equatable {
  final StoryHighlightsStatus status;
  final List<StoryHighlightModel> highlights;
  final List<StoryHighlightCategoryModel> categories;
  final StoryHighlightStatistics statistics;
  final Map<String, List<StoryHighlightModel>> groupedHighlights;
  final List<StoryHighlightModel> searchResults;
  final String? categoryFilter;
  final String searchQuery;
  final String? newlyCreatedHighlightId;
  final String? errorMessage;
  final bool hasLoaded;

  const StoryHighlightsState({
    required this.status,
    this.highlights = const [],
    this.categories = const [],
    this.statistics = const StoryHighlightStatistics(
      totalHighlights: 0,
      totalCategories: 0,
      totalViews: 0,
      categoryCounts: {},
    ),
    this.groupedHighlights = const {},
    this.searchResults = const [],
    this.categoryFilter,
    this.searchQuery = '',
    this.newlyCreatedHighlightId,
    this.errorMessage,
    this.hasLoaded = false,
  });

  factory StoryHighlightsState.initial() {
    return const StoryHighlightsState(
      status: StoryHighlightsStatus.initial,
    );
  }

  StoryHighlightsState copyWith({
    StoryHighlightsStatus? status,
    List<StoryHighlightModel>? highlights,
    List<StoryHighlightCategoryModel>? categories,
    StoryHighlightStatistics? statistics,
    Map<String, List<StoryHighlightModel>>? groupedHighlights,
    List<StoryHighlightModel>? searchResults,
    String? categoryFilter,
    String? searchQuery,
    String? newlyCreatedHighlightId,
    String? errorMessage,
    bool? hasLoaded,
  }) {
    return StoryHighlightsState(
      status: status ?? this.status,
      highlights: highlights ?? this.highlights,
      categories: categories ?? this.categories,
      statistics: statistics ?? this.statistics,
      groupedHighlights: groupedHighlights ?? this.groupedHighlights,
      searchResults: searchResults ?? this.searchResults,
      categoryFilter: categoryFilter ?? this.categoryFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      newlyCreatedHighlightId:
          newlyCreatedHighlightId ?? this.newlyCreatedHighlightId,
      errorMessage: errorMessage ?? this.errorMessage,
      hasLoaded: hasLoaded ?? this.hasLoaded,
    );
  }

  @override
  List<Object?> get props => [
        status,
        highlights,
        categories,
        statistics,
        groupedHighlights,
        searchResults,
        categoryFilter,
        searchQuery,
        newlyCreatedHighlightId,
        errorMessage,
        hasLoaded,
      ];

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  /// Check if initial
  bool get isInitial => status == StoryHighlightsStatus.initial;

  /// Check if loading
  bool get isLoading => status == StoryHighlightsStatus.loading;

  /// Check if loaded
  bool get isLoaded => status == StoryHighlightsStatus.loaded;

  /// Check if saving
  bool get isSaving => status == StoryHighlightsStatus.saving;

  /// Check if deleting
  bool get isDeleting => status == StoryHighlightsStatus.deleting;

  /// Check if error
  bool get hasError => status == StoryHighlightsStatus.error;

  /// Check if searching
  bool get isSearching => status == StoryHighlightsStatus.searching;

  /// Check if has highlights
  bool get hasHighlights => highlights.isNotEmpty;

  /// Check if has categories
  bool get hasCategories => categories.isNotEmpty;

  /// Check if has search results
  bool get hasSearchResults => searchResults.isNotEmpty;

  /// Get total highlight count
  int get totalHighlights => statistics.totalHighlights;

  /// Get total category count
  int get totalCategories => statistics.totalCategories;

  /// Get total view count
  int get totalViews => statistics.totalViews;

  /// Get most popular category
  String? get mostPopularCategory => statistics.mostPopularCategory;
}
