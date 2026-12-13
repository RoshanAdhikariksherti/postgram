import 'package:postgram/shared/models/user_profile.dart';

/// ============================================================================
/// FOLLOWING MODEL
/// ============================================================================
///
/// Model for managing following relationships in Postgram.
/// Used in the Following screen to display users the current user follows.
///
/// ============================================================================

/// User with following relationship data
enum FollowingStatus {
  following, // Currently following
  notFollowing, // Not following
  requested, // Follow request sent (for private accounts)
  blocked, // Blocked by user
}

/// Extended user profile with following relationship data
class FollowingUser {
  final UserProfile user;
  final FollowingStatus status;
  final int mutualFollowers;
  final bool isVerified;
  final bool isSelected;
  final DateTime? followedAt;

  const FollowingUser({
    required this.user,
    this.status = FollowingStatus.following,
    this.mutualFollowers = 0,
    this.isVerified = false,
    this.isSelected = false,
    this.followedAt,
  });

  /// Get display name
  String get displayName => user.displayName;

  /// Name used when referring to this account in the UI.
  String get displayUsername => user.displayNameOrUsername;

  /// Get profile photo URL
  String? get photoUrl => user.photoUrl;

  /// Get follower count
  int get followersCount => user.followersCount;

  /// Get following count
  int get followingCount => user.followingCount;

  /// Copy with method
  FollowingUser copyWith({
    UserProfile? user,
    FollowingStatus? status,
    int? mutualFollowers,
    bool? isVerified,
    bool? isSelected,
    DateTime? followedAt,
  }) {
    return FollowingUser(
      user: user ?? this.user,
      status: status ?? this.status,
      mutualFollowers: mutualFollowers ?? this.mutualFollowers,
      isVerified: isVerified ?? this.isVerified,
      isSelected: isSelected ?? this.isSelected,
      followedAt: followedAt ?? this.followedAt,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'user': user.toMap(),
      'status': status.name,
      'mutualFollowers': mutualFollowers,
      'isVerified': isVerified,
      'isSelected': isSelected,
      'followedAt': followedAt?.toIso8601String(),
    };
  }

  /// Create from JSON
  factory FollowingUser.fromJson(Map<String, dynamic> json, UserProfile user) {
    return FollowingUser(
      user: user,
      status: FollowingStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => FollowingStatus.following,
      ),
      mutualFollowers: json['mutualFollowers'] ?? 0,
      isVerified: json['isVerified'] ?? false,
      isSelected: json['isSelected'] ?? false,
      followedAt: json['followedAt'] is String
          ? DateTime.tryParse(json['followedAt'] as String)
          : null,
    );
  }

  /// Check if following
  bool get isFollowing => status == FollowingStatus.following;

  /// Get mutual followers text
  String get mutualFollowersText {
    if (mutualFollowers == 0) return '';
    return '$mutualFollowers ${mutualFollowers == 1 ? 'mutual follower' : 'mutual followers'} ';
  }
}

/// Following list with metadata
class FollowingList {
  final List<FollowingUser> users;
  final String? currentUserUid;
  final bool isLoading;
  final bool hasMore;
  final String? error;
  final String? cursorUid;
  final bool isLoadingMore;

  const FollowingList({
    this.users = const [],
    this.currentUserUid,
    this.isLoading = false,
    this.hasMore = true,
    this.error,
    this.cursorUid,
    this.isLoadingMore = false,
  });

  /// Get count
  int get count => users.length;

  /// Check if empty
  bool get isEmpty => users.isEmpty;

  /// Get user profile of the person whose following list this is
  /// (Could be current user or another user's profile)
  UserProfile? get ownerProfile => null; // Would be set from parent

  /// Copy with method
  FollowingList copyWith({
    List<FollowingUser>? users,
    String? currentUserUid,
    bool? isLoading,
    bool? hasMore,
    String? error,
    String? cursorUid,
    bool? isLoadingMore,
    bool clearError = false,
    bool clearCursor = false,
  }) {
    return FollowingList(
      users: users ?? this.users,
      currentUserUid: currentUserUid ?? this.currentUserUid,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : error ?? this.error,
      cursorUid: clearCursor ? null : cursorUid ?? this.cursorUid,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }

  /// Add user
  FollowingList addUser(FollowingUser user) {
    return copyWith(users: [...users, user], hasMore: true);
  }

  /// Remove user
  FollowingList removeUser(String uid) {
    return copyWith(users: users.where((u) => u.user.uid != uid).toList());
  }

  /// Update user status
  FollowingList updateUserStatus(String uid, FollowingStatus status) {
    return copyWith(
      users: users.map((u) {
        if (u.user.uid == uid) {
          return u.copyWith(status: status);
        }
        return u;
      }).toList(),
    );
  }

  /// Toggle selection
  FollowingList toggleSelection(String uid) {
    return copyWith(
      users: users.map((u) {
        if (u.user.uid == uid) {
          return u.copyWith(isSelected: !u.isSelected);
        }
        return u;
      }).toList(),
    );
  }
}

/// Filter options for following list
enum FollowingFilter { all, mutual, verified, recent }
