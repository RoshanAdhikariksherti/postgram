import 'package:cloud_firestore/cloud_firestore.dart';

/// Hashtag Model for tracking trending and popular hashtags
class HashtagModel {
  final String name;
  final int postCount;
  final int followerCount;
  final String? description;
  final String? bannerImageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isFollowing;
  final List<String> trendingPosts;

  HashtagModel({
    required this.name,
    this.postCount = 0,
    this.followerCount = 0,
    this.description,
    this.bannerImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.isFollowing = false,
    this.trendingPosts = const [],
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Create from Firestore document
  factory HashtagModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return HashtagModel(
      name: data['name'] ?? doc.id,
      postCount: (data['postCount'] as num?)?.toInt() ?? 0,
      followerCount: (data['followerCount'] as num?)?.toInt() ?? 0,
      description: data['description'],
      bannerImageUrl: data['bannerImageUrl'],
      createdAt: _parseDate(data['createdAt']),
      updatedAt: _parseDate(data['updatedAt']),
      isFollowing: data['isFollowing'] ?? false,
      trendingPosts: List<String>.from(data['trendingPosts'] ?? []),
    );
  }

  /// Accepts both ISO strings and Firestore timestamps.
  static DateTime? _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'postCount': postCount,
      'followerCount': followerCount,
      'description': description,
      'bannerImageUrl': bannerImageUrl,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'trendingPosts': trendingPosts,
    };
  }

  /// Copy with new values
  HashtagModel copyWith({
    String? name,
    int? postCount,
    int? followerCount,
    String? description,
    String? bannerImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isFollowing,
    List<String>? trendingPosts,
  }) {
    return HashtagModel(
      name: name ?? this.name,
      postCount: postCount ?? this.postCount,
      followerCount: followerCount ?? this.followerCount,
      description: description ?? this.description,
      bannerImageUrl: bannerImageUrl ?? this.bannerImageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isFollowing: isFollowing ?? this.isFollowing,
      trendingPosts: trendingPosts ?? this.trendingPosts,
    );
  }

  @override
  String toString() =>
      'HashtagModel(name: $name, postCount: $postCount, followerCount: $followerCount)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HashtagModel && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;
}
