import 'package:cloud_firestore/cloud_firestore.dart';

/// User Suggestion Model for Find People screen
class UserSuggestionModel {
  final String id;
  final String name;
  final String username;
  final String? avatarUrl;
  final bool isVerified;
  final int connectionCount;
  final DateTime? joinedAt;
  final String? bio;

  UserSuggestionModel({
    required this.id,
    required this.name,
    required this.username,
    this.avatarUrl,
    this.isVerified = false,
    this.connectionCount = 0,
    this.joinedAt,
    this.bio,
  });

  // Convert from map
  factory UserSuggestionModel.fromMap(Map<String, dynamic> map) {
    return UserSuggestionModel(
      id: map['id'] ?? '',
      name: (map['displayName'] ?? map['name'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      avatarUrl: (map['photoUrl'] ?? map['avatarUrl']) as String?,
      isVerified: map['isVerified'] == true,
      connectionCount:
          (map['followerCount'] ?? map['connectionCount'] ?? 0) as int,
      joinedAt: _asDateTime(map['createdAt'] ?? map['joinedAt']),
      bio: map['bio'] as String?,
    );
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
  }) {
    return UserSuggestionModel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isVerified: isVerified ?? this.isVerified,
      connectionCount: connectionCount ?? this.connectionCount,
      joinedAt: joinedAt ?? this.joinedAt,
      bio: bio ?? this.bio,
    );
  }
}
