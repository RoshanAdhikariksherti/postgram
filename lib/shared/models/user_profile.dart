class UserProfile {
  final String uid;
  final String email;
  final String username;
  final String displayName;
  final String? phoneNumber;
  final String? photoUrl;
  final String? coverUrl;
  final String? bio;
  final String? location;
  final String? website;
  final bool isVerified;
  final bool isPrivate;
  final bool isDeactivated;
  final int followersCount;
  final int followingCount;
  final int postsCount;
  final DateTime createdAt;
  final int mutualFollowers;
  final DateTime requestedAt;

  UserProfile({
    required this.uid,
    required this.email,
    required this.username,
    required this.displayName,
    this.phoneNumber,
    this.photoUrl,
    this.coverUrl,
    this.bio,
    this.location,
    this.website,
    this.isVerified = false,
    this.isPrivate = false,
    this.isDeactivated = false,
    this.followersCount = 0,
    this.followingCount = 0,
    this.postsCount = 0,
    required this.createdAt,
    this.mutualFollowers = 0,
    DateTime? requestedAt,
  }) : requestedAt = requestedAt ?? DateTime.now();

  /// Prefer the profile name; use the handle only when the name is missing.
  String get displayNameOrUsername =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'username': username,
      'displayName': displayName,
      if (phoneNumber?.trim().isNotEmpty ?? false)
        'phoneNumber': phoneNumber!.trim(),
      'photoUrl': photoUrl,
      'coverUrl': coverUrl,
      'bio': bio,
      'location': location,
      'website': website,
      'isVerified': isVerified,
      'isPrivate': isPrivate,
      'isDeactivated': isDeactivated,
      'followersCount': followersCount,
      'followingCount': followingCount,
      'postsCount': postsCount,
      'createdAt': createdAt.toIso8601String(),
      'mutualFollowers': mutualFollowers,
      'requestedAt': requestedAt.toIso8601String(),
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, String docId) {
    return UserProfile(
      uid: docId,
      email: map['email'] ?? '',
      username: map['username'] ?? '',
      displayName: map['displayName'] ?? map['username'] ?? 'Postgram User',
      phoneNumber: map['phoneNumber'] as String?,
      photoUrl: map['photoUrl'],
      coverUrl: map['coverUrl'],
      bio: map['bio'],
      location: map['location'],
      website: map['website'],
      isVerified: map['isVerified'] ?? false,
      isPrivate: map['isPrivate'] ?? false,
      isDeactivated: map['isDeactivated'] ?? false,
      followersCount: map['followersCount'] ?? 0,
      followingCount: map['followingCount'] ?? 0,
      postsCount: map['postsCount'] ?? 0,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      mutualFollowers: map['mutualFollowers'] ?? 0,
      requestedAt: map['requestedAt'] != null
          ? DateTime.tryParse(map['requestedAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  UserProfile copyWith({
    String? username,
    String? displayName,
    String? phoneNumber,
    String? photoUrl,
    String? coverUrl,
    String? bio,
    String? location,
    String? website,
    bool? isVerified,
    bool? isPrivate,
    bool? isDeactivated,
    int? followersCount,
    int? followingCount,
    int? postsCount,
    int? mutualFollowers,
    DateTime? requestedAt,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      bio: bio ?? this.bio,
      location: location ?? this.location,
      website: website ?? this.website,
      isVerified: isVerified ?? this.isVerified,
      isPrivate: isPrivate ?? this.isPrivate,
      isDeactivated: isDeactivated ?? this.isDeactivated,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      postsCount: postsCount ?? this.postsCount,
      createdAt: createdAt,
      mutualFollowers: mutualFollowers ?? this.mutualFollowers,
      requestedAt: requestedAt ?? this.requestedAt,
    );
  }
}
