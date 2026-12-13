import 'dart:io';
import 'package:postgram/features/story_highlights/models/story_highlight_model.dart';
import 'package:postgram/features/story_highlights/repositories/story_highlight_repository.dart';

/// Story Highlight Service - Handles all business logic for story highlights
class StoryHighlightService {
  final StoryHighlightRepository _repository;

  StoryHighlightService({
    StoryHighlightRepository? repository,
  }) : _repository = repository ?? StoryHighlightRepository();

  // ===========================================================================
  // HIGHLIGHT OPERATIONS
  // ===========================================================================

  /// Create a story highlight
  Future<StoryHighlightModel> createHighlight({
    required String storyId,
    String? category,
    StoryHighlightCategory categoryType = StoryHighlightCategory.custom,
    String? title,
    String? description,
    File? coverImage,
    StoryHighlightPrivacy privacy = StoryHighlightPrivacy.public,
    int position = 0,
  }) async {
    try {
      return await _repository.createHighlight(
        storyId: storyId,
        category: category,
        categoryType: categoryType,
        title: title,
        description: description,
        coverImage: coverImage,
        privacy: privacy,
        position: position,
      );
    } catch (e) {
      throw Exception('Failed to create highlight: $e');
    }
  }

  /// Get story highlight by ID
  Future<StoryHighlightModel?> getHighlight(String highlightId) async {
    try {
      return await _repository.getHighlight(highlightId);
    } catch (e) {
      return null;
    }
  }

  /// Get all story highlights
  Future<List<StoryHighlightModel>> getHighlights() async {
    try {
      return await _repository.getHighlights();
    } catch (e) {
      return [];
    }
  }

  /// Get story highlights for a user
  Future<List<StoryHighlightModel>> getHighlightsForUser(String userId) async {
    try {
      return await _repository.getHighlightsForUser(userId);
    } catch (e) {
      return [];
    }
  }

  /// Update a story highlight
  Future<void> updateHighlight(StoryHighlightModel highlight) async {
    try {
      await _repository.updateHighlight(highlight);
    } catch (e) {
      throw Exception('Failed to update highlight: $e');
    }
  }

  /// Delete a story highlight
  Future<void> deleteHighlight(String highlightId) async {
    try {
      await _repository.deleteHighlight(highlightId);
    } catch (e) {
      throw Exception('Failed to delete highlight: $e');
    }
  }

  /// Reorder highlights
  Future<void> reorderHighlights(List<String> highlightIds) async {
    try {
      await _repository.reorderHighlights(highlightIds);
    } catch (e) {
      throw Exception('Failed to reorder highlights: $e');
    }
  }

  /// Increment view count
  Future<void> incrementViewCount(String highlightId) async {
    try {
      await _repository.incrementViewCount(highlightId);
    } catch (e) {
      // Silently fail
    }
  }

  /// Pin/Unpin a highlight
  Future<void> togglePin(String highlightId, bool isPinned) async {
    try {
      await _repository.togglePin(highlightId, isPinned);
    } catch (e) {
      throw Exception('Failed to toggle pin: $e');
    }
  }

  /// Check if a story is already highlighted
  Future<bool> isStoryHighlighted(String storyId) async {
    try {
      final highlights = await _repository.getHighlights();
      return highlights.any((highlight) => highlight.storyId == storyId);
    } catch (e) {
      return false;
    }
  }

  // ===========================================================================
  // CATEGORY OPERATIONS
  // ===========================================================================

  /// Create a custom category
  Future<StoryHighlightCategoryModel> createCategory({
    required String name,
    int color = 0xFFFFFFFF,
    String? icon,
    int position = 0,
  }) async {
    try {
      return await _repository.createCategory(
        name: name,
        color: color,
        icon: icon,
        position: position,
      );
    } catch (e) {
      throw Exception('Failed to create category: $e');
    }
  }

  /// Get all categories
  Future<List<StoryHighlightCategoryModel>> getCategories() async {
    try {
      return await _repository.getCategories();
    } catch (e) {
      return [];
    }
  }

  /// Get category by ID
  Future<StoryHighlightCategoryModel?> getCategory(String categoryId) async {
    try {
      return await _repository.getCategory(categoryId);
    } catch (e) {
      return null;
    }
  }

  /// Update a category
  Future<void> updateCategory(StoryHighlightCategoryModel category) async {
    try {
      await _repository.updateCategory(category);
    } catch (e) {
      throw Exception('Failed to update category: $e');
    }
  }

  /// Delete a category
  Future<void> deleteCategory(String categoryId) async {
    try {
      await _repository.deleteCategory(categoryId);
    } catch (e) {
      throw Exception('Failed to delete category: $e');
    }
  }

  /// Reorder categories
  Future<void> reorderCategories(List<String> categoryIds) async {
    try {
      await _repository.reorderCategories(categoryIds);
    } catch (e) {
      throw Exception('Failed to reorder categories: $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get highlight statistics
  Future<StoryHighlightStatistics> getStatistics() async {
    try {
      return await _repository.getStatistics();
    } catch (e) {
      throw Exception('Failed to get statistics: $e');
    }
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  /// Search highlights
  Future<List<StoryHighlightModel>> searchHighlights(String query) async {
    try {
      return await _repository.searchHighlights(query);
    } catch (e) {
      return [];
    }
  }

  // ===========================================================================
  // FILTERING
  // ===========================================================================

  /// Filter highlights by category
  List<StoryHighlightModel> filterByCategory(
    List<StoryHighlightModel> highlights,
    String category,
  ) {
    return highlights
        .where((highlight) => highlight.category == category)
        .toList();
  }

  /// Filter highlights by privacy
  List<StoryHighlightModel> filterByPrivacy(
    List<StoryHighlightModel> highlights,
    StoryHighlightPrivacy privacy,
  ) {
    return highlights
        .where((highlight) => highlight.privacy == privacy)
        .toList();
  }

  /// Filter highlights by pinned status
  List<StoryHighlightModel> filterByPinned(
    List<StoryHighlightModel> highlights,
    bool isPinned,
  ) {
    return highlights
        .where((highlight) => highlight.isPinned == isPinned)
        .toList();
  }

  // ===========================================================================
  // GROUPING
  // ===========================================================================

  /// Group highlights by category
  Map<String, List<StoryHighlightModel>> groupByCategory(
    List<StoryHighlightModel> highlights,
  ) {
    final grouped = <String, List<StoryHighlightModel>>{};

    for (final highlight in highlights) {
      final category = highlight.category;
      if (!grouped.containsKey(category)) {
        grouped[category] = [];
      }
      grouped[category]!.add(highlight);
    }

    return grouped;
  }

  // ===========================================================================
  // SORTING
  // ===========================================================================

  /// Sort highlights by position
  List<StoryHighlightModel> sortByPosition(
      List<StoryHighlightModel> highlights) {
    return highlights.toList()
      ..sort((a, b) => a.position.compareTo(b.position));
  }

  /// Sort highlights by creation date
  List<StoryHighlightModel> sortByDate(
    List<StoryHighlightModel> highlights,
    bool descending,
  ) {
    return highlights.toList()
      ..sort((a, b) => descending
          ? b.createdAt.compareTo(a.createdAt)
          : a.createdAt.compareTo(b.createdAt));
  }

  /// Sort highlights by view count
  List<StoryHighlightModel> sortByViews(
    List<StoryHighlightModel> highlights,
    bool descending,
  ) {
    return highlights.toList()
      ..sort((a, b) => descending
          ? b.viewCount.compareTo(a.viewCount)
          : a.viewCount.compareTo(b.viewCount));
  }

  // ===========================================================================
  // UTILITIES
  // ===========================================================================

  /// Get all category options
  List<StoryHighlightCategoryModel> getCategoryOptions() {
    return _repository.getDefaultCategories();
  }

  /// Get category display name
  String getCategoryDisplayName(StoryHighlightCategory category) {
    switch (category) {
      case StoryHighlightCategory.all:
        return 'All';
      case StoryHighlightCategory.profile:
        return 'Profile';
      case StoryHighlightCategory.travel:
        return 'Travel';
      case StoryHighlightCategory.food:
        return 'Food';
      case StoryHighlightCategory.fashion:
        return 'Fashion';
      case StoryHighlightCategory.fitness:
        return 'Fitness';
      case StoryHighlightCategory.music:
        return 'Music';
      case StoryHighlightCategory.work:
        return 'Work';
      case StoryHighlightCategory.friends:
        return 'Friends';
      case StoryHighlightCategory.family:
        return 'Family';
      default:
        return 'Custom';
    }
  }

  /// Get privacy display name
  String getPrivacyDisplayName(StoryHighlightPrivacy privacy) {
    switch (privacy) {
      case StoryHighlightPrivacy.public:
        return 'Public';
      case StoryHighlightPrivacy.followers:
        return 'Followers Only';
      case StoryHighlightPrivacy.private:
        return 'Private';
    }
  }
}
