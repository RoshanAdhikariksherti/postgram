import 'package:flutter/material.dart';

/// ============================================================================
/// TRENDING TOPIC MODEL
/// ============================================================================
///
/// Model for trending topics in Postgram.
/// Used in the Trending Topics screen.
///
/// ============================================================================

/// Trend direction (rising, steady, falling)
enum TrendDirection {
  rising,
  steady,
  falling,
}

/// Extension for trend direction display and icons
extension TrendDirectionExtension on TrendDirection {
  String get displayName {
    switch (this) {
      case TrendDirection.rising:
        return 'Rising';
      case TrendDirection.steady:
        return 'Steady';
      case TrendDirection.falling:
        return 'Falling';
    }
  }

  IconData get icon {
    switch (this) {
      case TrendDirection.rising:
        return Icons.arrow_upward_rounded;
      case TrendDirection.steady:
        return Icons.arrow_forward_rounded;
      case TrendDirection.falling:
        return Icons.arrow_downward_rounded;
    }
  }

  Color get color {
    switch (this) {
      case TrendDirection.rising:
        return const Color(0xFF2FBF71); // Green
      case TrendDirection.steady:
        return const Color(0xFF8B8798); // Gray
      case TrendDirection.falling:
        return const Color(0xFFE5484D); // Red
    }
  }

  /// Get trend indicator text
  String get indicator {
    switch (this) {
      case TrendDirection.rising:
        return 'Rising Fast';
      case TrendDirection.steady:
        return 'Steady';
      case TrendDirection.falling:
        return 'Falling';
    }
  }
}

/// Category for trending topics
enum TrendingCategory {
  forYou,
  technology,
  entertainment,
  sports,
  travel,
  business,
}

/// Extension for category display and icons
extension TrendingCategoryExtension on TrendingCategory {
  String get displayName {
    switch (this) {
      case TrendingCategory.forYou:
        return 'For You';
      case TrendingCategory.technology:
        return 'Technology';
      case TrendingCategory.entertainment:
        return 'Entertainment';
      case TrendingCategory.sports:
        return 'Sports';
      case TrendingCategory.travel:
        return 'Travel';
      case TrendingCategory.business:
        return 'Business';
    }
  }

  IconData get icon {
    switch (this) {
      case TrendingCategory.forYou:
        return Icons.star_rounded;
      case TrendingCategory.technology:
        return Icons.computer_rounded;
      case TrendingCategory.entertainment:
        return Icons.movie_rounded;
      case TrendingCategory.sports:
        return Icons.sports_rounded;
      case TrendingCategory.travel:
        return Icons.flight_rounded;
      case TrendingCategory.business:
        return Icons.business_rounded;
    }
  }

  /// Available categories
  static List<TrendingCategory> get values => [
        TrendingCategory.forYou,
        TrendingCategory.technology,
        TrendingCategory.entertainment,
        TrendingCategory.sports,
        TrendingCategory.travel,
        TrendingCategory.business,
      ];
}

/// Trending topic model
class TrendingTopic {
  final int rank;
  final String id;
  final String name;
  final String? imageUrl;
  final String? iconUrl;
  final String description;
  final List<String> hashtags;
  final TrendDirection direction;
  final TrendingCategory category;
  final int postCount;
  final int engagementCount;
  final DateTime createdAt;
  final DateTime? trendingUntil;

  const TrendingTopic({
    required this.rank,
    required this.id,
    required this.name,
    this.imageUrl,
    this.iconUrl,
    required this.description,
    this.hashtags = const [],
    this.direction = TrendDirection.rising,
    this.category = TrendingCategory.forYou,
    this.postCount = 0,
    this.engagementCount = 0,
    required this.createdAt,
    this.trendingUntil,
  });

  /// Get display rank
  String get displayRank => '#$rank';

  /// Get hashtags as display string
  String get hashtagsDisplay => hashtags.join(' ');

  /// Get short description (first 100 chars)
  String get shortDescription {
    if (description.length <= 100) return description;
    return '${description.substring(0, 100)}...';
  }

  /// Check if is trending now
  bool get isTrendingNow {
    if (trendingUntil == null) return true;
    return DateTime.now().isBefore(trendingUntil!);
  }

  /// Copy with method
  TrendingTopic copyWith({
    int? rank,
    String? id,
    String? name,
    String? imageUrl,
    String? iconUrl,
    String? description,
    List<String>? hashtags,
    TrendDirection? direction,
    TrendingCategory? category,
    int? postCount,
    int? engagementCount,
    DateTime? createdAt,
    DateTime? trendingUntil,
  }) {
    return TrendingTopic(
      rank: rank ?? this.rank,
      id: id ?? this.id,
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      iconUrl: iconUrl ?? this.iconUrl,
      description: description ?? this.description,
      hashtags: hashtags ?? this.hashtags,
      direction: direction ?? this.direction,
      category: category ?? this.category,
      postCount: postCount ?? this.postCount,
      engagementCount: engagementCount ?? this.engagementCount,
      createdAt: createdAt ?? this.createdAt,
      trendingUntil: trendingUntil ?? this.trendingUntil,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'id': id,
      'name': name,
      'imageUrl': imageUrl,
      'iconUrl': iconUrl,
      'description': description,
      'hashtags': hashtags,
      'direction': direction.name,
      'category': category.name,
      'postCount': postCount,
      'engagementCount': engagementCount,
      'createdAt': createdAt.toIso8601String(),
      'trendingUntil': trendingUntil?.toIso8601String(),
    };
  }

  /// Create from JSON
  factory TrendingTopic.fromJson(Map<String, dynamic> json, int rank) {
    return TrendingTopic(
      rank: rank,
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
      iconUrl: json['iconUrl'] as String?,
      description: json['description'] as String? ?? '',
      hashtags: (json['hashtags'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      direction: TrendDirection.values.firstWhere(
        (d) => d.name == json['direction'],
        orElse: () => TrendDirection.rising,
      ),
      category: TrendingCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => TrendingCategory.forYou,
      ),
      postCount: json['postCount'] as int? ?? 0,
      engagementCount: json['engagementCount'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String? ?? '') ??
              DateTime.now()
          : DateTime.now(),
      trendingUntil: json['trendingUntil'] != null
          ? DateTime.tryParse(json['trendingUntil'] as String? ?? '')
          : null,
    );
  }

  /// Neutral icon used when a topic has no cover image.
  static IconData getPlaceholderIcon(String name) {
    final tag = name.replaceAll('#', '').toLowerCase();
    if (tag.contains('ai') || tag.contains('tech') || tag.contains('code')) {
      return Icons.memory_rounded;
    }
    if (tag.contains('travel') ||
        tag.contains('nepal') ||
        tag.contains('trip')) {
      return Icons.landscape_rounded;
    }
    if (tag.contains('music') || tag.contains('song')) {
      return Icons.music_note_rounded;
    }
    if (tag.contains('sport') ||
        tag.contains('cricket') ||
        tag.contains('football')) {
      return Icons.sports_soccer_rounded;
    }
    if (tag.contains('food')) return Icons.restaurant_rounded;
    if (tag.contains('photo') || tag.contains('art')) {
      return Icons.camera_alt_rounded;
    }
    return Icons.local_fire_department_rounded;
  }
}

/// List of trending topics for a category
class TrendingTopicList {
  final List<TrendingTopic> topics;
  final TrendingCategory category;
  final bool isLoading;
  final String? error;
  final DateTime? lastUpdated;

  const TrendingTopicList({
    this.topics = const [],
    this.category = TrendingCategory.forYou,
    this.isLoading = false,
    this.error,
    this.lastUpdated,
  });

  /// Get topics by category
  List<TrendingTopic> get topicsByCategory =>
      topics.where((t) => t.category == category).toList();

  /// Copy with method
  TrendingTopicList copyWith({
    List<TrendingTopic>? topics,
    TrendingCategory? category,
    bool? isLoading,
    String? error,
    DateTime? lastUpdated,
  }) {
    return TrendingTopicList(
      topics: topics ?? this.topics,
      category: category ?? this.category,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  /// Check if empty
  bool get isEmpty => topics.isEmpty;

  /// Get count
  int get count => topics.length;
}
