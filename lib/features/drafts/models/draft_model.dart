import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// ============================================================================
/// DRAFT MODEL
/// ============================================================================
///
/// Model for saved post drafts.
///
/// ============================================================================

/// Draft status enum
enum DraftStatus {
  saving,
  saved,
  error,
}

/// Extension for DraftStatus to get display properties
extension DraftStatusExtension on DraftStatus {
  /// Get display name
  String get displayName {
    switch (this) {
      case DraftStatus.saving:
        return 'Saving...';
      case DraftStatus.saved:
        return 'Saved';
      case DraftStatus.error:
        return 'Error';
    }
  }

  /// Get color for status
  Color get color {
    switch (this) {
      case DraftStatus.saving:
        return const Color(0xFF8E54FF); // Violet
      case DraftStatus.saved:
        return const Color(0xFF2FBF71); // Green
      case DraftStatus.error:
        return const Color(0xFFE5484D); // Red
    }
  }

  /// Get icon for status
  IconData get icon {
    switch (this) {
      case DraftStatus.saving:
        return Icons.sync_rounded;
      case DraftStatus.saved:
        return Icons.check_circle_rounded;
      case DraftStatus.error:
        return Icons.error_rounded;
    }
  }
}

/// Draft model for saved posts
class DraftModel {
  final String id;
  final String uid;
  final String username;
  final String displayName;
  final String? photoUrl;
  final String content;
  final String? location;
  final List<String> mediaUrls;
  final List<String> hashtags;
  final List<String> mentions;
  final DraftStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isVerified;

  /// The complete composer state of the draft, so a draft can be restored
  /// with all of its attachments (location, poll, audience, tagged people).
  final Map<String, dynamic>? composerSnapshot;

  const DraftModel({
    required this.id,
    required this.uid,
    required this.username,
    required this.displayName,
    this.photoUrl,
    this.content = '',
    this.location,
    this.mediaUrls = const [],
    this.hashtags = const [],
    this.mentions = const [],
    this.status = DraftStatus.saved,
    required this.createdAt,
    required this.updatedAt,
    this.isVerified = false,
    this.composerSnapshot,
  });

  /// Get time ago for last edited
  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(updatedAt);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      final minutes = difference.inMinutes;
      return minutes == 1 ? '1 minute ago' : '$minutes minutes ago';
    } else if (difference.inDays < 1) {
      final hours = difference.inHours;
      return hours == 1 ? '1 hour ago' : '$hours hours ago';
    } else if (difference.inDays < 2) {
      return 'Yesterday';
    } else {
      final days = difference.inDays;
      return days == 1 ? '1 day ago' : '$days days ago';
    }
  }

  /// Get media count
  int get mediaCount => mediaUrls.length;

  /// Has media
  bool get hasMedia => mediaUrls.isNotEmpty;

  /// Has location
  bool get hasLocation => location != null && location!.isNotEmpty;

  /// Is new (created within last hour)
  bool get isNew => DateTime.now().difference(createdAt).inHours < 1;

  /// Copy with new values
  DraftModel copyWith({
    String? id,
    String? uid,
    String? username,
    String? displayName,
    String? photoUrl,
    String? content,
    String? location,
    List<String>? mediaUrls,
    List<String>? hashtags,
    List<String>? mentions,
    DraftStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isVerified,
    Map<String, dynamic>? composerSnapshot,
  }) {
    return DraftModel(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      content: content ?? this.content,
      location: location ?? this.location,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isVerified: isVerified ?? this.isVerified,
      composerSnapshot: composerSnapshot ?? this.composerSnapshot,
    );
  }

  /// Convert to map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'uid': uid,
      'username': username,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'content': content,
      'location': location,
      'mediaUrls': mediaUrls,
      'hashtags': hashtags,
      'mentions': mentions,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'isVerified': isVerified,
      'composerSnapshot': composerSnapshot,
    };
  }

  /// Create from Firestore document
  factory DraftModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DraftModel(
      id: doc.id,
      uid: data['uid'] as String? ?? '',
      username: data['username'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      content: data['content'] as String? ?? '',
      location: data['location'] as String?,
      mediaUrls: (data['mediaUrls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      hashtags: (data['hashtags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      mentions: (data['mentions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      status: DraftStatus.values.byName(
        data['status'] as String? ?? 'saved',
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isVerified: data['isVerified'] as bool? ?? false,
      composerSnapshot: data['composerSnapshot'] is Map
          ? Map<String, dynamic>.from(data['composerSnapshot'] as Map)
          : null,
    );
  }

  /// Create from Map
  factory DraftModel.fromMap(Map<String, dynamic> map) {
    return DraftModel(
      id: map['id'] as String? ?? '',
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      content: map['content'] as String? ?? '',
      location: map['location'] as String?,
      mediaUrls: (map['mediaUrls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      hashtags: (map['hashtags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      mentions: (map['mentions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      status: DraftStatus.values.byName(
        map['status'] as String? ?? 'saved',
      ),
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String)
          : DateTime.now(),
      isVerified: map['isVerified'] as bool? ?? false,
    );
  }

  @override
  String toString() {
    return 'DraftModel(id: $id, uid: $uid, username: $username, content: ${content.length} chars, mediaCount: $mediaCount, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DraftModel &&
        other.id == id &&
        other.uid == uid &&
        other.username == username &&
        other.displayName == displayName &&
        other.photoUrl == photoUrl &&
        other.content == content &&
        other.location == location &&
        other.mediaUrls == mediaUrls &&
        other.hashtags == hashtags &&
        other.mentions == mentions &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.isVerified == isVerified;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        uid.hashCode ^
        username.hashCode ^
        displayName.hashCode ^
        photoUrl.hashCode ^
        content.hashCode ^
        location.hashCode ^
        mediaUrls.hashCode ^
        hashtags.hashCode ^
        mentions.hashCode ^
        status.hashCode ^
        createdAt.hashCode ^
        updatedAt.hashCode ^
        isVerified.hashCode;
  }
}

/// Sort options for drafts
enum DraftSortOption {
  recent,
  oldest,
  alphabetical,
  mediaFirst,
}

/// Extension for DraftSortOption to get display name
extension DraftSortOptionExtension on DraftSortOption {
  String get displayName {
    switch (this) {
      case DraftSortOption.recent:
        return 'Recent';
      case DraftSortOption.oldest:
        return 'Oldest';
      case DraftSortOption.alphabetical:
        return 'A-Z';
      case DraftSortOption.mediaFirst:
        return 'With Media';
    }
  }

  IconData get icon {
    switch (this) {
      case DraftSortOption.recent:
        return Icons.access_time_rounded;
      case DraftSortOption.oldest:
        return Icons.history_rounded;
      case DraftSortOption.alphabetical:
        return Icons.sort_by_alpha_rounded;
      case DraftSortOption.mediaFirst:
        return Icons.photo_library_rounded;
    }
  }
}
