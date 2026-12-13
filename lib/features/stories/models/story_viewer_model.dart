/// ============================================================================
/// STORY VIEWER MODEL
/// ============================================================================
///
/// Model for story viewers.
///
/// ============================================================================

class StoryViewer {
  final String id;
  final String userId;
  final String username;
  final String displayName;
  final String? avatar;
  final DateTime viewedAt;
  final bool isFollowing;
  final bool isFollower;
  final bool hasLiked;
  final bool hasReplied;

  const StoryViewer({
    required this.id,
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatar,
    required this.viewedAt,
    this.isFollowing = false,
    this.isFollower = false,
    this.hasLiked = false,
    this.hasReplied = false,
  });

  StoryViewer copyWith({
    String? id,
    String? userId,
    String? username,
    String? displayName,
    String? avatar,
    DateTime? viewedAt,
    bool? isFollowing,
    bool? isFollower,
    bool? hasLiked,
    bool? hasReplied,
  }) {
    return StoryViewer(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatar: avatar ?? this.avatar,
      viewedAt: viewedAt ?? this.viewedAt,
      isFollowing: isFollowing ?? this.isFollowing,
      isFollower: isFollower ?? this.isFollower,
      hasLiked: hasLiked ?? this.hasLiked,
      hasReplied: hasReplied ?? this.hasReplied,
    );
  }

  /// Get formatted time ago
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(viewedAt);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return viewedAt.toString();
    }
  }

  /// Check if viewer is following the story owner
  bool get canFollowBack => !isFollowing && isFollower;

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'username': username,
        'displayName': displayName,
        'avatar': avatar,
        'viewedAt': viewedAt.toIso8601String(),
        'isFollowing': isFollowing,
        'isFollower': isFollower,
        'hasLiked': hasLiked,
        'hasReplied': hasReplied,
      };

  /// Create from JSON
  factory StoryViewer.fromJson(Map<String, dynamic> json) => StoryViewer(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        username: json['username'] as String? ?? '',
        displayName: json['displayName'] as String? ?? '',
        avatar: json['avatar'] as String?,
        viewedAt: DateTime.parse(
            json['viewedAt'] as String? ?? DateTime.now().toIso8601String()),
        isFollowing: json['isFollowing'] as bool? ?? false,
        isFollower: json['isFollower'] as bool? ?? false,
        hasLiked: json['hasLiked'] as bool? ?? false,
        hasReplied: json['hasReplied'] as bool? ?? false,
      );
}

/// Story model with viewers
class StoryWithViewers {
  final String id;
  final String userId;
  final String imageUrl;
  final String? videoUrl;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int viewCount;
  final int likeCount;
  final int replyCount;
  final List<StoryViewer> viewers;

  const StoryWithViewers({
    required this.id,
    required this.userId,
    required this.imageUrl,
    this.videoUrl,
    required this.createdAt,
    required this.expiresAt,
    this.viewCount = 0,
    this.likeCount = 0,
    this.replyCount = 0,
    this.viewers = const [],
  });

  /// Get formatted time ago
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return createdAt.toString();
    }
  }

  /// Check if story is expired
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'imageUrl': imageUrl,
        'videoUrl': videoUrl,
        'createdAt': createdAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        'viewCount': viewCount,
        'likeCount': likeCount,
        'replyCount': replyCount,
      };
}
