import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/settings/models/feed_preferences_model.dart';
import 'package:postgram/features/settings/repositories/feed_preferences_repository.dart';

/// ============================================================================
/// FEED PREFERENCES CONTROLLER
/// ============================================================================
///
/// Riverpod controller for managing feed preferences state.
/// Provides state management and business logic for feed preferences.
///
/// ============================================================================

/// State class for feed preferences
class FeedPreferencesState {
  final FeedPreferences preferences;
  final bool isLoading;
  final String? error;

  const FeedPreferencesState({
    required this.preferences,
    this.isLoading = false,
    this.error,
  });

  /// Copy with method
  FeedPreferencesState copyWith({
    FeedPreferences? preferences,
    bool? isLoading,
    String? error,
  }) {
    return FeedPreferencesState(
      preferences: preferences ?? this.preferences,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// Initial state
final FeedPreferencesState initialFeedPreferencesState = FeedPreferencesState(
  preferences: defaultFeedPreferences,
  isLoading: false,
  error: null,
);

/// Provider for the controller
final feedPreferencesControllerProvider =
    StateNotifierProvider<FeedPreferencesController, FeedPreferencesState>(
        (ref) {
  final repository = ref.watch(feedPreferencesRepositoryProvider);
  return FeedPreferencesController(repository);
});

/// Controller class
class FeedPreferencesController extends StateNotifier<FeedPreferencesState> {
  final FeedPreferencesRepository _repository;

  FeedPreferencesController(this._repository)
      : super(initialFeedPreferencesState);

  /// Load feed preferences
  Future<void> loadPreferences() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final preferences = await _repository.getFeedPreferences();
      state = state.copyWith(
        preferences: preferences,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load preferences: $e',
      );
    }
  }

  /// Save feed preferences
  Future<void> savePreferences(FeedPreferences preferences) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      await _repository.saveFeedPreferences(preferences);
      state = state.copyWith(
        preferences: preferences,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to save preferences: $e',
      );
    }
  }

  /// Toggle a content preference
  Future<void> toggleContentPreference(FeedContentType type, bool value) async {
    final current = state.preferences;

    FeedPreferences updated;
    switch (type) {
      case FeedContentType.following:
        updated = current.copyWith(showFollowingFeed: value);
        break;
      case FeedContentType.recent:
        updated = current.copyWith(showRecentPosts: value);
        break;
      case FeedContentType.recommended:
        updated = current.copyWith(showRecommendedContent: value);
        break;
    }

    await savePreferences(updated);
  }

  /// Update preferred languages
  Future<void> updatePreferredLanguages(List<String> languages) async {
    final current = state.preferences;
    final updated = current.copyWith(preferredLanguages: languages);
    await savePreferences(updated);
  }

  /// Toggle a topic
  Future<void> toggleTopic(TopicCategory topic, bool selected) async {
    final current = state.preferences;
    final newTopics = Set<TopicCategory>.from(current.selectedTopics);

    if (selected) {
      newTopics.add(topic);
    } else {
      newTopics.remove(topic);
    }

    final updated = current.copyWith(selectedTopics: newTopics);
    await savePreferences(updated);
  }

  /// Add a muted keyword
  Future<void> addMutedKeyword(String keyword) async {
    final current = state.preferences;
    final newKeywords = List<String>.from(current.mutedKeywords);

    if (!newKeywords.contains(keyword)) {
      newKeywords.add(keyword);
      final updated = current.copyWith(mutedKeywords: newKeywords);
      await savePreferences(updated);
    }
  }

  /// Remove a muted keyword
  Future<void> removeMutedKeyword(String keyword) async {
    final current = state.preferences;
    final newKeywords = List<String>.from(current.mutedKeywords);

    if (newKeywords.contains(keyword)) {
      newKeywords.remove(keyword);
      final updated = current.copyWith(mutedKeywords: newKeywords);
      await savePreferences(updated);
    }
  }

  /// Reset to default preferences
  Future<void> resetToDefault() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      await _repository.resetToDefault();
      final preferences = await _repository.getFeedPreferences();
      state = state.copyWith(
        preferences: preferences,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to reset preferences: $e',
      );
    }
  }

  /// Check if a topic is selected
  bool isTopicSelected(TopicCategory topic) {
    return state.preferences.selectedTopics.contains(topic);
  }

  /// Check if a keyword is muted
  bool isKeywordMuted(String keyword) {
    return state.preferences.mutedKeywords.contains(keyword);
  }

  /// Get content preference value
  bool getContentPreference(FeedContentType type) {
    switch (type) {
      case FeedContentType.following:
        return state.preferences.showFollowingFeed;
      case FeedContentType.recent:
        return state.preferences.showRecentPosts;
      case FeedContentType.recommended:
        return state.preferences.showRecommendedContent;
    }
  }

  /// Get the current preferences
  FeedPreferences get currentPreferences => state.preferences;
}

/// Provider for a simple state notifier that just manages the current preferences
final feedPreferencesProvider = StateProvider<FeedPreferences>((ref) {
  return defaultFeedPreferences;
});
