import 'dart:io';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/features/story_highlights/services/story_highlight_service.dart';

part 'story_highlights_state.dart';

/// Cubit for managing story highlights state
class StoryHighlightsCubit extends Cubit<StoryHighlightsState> {
  final StoryHighlightService _service;

  StoryHighlightsCubit({
    StoryHighlightService? service,
  })  : _service = service ?? StoryHighlightService(),
        super(StoryHighlightsState.initial());

  // ===========================================================================
  // LOADING ACTIONS
  // ===========================================================================

  /// Load all highlights
  Future<void> loadHighlights({bool refresh = false}) async {
    try {
      if (!refresh && state.hasLoaded && !state.isInitial) return;

      emit(state.copyWith(status: StoryHighlightsStatus.loading));

      final highlights = await _service.getHighlights();
      final categories = await _service.getCategories();
      final statistics = await _service.getStatistics();

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        highlights: _service.sortByPosition(highlights),
        categories: categories,
        statistics: statistics,
        groupedHighlights: _service.groupByCategory(highlights),
        hasLoaded: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Load highlights for a user
  Future<void> loadHighlightsForUser(String userId) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.loading));

      final highlights = await _service.getHighlightsForUser(userId);
      final statistics = await _service.getStatistics();

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        highlights: _service.sortByPosition(highlights),
        statistics: statistics,
        groupedHighlights: _service.groupByCategory(highlights),
        hasLoaded: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Refresh highlights
  Future<void> refresh() async {
    await loadHighlights(refresh: true);
  }

  /// Load categories
  Future<void> loadCategories() async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.loading));
      final categories = await _service.getCategories();
      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        categories: categories,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // HIGHLIGHT ACTIONS
  // ===========================================================================

  /// Create a highlight
  Future<StoryHighlightModel?> createHighlight({
    required String storyId,
    String? category,
    StoryHighlightCategory categoryType = StoryHighlightCategory.custom,
    String? title,
    String? description,
    File? coverImage,
    StoryHighlightPrivacy privacy = StoryHighlightPrivacy.public,
  }) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));

      final highlight = await _service.createHighlight(
        storyId: storyId,
        category: category,
        categoryType: categoryType,
        title: title,
        description: description,
        coverImage: coverImage,
        privacy: privacy,
        position: state.highlights.length,
      );

      // Reload highlights
      await refresh();

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        newlyCreatedHighlightId: highlight.id,
      ));

      return highlight;
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// Update a highlight
  Future<void> updateHighlight(StoryHighlightModel highlight) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));
      await _service.updateHighlight(highlight);
      emit(state.copyWith(status: StoryHighlightsStatus.loaded));
      await refresh();
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Delete a highlight
  Future<void> deleteHighlight(String highlightId) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.deleting));
      await _service.deleteHighlight(highlightId);

      // Remove from state
      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        highlights: state.highlights.where((h) => h.id != highlightId).toList(),
      ));

      await refresh();
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Reorder highlights
  Future<void> reorderHighlights(List<String> highlightIds) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));
      await _service.reorderHighlights(highlightIds);

      // Reorder in state
      final newHighlights = state.highlights.toList();
      newHighlights.sort((a, b) {
        final aIndex = highlightIds.indexOf(a.id);
        final bIndex = highlightIds.indexOf(b.id);
        return aIndex.compareTo(bIndex);
      });

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        highlights: newHighlights,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Toggle pin
  Future<void> togglePin(String highlightId, bool isPinned) async {
    try {
      await _service.togglePin(highlightId, isPinned);

      // Update in state
      final newHighlights = state.highlights.map((h) {
        if (h.id == highlightId) {
          return h.copyWith(isPinned: isPinned);
        }
        return h;
      }).toList();

      emit(state.copyWith(highlights: newHighlights));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Increment view count
  Future<void> incrementViewCount(String highlightId) async {
    try {
      await _service.incrementViewCount(highlightId);

      // Update in state
      final newHighlights = state.highlights.map((h) {
        if (h.id == highlightId) {
          return h.withIncrementedViewCount();
        }
        return h;
      }).toList();

      emit(state.copyWith(highlights: newHighlights));
    } catch (e) {
      // Silently fail
    }
  }

  // ===========================================================================
  // CATEGORY ACTIONS
  // ===========================================================================

  /// Create a category
  Future<StoryHighlightCategoryModel?> createCategory({
    required String name,
    int color = 0xFFFFFFFF,
    String? icon,
  }) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));
      final category = await _service.createCategory(
        name: name,
        color: color,
        icon: icon,
        position: state.categories.length,
      );

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        categories: [...state.categories, category],
      ));

      return category;
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
      return null;
    }
  }

  /// Update a category
  Future<void> updateCategory(StoryHighlightCategoryModel category) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));
      await _service.updateCategory(category);

      // Update in state
      final newCategories = state.categories.map((c) {
        if (c.id == category.id) {
          return category;
        }
        return c;
      }).toList();

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        categories: newCategories,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Delete a category
  Future<void> deleteCategory(String categoryId) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.deleting));
      await _service.deleteCategory(categoryId);

      // Remove from state
      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        categories: state.categories.where((c) => c.id != categoryId).toList(),
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Reorder categories
  Future<void> reorderCategories(List<String> categoryIds) async {
    try {
      emit(state.copyWith(status: StoryHighlightsStatus.saving));
      await _service.reorderCategories(categoryIds);

      // Reorder in state
      final newCategories = state.categories.toList();
      newCategories.sort((a, b) {
        final aIndex = categoryIds.indexOf(a.id);
        final bIndex = categoryIds.indexOf(b.id);
        return aIndex.compareTo(bIndex);
      });

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        categories: newCategories,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  // ===========================================================================
  // FILTER ACTIONS
  // ===========================================================================

  /// Set category filter
  void setCategoryFilter(String? category) {
    emit(state.copyWith(categoryFilter: category));
  }

  /// Set search query
  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  /// Clear filters
  void clearFilters() {
    emit(state.copyWith(
      categoryFilter: null,
      searchQuery: '',
    ));
  }

  // ===========================================================================
  // SEARCH ACTIONS
  // ===========================================================================

  /// Search highlights
  Future<void> searchHighlights(String query) async {
    try {
      emit(state.copyWith(
        status: StoryHighlightsStatus.searching,
        searchQuery: query,
      ));

      final results = await _service.searchHighlights(query);

      emit(state.copyWith(
        status: StoryHighlightsStatus.loaded,
        searchResults: results,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: StoryHighlightsStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Clear search
  void clearSearch() {
    emit(state.copyWith(
      searchResults: [],
      searchQuery: '',
    ));
  }

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Get current status
  StoryHighlightsStatus get status => state.status;

  /// Get all highlights
  List<StoryHighlightModel> get highlights => state.highlights;

  /// Get categories
  List<StoryHighlightCategoryModel> get categories => state.categories;

  /// Get statistics
  StoryHighlightStatistics get statistics => state.statistics;

  /// Get grouped highlights
  Map<String, List<StoryHighlightModel>> get groupedHighlights =>
      state.groupedHighlights;

  /// Get search results
  List<StoryHighlightModel> get searchResults => state.searchResults;

  /// Get category filter
  String? get categoryFilter => state.categoryFilter;

  /// Get search query
  String get searchQuery => state.searchQuery;

  /// Get error message
  String? get errorMessage => state.errorMessage;

  /// Get newly created highlight ID
  String? get newlyCreatedHighlightId => state.newlyCreatedHighlightId;

  /// Check if loading
  bool get isLoading => state.status == StoryHighlightsStatus.loading;

  /// Check if loaded
  bool get isLoaded => state.status == StoryHighlightsStatus.loaded;

  /// Check if saving
  bool get isSaving => state.status == StoryHighlightsStatus.saving;

  /// Check if deleting
  bool get isDeleting => state.status == StoryHighlightsStatus.deleting;

  /// Check if error
  bool get hasError => state.status == StoryHighlightsStatus.error;

  /// Check if has loaded
  bool get hasLoaded => state.hasLoaded;

  /// Check if searching
  bool get isSearching => state.status == StoryHighlightsStatus.searching;

  /// Check if has highlights
  bool get hasHighlights => state.highlights.isNotEmpty;

  /// Check if has categories
  bool get hasCategories => state.categories.isNotEmpty;

  /// Check if has search results
  bool get hasSearchResults => state.searchResults.isNotEmpty;

  /// Get filtered highlights
  List<StoryHighlightModel> get filteredHighlights {
    if (state.searchQuery.isNotEmpty) return state.searchResults;
    if (state.categoryFilter != null) {
      return state.highlights
          .where((h) => h.category == state.categoryFilter)
          .toList();
    }
    return state.highlights;
  }

  /// Get pinned highlights
  List<StoryHighlightModel> get pinnedHighlights {
    return state.highlights.where((h) => h.isPinned).toList();
  }
}
