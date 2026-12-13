import 'package:cloud_firestore/cloud_firestore.dart';

/// ============================================================================
/// POST MODEL
/// ============================================================================
///
/// Model for social media posts in Postgram.
///
/// ============================================================================

class Post {
  final String id;
  final String userId;
  final String username;
  final String? displayName;
  final String? userAvatar;
  final String caption;
  final String? imageUrl;
  final List<String>? hashtags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int likeCount;
  final int commentCount;
  final int shareCount;
  final int saveCount;
  final bool isLiked;
  final bool isSaved;
  final List<String> likedBy;
  final List<String> savedBy;
  final bool isPublic;
  final String? location;

  Post({
    required this.id,
    required this.userId,
    required this.username,
    this.displayName,
    this.userAvatar,
    required this.caption,
    this.imageUrl,
    this.hashtags,
    required this.createdAt,
    required this.updatedAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.saveCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.likedBy = const [],
    this.savedBy = const [],
    this.isPublic = true,
    this.location,
  });

  String get displayNameOrUsername =>
      displayName?.trim().isNotEmpty == true ? displayName!.trim() : username;

  /// Create from Firestore document
  factory Post.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Post(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      displayName: data['displayName'] as String?,
      userAvatar: data['userAvatar'] as String?,
      caption: data['caption'] as String? ?? '',
      imageUrl: data['imageUrl'] as String?,
      hashtags: data['hashtags'] != null
          ? List<String>.from(data['hashtags'] as List)
          : null,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      likeCount: data['likeCount'] as int? ?? 0,
      commentCount: data['commentCount'] as int? ?? 0,
      shareCount: data['shareCount'] as int? ?? 0,
      saveCount: data['saveCount'] as int? ?? 0,
      isLiked: data['isLiked'] as bool? ?? false,
      isSaved: data['isSaved'] as bool? ?? false,
      likedBy: List<String>.from(data['likedBy'] ?? []),
      savedBy: List<String>.from(data['savedBy'] ?? []),
      isPublic: data['isPublic'] as bool? ?? true,
      location: data['location'] as String?,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'username': username,
      'displayName': displayName,
      'userAvatar': userAvatar,
      'caption': caption,
      'imageUrl': imageUrl,
      'hashtags': hashtags,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'likeCount': likeCount,
      'commentCount': commentCount,
      'shareCount': shareCount,
      'saveCount': saveCount,
      'isLiked': isLiked,
      'isSaved': isSaved,
      'likedBy': likedBy,
      'savedBy': savedBy,
      'isPublic': isPublic,
      'location': location,
    };
  }

  /// Create a copy with updated values
  Post copyWith({
    String? id,
    String? userId,
    String? username,
    String? displayName,
    String? userAvatar,
    String? caption,
    String? imageUrl,
    List<String>? hashtags,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? likeCount,
    int? commentCount,
    int? shareCount,
    int? saveCount,
    bool? isLiked,
    bool? isSaved,
    List<String>? likedBy,
    List<String>? savedBy,
    bool? isPublic,
    String? location,
  }) {
    return Post(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      userAvatar: userAvatar ?? this.userAvatar,
      caption: caption ?? this.caption,
      imageUrl: imageUrl ?? this.imageUrl,
      hashtags: hashtags ?? this.hashtags,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      shareCount: shareCount ?? this.shareCount,
      saveCount: saveCount ?? this.saveCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      likedBy: likedBy ?? this.likedBy,
      savedBy: savedBy ?? this.savedBy,
      isPublic: isPublic ?? this.isPublic,
      location: location ?? this.location,
    );
  }

  /// Get formatted timestamp (e.g., "2h", "5d", "1w")
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else if (difference.inDays < 30) {
      return '${(difference.inDays / 7).floor()}w';
    } else if (difference.inDays < 365) {
      return '${(difference.inDays / 30).floor()}m';
    } else {
      return '${(difference.inDays / 365).floor()}y';
    }
  }

  /// Get formatted like count (e.g., "2.4K")
  String get formattedLikeCount {
    if (likeCount >= 1000) {
      return '${(likeCount / 1000).toStringAsFixed(1)}K';
    }
    return likeCount.toString();
  }

  /// Extract hashtags from caption
  List<String> extractHashtags() {
    if (hashtags != null && hashtags!.isNotEmpty) {
      return hashtags!;
    }

    final regex = RegExp(r'#(\w+)');
    final matches = regex.allMatches(caption);
    return matches.map((match) => '#${match.group(1)}').toList();
  }

  /// Check if post has image
  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;
}
