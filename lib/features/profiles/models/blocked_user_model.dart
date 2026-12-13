/// ============================================================================
/// BLOCKED USER MODEL
/// ============================================================================
///
/// Model for blocked user profile.
///
/// ============================================================================

class BlockedUserModel {
  final String id;
  final String username;
  final String displayName;
  final String? avatar;
  final String? coverPhoto;
  final int postCount;
  final int followerCount;
  final int followingCount;
  final DateTime blockedAt;
  final String? reason;

  const BlockedUserModel({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatar,
    this.coverPhoto,
    this.postCount = 0,
    this.followerCount = 0,
    this.followingCount = 0,
    required this.blockedAt,
    this.reason,
  });

  String get displayNameOrUsername =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  BlockedUserModel copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatar,
    String? coverPhoto,
    int? postCount,
    int? followerCount,
    int? followingCount,
    DateTime? blockedAt,
    String? reason,
  }) {
    return BlockedUserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatar: avatar ?? this.avatar,
      coverPhoto: coverPhoto ?? this.coverPhoto,
      postCount: postCount ?? this.postCount,
      followerCount: followerCount ?? this.followerCount,
      followingCount: followingCount ?? this.followingCount,
      blockedAt: blockedAt ?? this.blockedAt,
      reason: reason ?? this.reason,
    );
  }

  /// Get formatted username with @
  String get formattedUsername => '@$username';

  /// Get formatted post count
  String get formattedPostCount => _formatNumber(postCount);

  /// Get formatted follower count
  String get formattedFollowerCount => _formatNumber(followerCount);

  /// Get formatted following count
  String get formattedFollowingCount => _formatNumber(followingCount);

  /// Format number with K/M suffix
  static String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'avatar': avatar,
    'coverPhoto': coverPhoto,
    'postCount': postCount,
    'followerCount': followerCount,
    'followingCount': followingCount,
    'blockedAt': blockedAt.toIso8601String(),
    'reason': reason,
  };

  /// Create from JSON
  factory BlockedUserModel.fromJson(Map<String, dynamic> json) =>
      BlockedUserModel(
        id: json['id'] as String? ?? '',
        username: json['username'] as String? ?? '',
        displayName: json['displayName'] as String? ?? '',
        avatar: json['avatar'] as String?,
        coverPhoto: json['coverPhoto'] as String?,
        postCount: json['postCount'] as int? ?? 0,
        followerCount: json['followerCount'] as int? ?? 0,
        followingCount: json['followingCount'] as int? ?? 0,
        blockedAt: DateTime.parse(
          json['blockedAt'] as String? ?? DateTime.now().toIso8601String(),
        ),
        reason: json['reason'] as String?,
      );
}
