import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/shared/models/post_model.dart';

/// ============================================================================
/// PROFILE MEDIA MODEL
/// ============================================================================
///
/// Model for media items in a user's profile
///
/// ============================================================================

/// Media type enum
enum ProfileMediaType { image, video, audio }

/// Profile media item model
class ProfileMedia {
  final String id;
  final String postId;
  final ProfileMediaType type;
  final String url;
  final String? thumbnailUrl;
  final Duration? duration;
  final DateTime createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isSaved;
  final bool isReel;
  final int itemsInPost; // For carousel posts, how many items
  final int indexInPost; // Index in the carousel (0 for single items)

  ProfileMedia({
    required this.id,
    required this.postId,
    required this.type,
    required this.url,
    this.thumbnailUrl,
    this.duration,
    required this.createdAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.isReel = false,
    this.itemsInPost = 1,
    this.indexInPost = 0,
  });

  /// Create from Firestore document
  factory ProfileMedia.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ProfileMedia(
      id: doc.id,
      postId: data['postId'] as String? ?? '',
      type: _parseMediaType(data['type'] as String? ?? 'image'),
      url: data['url'] as String? ?? '',
      thumbnailUrl: data['thumbnailUrl'] as String?,
      duration: data['duration'] != null
          ? Duration(milliseconds: data['duration'] as int)
          : null,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      likeCount: data['likeCount'] as int? ?? 0,
      commentCount: data['commentCount'] as int? ?? 0,
      isLiked: data['isLiked'] as bool? ?? false,
      isSaved: data['isSaved'] as bool? ?? false,
      isReel: data['isReel'] as bool? ?? false,
      itemsInPost: data['itemsInPost'] as int? ?? 1,
      indexInPost: data['indexInPost'] as int? ?? 0,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'type': type.toString().split('.').last,
      'url': url,
      'thumbnailUrl': thumbnailUrl,
      'duration': duration?.inMilliseconds,
      'createdAt': Timestamp.fromDate(createdAt),
      'likeCount': likeCount,
      'commentCount': commentCount,
      'isLiked': isLiked,
      'isSaved': isSaved,
      'isReel': isReel,
      'itemsInPost': itemsInPost,
      'indexInPost': indexInPost,
    };
  }

  /// Create a copy with updated values
  ProfileMedia copyWith({
    String? id,
    String? postId,
    ProfileMediaType? type,
    String? url,
    String? thumbnailUrl,
    Duration? duration,
    DateTime? createdAt,
    int? likeCount,
    int? commentCount,
    bool? isLiked,
    bool? isSaved,
    bool? isReel,
    int? itemsInPost,
    int? indexInPost,
  }) {
    return ProfileMedia(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      type: type ?? this.type,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      duration: duration ?? this.duration,
      createdAt: createdAt ?? this.createdAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      isReel: isReel ?? this.isReel,
      itemsInPost: itemsInPost ?? this.itemsInPost,
      indexInPost: indexInPost ?? this.indexInPost,
    );
  }

  /// Check if this is part of a carousel
  bool get isPartOfCarousel => itemsInPost > 1;

  /// Check if this is a single media item
  bool get isSingle => itemsInPost == 1;

  /// Get display count for carousel items
  int get displayCount => isPartOfCarousel ? itemsInPost : 0;

  /// Format duration as string (mm:ss)
  String get formattedDuration {
    if (duration == null) return '';
    final minutes = duration!.inMinutes.remainder(60);
    final seconds = duration!.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Format like count with suffix
  String get formattedLikeCount {
    if (likeCount >= 1000000) {
      return '${(likeCount / 1000000).toStringAsFixed(1)}M';
    } else if (likeCount >= 1000) {
      return '${(likeCount / 1000).toStringAsFixed(1)}K';
    }
    return likeCount.toString();
  }

  /// Helper to parse media type from string
  static ProfileMediaType _parseMediaType(String type) {
    switch (type.toLowerCase()) {
      case 'video':
        return ProfileMediaType.video;
      case 'audio':
        return ProfileMediaType.audio;
      default:
        return ProfileMediaType.image;
    }
  }
}

/// Every uploaded image/GIF and video attached to a post.
List<ProfileMedia> profileMediaFromPosts(List<PostModel> posts) {
  final media = <ProfileMedia>[];
  for (final post in posts) {
    final videoUrl = post.videoUrl?.trim() ?? '';
    if (videoUrl.isNotEmpty) {
      media.add(
        ProfileMedia(
          id: '${post.id}_video',
          postId: post.id,
          type: ProfileMediaType.video,
          url: videoUrl,
          thumbnailUrl: post.mediaUrls.isNotEmpty ? post.mediaUrls.first : null,
          createdAt: post.createdAt,
          likeCount: post.likesCount,
          commentCount: post.commentsCount,
        ),
      );
    }

    for (var index = 0; index < post.mediaUrls.length; index++) {
      final url = post.mediaUrls[index].trim();
      if (url.isEmpty) continue;
      media.add(
        ProfileMedia(
          id: '${post.id}_image_$index',
          postId: post.id,
          type: ProfileMediaType.image,
          url: url,
          createdAt: post.createdAt,
          likeCount: post.likesCount,
          commentCount: post.commentsCount,
          itemsInPost: post.mediaUrls.length,
          indexInPost: index,
        ),
      );
    }
  }
  return media;
}

/// Reel uploads live in their own Firestore collection, outside post media.
List<ProfileMedia> profileMediaFromReels(List<ReelModel> reels) {
  return reels
      .where((reel) => reel.videoUrl.trim().isNotEmpty)
      .map(
        (reel) => ProfileMedia(
          id: 'reel_${reel.id}',
          postId: reel.id,
          type: ProfileMediaType.video,
          url: reel.videoUrl,
          thumbnailUrl: reel.thumbnailUrl,
          duration: Duration(seconds: reel.duration),
          createdAt: reel.createdAt,
          likeCount: reel.likes,
          commentCount: reel.comments,
          isReel: true,
        ),
      )
      .toList();
}

/// Profile stats model
class ProfileStats {
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final int mediaCount;

  ProfileStats({
    required this.postsCount,
    required this.followersCount,
    required this.followingCount,
    required this.mediaCount,
  });

  /// Empty stats used when nothing is known yet.
  factory ProfileStats.empty() {
    return ProfileStats(
      postsCount: 0,
      followersCount: 0,
      followingCount: 0,
      mediaCount: 0,
    );
  }

  /// Format count with suffix
  String formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }
}
