/// Trending data models: content types, time ranges, trending items and lists.
library;

enum TrendingContentType {
  post,
  hashtag,
  user,
  topic,
  story,
  reel,
}

enum TrendingTimeRange {
  hourly,
  daily,
  weekly,
  monthly,
  allTime,
}

/// A single trending item (post, hashtag, user, topic, story or reel).
class TrendingItemModel {
  final String id;
  final TrendingContentType contentType;
  final String contentId;
  final String title;
  final int score;
  final int rank;
  final DateTime trendingAt;
  final String? subtitle;
  final String? thumbnailUrl;
  final double? growthRate;

  const TrendingItemModel({
    required this.id,
    required this.contentType,
    required this.contentId,
    required this.title,
    required this.score,
    required this.rank,
    required this.trendingAt,
    this.subtitle,
    this.thumbnailUrl,
    this.growthRate,
  });

  factory TrendingItemModel.fromMap(Map<String, dynamic> map) {
    return TrendingItemModel(
      id: map['id'] as String,
      contentType: TrendingContentType.values.firstWhere(
        (t) => t.name == map['contentType'],
        orElse: () => TrendingContentType.post,
      ),
      contentId: map['contentId'] as String,
      title: map['title'] as String,
      score: map['score'] as int? ?? 0,
      rank: map['rank'] as int? ?? 0,
      trendingAt: DateTime.tryParse(map['trendingAt'] as String? ?? '') ??
          DateTime.now(),
      subtitle: map['subtitle'] as String?,
      thumbnailUrl: map['thumbnailUrl'] as String?,
      growthRate: (map['growthRate'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'contentType': contentType.name,
        'contentId': contentId,
        'title': title,
        'score': score,
        'rank': rank,
        'trendingAt': trendingAt.toIso8601String(),
        'subtitle': subtitle,
        'thumbnailUrl': thumbnailUrl,
        'growthRate': growthRate,
      };
}

/// A named collection of trending items (e.g. "Trending Hashtags", daily).
class TrendingListModel {
  final String id;
  final String title;
  final TrendingContentType contentType;
  final TrendingTimeRange timeRange;
  final DateTime updatedAt;
  final List<TrendingItemModel> items;

  const TrendingListModel({
    required this.id,
    required this.title,
    required this.contentType,
    required this.timeRange,
    required this.updatedAt,
    this.items = const [],
  });

  TrendingListModel copyWith({
    String? id,
    String? title,
    TrendingContentType? contentType,
    TrendingTimeRange? timeRange,
    DateTime? updatedAt,
    List<TrendingItemModel>? items,
  }) {
    return TrendingListModel(
      id: id ?? this.id,
      title: title ?? this.title,
      contentType: contentType ?? this.contentType,
      timeRange: timeRange ?? this.timeRange,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
    );
  }

  factory TrendingListModel.fromMap(Map<String, dynamic> map) {
    return TrendingListModel(
      id: map['id'] as String,
      title: map['title'] as String,
      contentType: TrendingContentType.values.firstWhere(
        (t) => t.name == map['contentType'],
        orElse: () => TrendingContentType.post,
      ),
      timeRange: TrendingTimeRange.values.firstWhere(
        (t) => t.name == map['timeRange'],
        orElse: () => TrendingTimeRange.daily,
      ),
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      items: (map['items'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(TrendingItemModel.fromMap)
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'contentType': contentType.name,
        'timeRange': timeRange.name,
        'updatedAt': updatedAt.toIso8601String(),
        'items': items.map((e) => e.toMap()).toList(),
      };
}
