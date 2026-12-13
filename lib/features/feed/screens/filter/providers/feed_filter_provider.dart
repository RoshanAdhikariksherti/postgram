import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/feed_filter.dart';

/// ============================================================================
/// FEED FILTER PROVIDERS
/// ============================================================================
///
/// Riverpod providers for feed filter state management.
///
/// ============================================================================

/// State provider for feed filter
/// This is the main provider that holds the current filter state
final feedFilterProvider =
    StateNotifierProvider<FeedFilterNotifier, FeedFilter>(
      (ref) => FeedFilterNotifier(),
    );

/// Notifier for feed filter state
/// Manages the filter state and provides methods to update it
class FeedFilterNotifier extends StateNotifier<FeedFilter> {
  FeedFilterNotifier() : super(const FeedFilter());

  /// Set the content type filter
  void setContentType(ContentType type) {
    state = state.copyWith(contentType: type);
  }

  /// Set the date range filter
  void setDateRange(DateRange range) {
    state = state.copyWith(dateRange: range);
  }

  /// Toggle a person in the selected people list
  void togglePerson(String person) {
    final selected = state.selectedPeople.contains(person)
        ? state.selectedPeople.where((p) => p != person).toList()
        : [...state.selectedPeople, person];
    state = state.copyWith(selectedPeople: selected);
  }

  /// Select a person (add if not already selected)
  void selectPerson(String person) {
    if (!state.selectedPeople.contains(person)) {
      state = state.copyWith(selectedPeople: [...state.selectedPeople, person]);
    }
  }

  /// Deselect a person (remove if selected)
  void deselectPerson(String person) {
    if (state.selectedPeople.contains(person)) {
      state = state.copyWith(
        selectedPeople: state.selectedPeople.where((p) => p != person).toList(),
      );
    }
  }

  /// Toggle a hashtag in the selected hashtags list
  void toggleHashtag(String hashtag) {
    final selected = state.selectedHashtags.contains(hashtag)
        ? state.selectedHashtags.where((h) => h != hashtag).toList()
        : [...state.selectedHashtags, hashtag];
    state = state.copyWith(selectedHashtags: selected);
  }

  /// Select a hashtag (add if not already selected)
  void selectHashtag(String hashtag) {
    if (!state.selectedHashtags.contains(hashtag)) {
      state = state.copyWith(
        selectedHashtags: [...state.selectedHashtags, hashtag],
      );
    }
  }

  /// Deselect a hashtag (remove if selected)
  void deselectHashtag(String hashtag) {
    if (state.selectedHashtags.contains(hashtag)) {
      state = state.copyWith(
        selectedHashtags: state.selectedHashtags
            .where((h) => h != hashtag)
            .toList(),
      );
    }
  }

  /// Set the media only toggle
  void setMediaOnly(bool value) {
    state = state.copyWith(mediaOnly: value);
  }

  /// Toggle the media only setting
  void toggleMediaOnly() {
    state = state.copyWith(mediaOnly: !state.mediaOnly);
  }

  /// Set the following only toggle
  void setFollowingOnly(bool value) {
    state = state.copyWith(followingOnly: value);
  }

  /// Toggle the following only setting
  void toggleFollowingOnly() {
    state = state.copyWith(followingOnly: !state.followingOnly);
  }

  /// Clear all filters and reset to default
  void clearAll() {
    state = const FeedFilter();
  }

  /// Reset to default filters
  void reset() {
    state = const FeedFilter();
  }

  /// Apply a complete filter configuration
  void applyFilter(FeedFilter newFilter) {
    state = newFilter;
  }

  /// Update from a map (e.g., from JSON or query parameters)
  void updateFromMap(Map<String, dynamic> map) {
    state = FeedFilter.fromMap(map);
  }

  /// Get current filter as a map (for serialization)
  Map<String, dynamic> toMap() {
    return state.toMap();
  }
}

/// Provider for checking if filters are currently applied
final hasActiveFiltersProvider = Provider<bool>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.hasFilters;
});

/// Provider for the current content type filter
final contentTypeFilterProvider = Provider<ContentType>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.contentType;
});

/// Provider for the current date range filter
final dateRangeFilterProvider = Provider<DateRange>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.dateRange;
});

/// Provider for the current selected people
final selectedPeopleProvider = Provider<List<String>>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.selectedPeople;
});

/// Provider for the current selected hashtags
final selectedHashtagsProvider = Provider<List<String>>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.selectedHashtags;
});

/// Provider for the media only setting
final mediaOnlyFilterProvider = Provider<bool>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.mediaOnly;
});

/// Provider for the following only setting
final followingOnlyFilterProvider = Provider<bool>((ref) {
  final filter = ref.watch(feedFilterProvider);
  return filter.followingOnly;
});
