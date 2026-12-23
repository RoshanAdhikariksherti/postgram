import 'package:cloud_firestore/cloud_firestore.dart';

/// Why an account surfaced in the discovery / find-people list.
enum SuggestionReason {
  /// None of the personalized signals applied (raw popularity / fallback).
  none,

  /// People the current user follows also follow this account.
  mutualFriends,

  /// The account's interests overlap the current user's selected interests.
  sharedInterest,

  /// High follower count (used as a fallback signal).
  popular;

  /// Human-readable label for the UI. Returns null when there is nothing to
  /// show, so screens can hide the reason line entirely.
  String? label(int mutualCount, {String? interestName}) {
    switch (this) {
      case SuggestionReason.mutualFriends:
        if (mutualCount <= 0) return null;
        return mutualCount == 1
            ? '1 person you follow follows this account'
            : '$mutualCount people you follow follow this account';
      case SuggestionReason.sharedInterest:
        return interestName == null
            ? 'Follows a topic you like'
            : 'Also into $interestName';
      case SuggestionReason.popular:
        return 'Popular on Postgram';
      case SuggestionReason.none:
        return null;
    }
  }
}

/// User Suggestion Model for Find People / Suggested For You screens.
class UserSuggestionModel {
  final String id;
  final String name;
  final String username;
  final String? avatarUrl;
  final bool isVerified;

  /// Number of followers shown on the tile (source of truth: `followersCount`).
  final int connectionCount;
  final DateTime? joinedAt;
  final String? bio;

  /// How many of the current user's followed accounts also follow this user.
  final int mutualCount;

  /// How many of the current user's interests this account shares.
  final int interestOverlap;

  /// The account's own interest topic ids (for matching / display).
  final List<String> interests;

  /// Private accounts send a follow request instead of a direct follow.
  final bool isPrivate;

  /// Whether the account is currently deactivated (filtered out upstream, but
  /// kept on the model so callers can double-check).
  final bool isDeactivated;

  /// The dominant reason this account was suggested.
  final SuggestionReason reason;

  UserSuggestionModel({
    required this.id,
    required this.name,
    required this.username,
    this.avatarUrl,
    this.isVerified = false,
    this.connectionCount = 0,
    this.joinedAt,
    this.bio,
    this.mutualCount = 0,
    this.interestOverlap = 0,
    this.interests = const [],
    this.isPrivate = false,
    this.isDeactivated = false,
    this.reason = SuggestionReason.none,
  });

  /// Compact follower count for display (e.g. 1200 -> "1.2K", 12000 -> "12K").
  String get followersLabel {
    final n = connectionCount;
    if (n >= 1000000) {
      final m = n / 1000000;
      return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
    }
    if (n >= 1000) {
      final k = n / 1000;
      return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
    }
    return '$n';
  }

  /// Non-null "why this account" line for list tiles; falls back to the
  /// follower count. Defined on the model so every discovery surface (find
  /// people, suggested for you, popular accounts) shares one implementation.
  String get reasonLabel => matchReasonLabel ?? '$followersLabel followers';

  /// A short label describing why this account was suggested, or null.
  String? get matchReasonLabel {
    final name = reason == SuggestionReason.sharedInterest
        ? _firstMatchedInterestName
        : null;
    return reason.label(mutualCount, interestName: name);
  }

  String? _firstMatchedInterestName;

  /// Attach the resolved shared-interest display name (set by the repository
  /// when the reason is [SuggestionReason.sharedInterest]).
  UserSuggestionModel withInterestName(String? name) {
    final copy = copyWith();
    copy._firstMatchedInterestName = name;
    return copy;
  }

  // Convert from map. Reads the canonical Firestore keys used by the users
  // collection (followersCount / photoUrl / displayName) with legacy fallbacks.
  factory UserSuggestionModel.fromMap(Map<String, dynamic> map) {
    return UserSuggestionModel(
      id: (map['id'] ?? '').toString(),
      name: (map['displayName'] ?? map['name'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      avatarUrl: (map['photoUrl'] ?? map['avatarUrl']) as String?,
      isVerified: map['isVerified'] == true,
      // The users document stores the follower total under `followersCount`.
      // `followerCount` / `connectionCount` are accepted only as fallbacks so
      // older payloads still render a number.
      connectionCount: _asInt(
        map['followersCount'] ?? map['followerCount'] ?? map['connectionCount'],
      ),
      joinedAt: _asDateTime(map['createdAt'] ?? map['joinedAt']),
      bio: map['bio'] as String?,
      mutualCount: _asInt(map['mutualCount']),
      interestOverlap: _asInt(map['interestOverlap']),
      interests: _asStringList(map['interests']),
      isPrivate: map['isPrivate'] == true,
      isDeactivated: map['isDeactivated'] == true,
      reason: _asReason(map['reason']),
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static List<String> _asStringList(Object? value) {
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    return const [];
  }

  static SuggestionReason _asReason(Object? value) {
    if (value is SuggestionReason) return value;
    if (value is String) {
      return SuggestionReason.values.firstWhere(
        (r) => r.name == value,
        orElse: () => SuggestionReason.none,
      );
    }
    return SuggestionReason.none;
  }

  static DateTime? _asDateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }
    return null;
  }

  // Convert to map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'avatarUrl': avatarUrl,
      'isVerified': isVerified,
      'connectionCount': connectionCount,
      'joinedAt': joinedAt?.toIso8601String(),
      'bio': bio,
      'mutualCount': mutualCount,
      'interestOverlap': interestOverlap,
      'interests': interests,
      'isPrivate': isPrivate,
      'isDeactivated': isDeactivated,
      'reason': reason.name,
    };
  }

  UserSuggestionModel copyWith({
    String? id,
    String? name,
    String? username,
    String? avatarUrl,
    bool? isVerified,
    int? connectionCount,
    DateTime? joinedAt,
    String? bio,
    int? mutualCount,
    int? interestOverlap,
    List<String>? interests,
    bool? isPrivate,
    bool? isDeactivated,
    SuggestionReason? reason,
  }) {
    final copy = UserSuggestionModel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isVerified: isVerified ?? this.isVerified,
      connectionCount: connectionCount ?? this.connectionCount,
      joinedAt: joinedAt ?? this.joinedAt,
      bio: bio ?? this.bio,
      mutualCount: mutualCount ?? this.mutualCount,
      interestOverlap: interestOverlap ?? this.interestOverlap,
      interests: interests ?? this.interests,
      isPrivate: isPrivate ?? this.isPrivate,
      isDeactivated: isDeactivated ?? this.isDeactivated,
      reason: reason ?? this.reason,
    );
    copy._firstMatchedInterestName = _firstMatchedInterestName;
    return copy;
  }
}
