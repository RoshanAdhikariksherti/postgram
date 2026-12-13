/// ============================================================================
/// STORY HIGHLIGHT MODEL
/// ============================================================================
///
/// Model for story highlights in Postgram.
///
/// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' show IconData, Icons;

/// Categories available for organizing story highlights.
enum StoryHighlightCategory {
  all,
  profile,
  travel,
  food,
  fashion,
  fitness,
  music,
  work,
  friends,
  family,
  custom,
}

/// Visibility options for a story highlight.
enum StoryHighlightPrivacy { public, followers, private }

extension StoryHighlightCategoryPresentation on StoryHighlightCategory {
  int get colorValue {
    switch (this) {
      case StoryHighlightCategory.all:
        return 0xFF6425ED;
      case StoryHighlightCategory.profile:
        return 0xFF00BCD4;
      case StoryHighlightCategory.travel:
        return 0xFF4CAF50;
      case StoryHighlightCategory.food:
        return 0xFFFF5722;
      case StoryHighlightCategory.fashion:
        return 0xFF9C27B0;
      case StoryHighlightCategory.fitness:
        return 0xFFE91E63;
      case StoryHighlightCategory.music:
        return 0xFFFF4081;
      case StoryHighlightCategory.work:
        return 0xFF2196F3;
      case StoryHighlightCategory.friends:
        return 0xFF3F51B5;
      case StoryHighlightCategory.family:
        return 0xFF009688;
      case StoryHighlightCategory.custom:
        return 0xFF6425ED;
    }
  }

  IconData get categoryIcon {
    switch (this) {
      case StoryHighlightCategory.all:
        return Icons.star;
      case StoryHighlightCategory.profile:
        return Icons.person;
      case StoryHighlightCategory.travel:
        return Icons.flight;
      case StoryHighlightCategory.food:
        return Icons.restaurant;
      case StoryHighlightCategory.fashion:
        return Icons.shopping_bag;
      case StoryHighlightCategory.fitness:
        return Icons.fitness_center;
      case StoryHighlightCategory.music:
        return Icons.music_note;
      case StoryHighlightCategory.work:
        return Icons.work;
      case StoryHighlightCategory.friends:
        return Icons.group;
      case StoryHighlightCategory.family:
        return Icons.family_restroom;
      case StoryHighlightCategory.custom:
        return Icons.star;
    }
  }
}

/// Persisted story highlight used by the repository, service, and cubit.
class StoryHighlightModel {
  static const _unset = Object();

  final String id;
  final String userId;
  final String storyId;
  final String category;
  final StoryHighlightCategory categoryType;
  final String? title;
  final String? description;
  final String? coverImageUrl;
  final StoryHighlightPrivacy privacy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int position;
  final int viewCount;
  final bool isPinned;
  final List<String> storyIds;

  StoryHighlightModel({
    required this.id,
    required this.userId,
    required this.storyId,
    required this.category,
    this.categoryType = StoryHighlightCategory.custom,
    this.title,
    this.description,
    this.coverImageUrl,
    this.privacy = StoryHighlightPrivacy.public,
    required this.createdAt,
    DateTime? updatedAt,
    this.position = 0,
    this.viewCount = 0,
    this.isPinned = false,
    List<String>? storyIds,
  })  : storyIds = storyIds ?? (storyId.isEmpty ? [] : [storyId]),
        updatedAt = updatedAt ?? createdAt;

  String get displayTitle =>
      title != null && title!.isNotEmpty ? title! : category;

  String get displayImageUrl => coverImageUrl ?? '';

  int get categoryColor => categoryType.colorValue;

  IconData get categoryIcon => categoryType.categoryIcon;

  StoryHighlightModel copyWith({
    String? id,
    String? userId,
    String? storyId,
    String? category,
    StoryHighlightCategory? categoryType,
    Object? title = _unset,
    Object? description = _unset,
    Object? coverImageUrl = _unset,
    StoryHighlightPrivacy? privacy,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? position,
    int? viewCount,
    bool? isPinned,
    List<String>? storyIds,
  }) {
    return StoryHighlightModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      storyId: storyId ?? this.storyId,
      category: category ?? this.category,
      categoryType: categoryType ?? this.categoryType,
      title: identical(title, _unset) ? this.title : title as String?,
      description: identical(description, _unset)
          ? this.description
          : description as String?,
      coverImageUrl: identical(coverImageUrl, _unset)
          ? this.coverImageUrl
          : coverImageUrl as String?,
      privacy: privacy ?? this.privacy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      position: position ?? this.position,
      viewCount: viewCount ?? this.viewCount,
      isPinned: isPinned ?? this.isPinned,
      storyIds: storyIds ?? this.storyIds,
    );
  }

  StoryHighlightModel withIncrementedViewCount() =>
      copyWith(viewCount: viewCount + 1);

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'userId': userId,
        'storyId': storyId,
        'category': category,
        'categoryType': categoryType.name,
        'title': title,
        'description': description,
        'coverImageUrl': coverImageUrl,
        'privacy': privacy.name,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        'position': position,
        'viewCount': viewCount,
        'isPinned': isPinned,
        'storyIds': storyIds,
      };

  Map<String, dynamic> toJson() => {
        ...toFirestore(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory StoryHighlightModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return StoryHighlightModel.fromMap(doc.data() ?? {}, id: doc.id);
  }

  factory StoryHighlightModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    final createdAt = _readDate(map['createdAt']);
    return StoryHighlightModel(
      id: map['id'] as String? ?? id ?? '',
      userId: map['userId'] as String? ?? '',
      storyId: map['storyId'] as String? ?? '',
      category: map['category'] as String? ?? 'Uncategorized',
      categoryType: _readCategory(map['categoryType']),
      title: map['title'] as String?,
      description: map['description'] as String?,
      coverImageUrl: map['coverImageUrl'] as String?,
      privacy: _readPrivacy(map['privacy']),
      createdAt: createdAt,
      updatedAt: _readDate(map['updatedAt'], fallback: createdAt),
      position: _readInt(map['position']),
      viewCount: _readInt(map['viewCount']),
      isPinned: _readBool(map['isPinned']),
      storyIds: (map['storyIds'] as List?)?.whereType<String>().toList(),
    );
  }
}

/// User-defined or default category for story highlights.
class StoryHighlightCategoryModel {
  static const _unset = Object();

  final String id;
  final String userId;
  final String name;
  final StoryHighlightCategory type;
  final int color;
  final String? icon;
  final DateTime createdAt;
  final int position;
  final bool isDefault;

  StoryHighlightCategoryModel({
    required this.id,
    required this.userId,
    required this.name,
    this.type = StoryHighlightCategory.custom,
    this.color = 0xFFFFFFFF,
    this.icon,
    required this.createdAt,
    this.position = 0,
    this.isDefault = false,
  });

  StoryHighlightCategoryModel copyWith({
    String? id,
    String? userId,
    String? name,
    StoryHighlightCategory? type,
    int? color,
    Object? icon = _unset,
    DateTime? createdAt,
    int? position,
    bool? isDefault,
  }) {
    return StoryHighlightCategoryModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      color: color ?? this.color,
      icon: identical(icon, _unset) ? this.icon : icon as String?,
      createdAt: createdAt ?? this.createdAt,
      position: position ?? this.position,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'userId': userId,
        'name': name,
        'type': type.name,
        'color': color,
        'icon': icon,
        'createdAt': Timestamp.fromDate(createdAt),
        'position': position,
        'isDefault': isDefault,
      };

  factory StoryHighlightCategoryModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return StoryHighlightCategoryModel.fromMap(
      doc.data() ?? {},
      id: doc.id,
    );
  }

  factory StoryHighlightCategoryModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    return StoryHighlightCategoryModel(
      id: map['id'] as String? ?? id ?? '',
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      type: _readCategory(map['type']),
      color: _readInt(map['color'], 0xFFFFFFFF),
      icon: map['icon'] as String?,
      createdAt: _readDate(map['createdAt']),
      position: _readInt(map['position']),
      isDefault: _readBool(map['isDefault']),
    );
  }
}

/// Aggregate statistics derived from the current user's highlights.
class StoryHighlightStatistics {
  final int totalHighlights;
  final int totalCategories;
  final int totalViews;
  final Map<String, int> categoryCounts;

  const StoryHighlightStatistics({
    required this.totalHighlights,
    required this.totalCategories,
    required this.totalViews,
    required this.categoryCounts,
  });

  factory StoryHighlightStatistics.fromHighlights(
    List<StoryHighlightModel> highlights,
    List<StoryHighlightCategoryModel> categories,
  ) {
    final counts = <String, int>{};
    var totalViews = 0;
    for (final highlight in highlights) {
      counts[highlight.category] = (counts[highlight.category] ?? 0) + 1;
      totalViews += highlight.viewCount;
    }
    return StoryHighlightStatistics(
      totalHighlights: highlights.length,
      totalCategories: categories.length,
      totalViews: totalViews,
      categoryCounts: Map.unmodifiable(counts),
    );
  }

  String? get mostPopularCategory {
    if (categoryCounts.isEmpty) return null;
    return categoryCounts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
  }
}

StoryHighlightCategory _readCategory(dynamic value) {
  return StoryHighlightCategory.values.firstWhere(
    (category) => category.name == value,
    orElse: () => StoryHighlightCategory.custom,
  );
}

StoryHighlightPrivacy _readPrivacy(dynamic value) {
  return StoryHighlightPrivacy.values.firstWhere(
    (privacy) => privacy.name == value,
    orElse: () => StoryHighlightPrivacy.public,
  );
}

DateTime _readDate(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    return DateTime.tryParse(value) ?? fallback ?? DateTime.now();
  }
  return fallback ?? DateTime.now();
}

int _readInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _readBool(dynamic value) => value is bool ? value : false;

class StoryHighlight {
  final String id;
  final String userId;
  final String name;
  final String? coverImage;
  final int storyCount;
  final List<String> storyIds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String privacy;

  const StoryHighlight({
    required this.id,
    required this.userId,
    required this.name,
    this.coverImage,
    this.storyCount = 0,
    this.storyIds = const [],
    required this.createdAt,
    required this.updatedAt,
    this.privacy = 'public',
  });

  StoryHighlight copyWith({
    String? id,
    String? userId,
    String? name,
    String? coverImage,
    int? storyCount,
    List<String>? storyIds,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? privacy,
  }) {
    return StoryHighlight(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      coverImage: coverImage ?? this.coverImage,
      storyCount: storyCount ?? this.storyCount,
      storyIds: storyIds ?? this.storyIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      privacy: privacy ?? this.privacy,
    );
  }

  /// Get formatted story count text
  String get formattedStoryCount => '$storyCount Stories';

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'name': name,
        'coverImage': coverImage,
        'storyCount': storyCount,
        'storyIds': storyIds,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'privacy': privacy,
      };

  /// Create from JSON
  factory StoryHighlight.fromJson(Map<String, dynamic> json) => StoryHighlight(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        coverImage: json['coverImage'] as String?,
        storyCount: json['storyCount'] as int? ?? 0,
        storyIds: (json['storyIds'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toList(),
        createdAt: DateTime.parse(
            json['createdAt'] as String? ?? DateTime.now().toIso8601String()),
        updatedAt: DateTime.parse(
            json['updatedAt'] as String? ?? DateTime.now().toIso8601String()),
        privacy: json['privacy'] as String? ?? 'public',
      );
}

/// Story model for highlights
class StoryForHighlight {
  final String id;
  final String userId;
  final String imageUrl;
  final String? videoUrl;
  final DateTime createdAt;
  final bool isSelected;

  const StoryForHighlight({
    required this.id,
    required this.userId,
    required this.imageUrl,
    this.videoUrl,
    required this.createdAt,
    this.isSelected = false,
  });

  StoryForHighlight copyWith({
    String? id,
    String? userId,
    String? imageUrl,
    String? videoUrl,
    DateTime? createdAt,
    bool? isSelected,
  }) {
    return StoryForHighlight(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      imageUrl: imageUrl ?? this.imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      createdAt: createdAt ?? this.createdAt,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  /// Get formatted date
  String get formattedDate {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inDays < 1) {
      return 'Today';
    } else if (difference.inDays < 7) {
      return _getDayName(createdAt.weekday);
    } else if (difference.inDays < 30) {
      return '${difference.inDays} days ago';
    } else {
      final monthNames = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      return '${monthNames[createdAt.month - 1]} ${createdAt.day}';
    }
  }

  String _getDayName(int weekday) {
    final dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return dayNames[weekday - 1];
  }

  /// Check if this is a video
  bool get isVideo => videoUrl != null;
}
