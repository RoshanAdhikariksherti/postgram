import 'package:flutter/material.dart';

/// ============================================================================
/// FEED PREFERENCES MODEL
/// ============================================================================
///
/// Model for managing user's feed preferences in Postgram.
/// This model stores all the configuration options for customizing the feed.
///
/// ============================================================================

/// Enum for feed content types
enum FeedContentType {
  following,
  recent,
  recommended,
}

/// Enum for topic categories
enum TopicCategory {
  technology,
  sports,
  travel,
  food,
  music,
  fitness,
  art,
  gaming,
  // Add more as needed
}

/// Extension to provide display names and icons for topics
extension TopicCategoryExtension on TopicCategory {
  String get displayName {
    switch (this) {
      case TopicCategory.technology:
        return 'Technology';
      case TopicCategory.sports:
        return 'Sports';
      case TopicCategory.travel:
        return 'Travel';
      case TopicCategory.food:
        return 'Food';
      case TopicCategory.music:
        return 'Music';
      case TopicCategory.fitness:
        return 'Fitness';
      case TopicCategory.art:
        return 'Art';
      case TopicCategory.gaming:
        return 'Gaming';
    }
  }

  IconData get icon {
    switch (this) {
      case TopicCategory.technology:
        return Icons.headphones_rounded;
      case TopicCategory.sports:
        return Icons.sports_basketball_rounded;
      case TopicCategory.travel:
        return Icons.flight_rounded;
      case TopicCategory.food:
        return Icons.fastfood_rounded;
      case TopicCategory.music:
        return Icons.music_note_rounded;
      case TopicCategory.fitness:
        return Icons.fitness_center_rounded;
      case TopicCategory.art:
        return Icons.palette_rounded;
      case TopicCategory.gaming:
        return Icons.games_rounded;
    }
  }
}

/// Model for feed preferences
class FeedPreferences {
  /// Content preferences - which feeds to show
  final bool showFollowingFeed;
  final bool showRecentPosts;
  final bool showRecommendedContent;

  /// Language preferences
  final List<String> preferredLanguages;

  /// Topic preferences - topics user wants to see more of
  final Set<TopicCategory> selectedTopics;

  /// Muted keywords - keywords to exclude from feed
  final List<String> mutedKeywords;

  /// Default constructor
  const FeedPreferences({
    this.showFollowingFeed = true,
    this.showRecentPosts = true,
    this.showRecommendedContent = true,
    this.preferredLanguages = const ['English'],
    this.selectedTopics = const {
      TopicCategory.technology,
      TopicCategory.sports,
      TopicCategory.travel,
      TopicCategory.food,
      TopicCategory.music,
      TopicCategory.fitness,
    },
    this.mutedKeywords = const [],
  });

  /// Copy with method for immutability
  FeedPreferences copyWith({
    bool? showFollowingFeed,
    bool? showRecentPosts,
    bool? showRecommendedContent,
    List<String>? preferredLanguages,
    Set<TopicCategory>? selectedTopics,
    List<String>? mutedKeywords,
  }) {
    return FeedPreferences(
      showFollowingFeed: showFollowingFeed ?? this.showFollowingFeed,
      showRecentPosts: showRecentPosts ?? this.showRecentPosts,
      showRecommendedContent:
          showRecommendedContent ?? this.showRecommendedContent,
      preferredLanguages: preferredLanguages ?? this.preferredLanguages,
      selectedTopics: selectedTopics ?? this.selectedTopics,
      mutedKeywords: mutedKeywords ?? this.mutedKeywords,
    );
  }

  /// Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'showFollowingFeed': showFollowingFeed,
      'showRecentPosts': showRecentPosts,
      'showRecommendedContent': showRecommendedContent,
      'preferredLanguages': preferredLanguages,
      'selectedTopics': selectedTopics.map((t) => t.name).toList(),
      'mutedKeywords': mutedKeywords,
    };
  }

  /// Create from JSON
  factory FeedPreferences.fromJson(Map<String, dynamic> json) {
    final topics = (json['selectedTopics'] as List<dynamic>? ?? [])
        .map((t) => TopicCategory.values.firstWhere(
              (e) => e.name == t,
              orElse: () => TopicCategory.technology,
            ))
        .toSet();

    return FeedPreferences(
      showFollowingFeed: json['showFollowingFeed'] as bool? ?? true,
      showRecentPosts: json['showRecentPosts'] as bool? ?? true,
      showRecommendedContent: json['showRecommendedContent'] as bool? ?? true,
      preferredLanguages:
          (json['preferredLanguages'] as List<dynamic>? ?? ['English'])
              .map((l) => l.toString())
              .toList(),
      selectedTopics: topics,
      mutedKeywords: (json['mutedKeywords'] as List<dynamic>? ?? [])
          .map((k) => k.toString())
          .toList(),
    );
  }

  /// Check if at least one feed type is enabled
  bool get hasAnyFeedEnabled =>
      showFollowingFeed || showRecentPosts || showRecommendedContent;

  /// Get list of all available topics
  static List<TopicCategory> get allTopics => TopicCategory.values;

  /// Get list of available languages
  static const List<String> availableLanguages = [
    'English',
    'Spanish',
    'French',
    'German',
    'Italian',
    'Portuguese',
    'Russian',
    'Chinese',
    'Japanese',
    'Korean',
    'Arabic',
    'Hindi',
  ];
}

/// Default preferences
final FeedPreferences defaultFeedPreferences = const FeedPreferences();
