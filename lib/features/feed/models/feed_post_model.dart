import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/features/posts/models/post_model.dart';
import 'package:postgram/shared/models/post_model.dart' as shared;

/// ============================================================================
/// FEED POST MODEL
/// ============================================================================
///
/// Extended post model for feed-specific features including different media types
///
/// ============================================================================

enum PostMediaType { text, image, carousel, audio, video }

class FeedPost {
  final String id;
  final String userId;
  final String username;
  final String? displayName;
  final String? userAvatar;
  final String caption;
  final PostMediaType mediaType;
  final String? imageUrl;
  final List<String>? carouselUrls;
  final String? audioUrl;
  final String? audioTitle;
  final String? audioThumbnail;
  final Duration? audioDuration;
  final int? audioPlaybackPosition;
  final String? videoUrl;
  final String? videoThumbnail;
  final Duration? videoDuration;
  final int? videoPlaybackPosition;
  final List<String>? hashtags;
  final String? pollId;
  /// Snapshotted poll expiry; a poll post whose poll has ended is hidden from
  /// the feed. Null for legacy docs — resolved live by the feed repository.
  final DateTime? pollEndsAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int likeCount;
  final int loveCount;
  final int commentCount;
  final int shareCount;
  final int saveCount;
  final bool isLiked;
  final bool isLoved;
  final bool isSaved;
  final bool isReposted;
  final List<String> likedByUids;
  final List<String> lovedByUids;
  final bool isPublic;
  final String? location;
  final bool isVerified;

  /// True when this feed item is a Reel injected into the For You feed. The
  /// home card routes a reel tap to the reel viewer instead of the post detail.
  final bool isReel;

  FeedPost({
    required this.id,
    required this.userId,
    required this.username,
    this.displayName,
    this.userAvatar,
    required this.caption,
    this.mediaType = PostMediaType.text,
    this.imageUrl,
    this.carouselUrls,
    this.audioUrl,
    this.audioTitle,
    this.audioThumbnail,
    this.audioDuration,
    this.audioPlaybackPosition,
    this.videoUrl,
    this.videoThumbnail,
    this.videoDuration,
    this.videoPlaybackPosition,
    this.hashtags,
    this.pollId,
    this.pollEndsAt,
    required this.createdAt,
    required this.updatedAt,
    this.likeCount = 0,
    this.loveCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.saveCount = 0,
    this.isLiked = false,
    this.isLoved = false,
    this.isSaved = false,
    this.isReposted = false,
    this.likedByUids = const [],
    this.lovedByUids = const [],
    this.isPublic = true,
    this.location,
    this.isVerified = false,
    this.isReel = false,
  });

  /// Create from Post model
  factory FeedPost.fromPost(Post post) {
    return FeedPost(
      id: post.id,
      userId: post.userId,
      username: post.username,
      displayName: post.displayName,
      userAvatar: post.userAvatar,
      caption: post.caption,
      mediaType: _determineMediaType(post),
      imageUrl: post.imageUrl,
      carouselUrls: null,
      audioUrl: null,
      audioTitle: null,
      audioThumbnail: null,
      audioDuration: null,
      audioPlaybackPosition: 0,
      videoUrl: null,
      videoThumbnail: null,
      videoDuration: null,
      videoPlaybackPosition: 0,
      hashtags: post.hashtags,
      createdAt: post.createdAt,
      updatedAt: post.updatedAt,
      likeCount: post.likeCount,
      commentCount: post.commentCount,
      shareCount: post.shareCount,
      saveCount: post.saveCount,
      isLiked: post.isLiked,
      isSaved: post.isSaved,
      likedByUids: post.likedBy,
      isPublic: post.isPublic,
      location: post.location,
      isVerified: false,
    );
  }

  /// Create from the canonical shared post model.
  factory FeedPost.fromSharedPost(shared.PostModel post) {
    final mediaUrls = post.mediaUrls;
    return FeedPost(
      id: post.id,
      userId: post.authorUid,
      username: post.authorUsername,
      displayName: post.authorDisplayName,
      userAvatar: post.authorPhotoUrl,
      caption: post.content,
      mediaType: post.videoUrl != null
          ? PostMediaType.video
          : mediaUrls.length > 1
          ? PostMediaType.carousel
          : mediaUrls.isNotEmpty
          ? PostMediaType.image
          : PostMediaType.text,
      imageUrl: mediaUrls.length == 1 ? mediaUrls.single : null,
      carouselUrls: mediaUrls.length > 1 ? mediaUrls : null,
      videoUrl: post.videoUrl,
      hashtags: post.hashtags,
      pollId: post.pollId,
      pollEndsAt: post.pollEndsAt,
      createdAt: post.createdAt,
      updatedAt: post.createdAt,
      likeCount: post.likesCount,
      commentCount: post.commentsCount,
      shareCount: post.repostsCount,
      isPublic: post.audience != 'private',
      location: post.location,
      isVerified: post.authorIsVerified,
      likedByUids: post.likedByUids,
    );
  }

  /// Create from a Firestore document.
  ///
  /// New documents use the shared [shared.PostModel] field names. Legacy feed
  /// field names and Firestore timestamps remain readable for stored data.
  factory FeedPost.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data();
    return FeedPost.fromMap(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
      doc.id,
    );
  }

  factory FeedPost.fromMap(Map<String, dynamic> data, String docId) {
    final mediaUrls = _stringList(data['mediaUrls']) ?? <String>[];
    final legacyCarousel = _stringList(data['carouselUrls']);
    final legacyImage = _optionalString(data['imageUrl']);
    final audioUrl = _optionalString(data['audioUrl']);
    final videoUrl = _optionalString(data['videoUrl']);
    final createdAt = _parseDate(data['createdAt']) ?? DateTime.now();
    final audience = _optionalString(data['audience']);

    return FeedPost(
      id: docId,
      userId: _string(data, 'authorUid', legacyKey: 'userId'),
      username: _string(data, 'authorUsername', legacyKey: 'username'),
      displayName:
          _optionalString(data['authorDisplayName']) ??
          _optionalString(data['displayName']),
      userAvatar:
          _optionalString(data['authorPhotoUrl']) ??
          _optionalString(data['userAvatar']),
      caption: _string(data, 'content', legacyKey: 'caption'),
      mediaType:
          _parseMediaType(data['mediaType']) ??
          _inferMediaType(
            videoUrl: videoUrl,
            audioUrl: audioUrl,
            imageUrl: legacyImage,
            carouselUrls: legacyCarousel,
            mediaUrls: mediaUrls,
          ),
      imageUrl:
          legacyImage ??
          (mediaUrls.length == 1
              ? mediaUrls.single
              : legacyCarousel == null && mediaUrls.isNotEmpty
              ? mediaUrls.first
              : null),
      carouselUrls: legacyCarousel != null && legacyCarousel.isNotEmpty
          ? legacyCarousel
          : mediaUrls.length > 1
          ? mediaUrls
          : null,
      audioUrl: audioUrl,
      audioTitle: _optionalString(data['audioTitle']),
      audioThumbnail: _optionalString(data['audioThumbnail']),
      audioDuration: _parseDuration(data['audioDuration']),
      audioPlaybackPosition: _intValue(
        data['audioPlaybackPosition'],
        fallback: 0,
      ),
      videoUrl: videoUrl,
      videoThumbnail: _optionalString(data['videoThumbnail']),
      videoDuration: _parseDuration(data['videoDuration']),
      videoPlaybackPosition: _intValue(
        data['videoPlaybackPosition'],
        fallback: 0,
      ),
      hashtags: _stringList(data['hashtags']),
      pollId: _optionalString(data['pollId']),
      pollEndsAt: _parseDate(data['pollEndsAt']),
      createdAt: createdAt,
      updatedAt: _parseDate(data['updatedAt']) ?? createdAt,
      likeCount: _intValue(data['likesCount'] ?? data['likeCount']),
      loveCount: _intValue(
        data['lovesCount'] ?? data['loveCount'],
      ),
      commentCount: _intValue(data['commentsCount'] ?? data['commentCount']),
      shareCount: _intValue(data['repostsCount'] ?? data['shareCount']),
      saveCount: _intValue(data['saveCount']),
      isLiked: _boolValue(data['isLiked'], fallback: false),
      isLoved: _boolValue(data['isLoved'], fallback: false),
      isSaved: _boolValue(data['isSaved'], fallback: false),
      isReposted: _boolValue(data['isReposted'], fallback: false),
      likedByUids:
          _stringList(data['likedByUids']) ??
          _stringList(data['likedBy']) ??
          [],
      lovedByUids: _stringList(data['lovedByUids']) ?? [],
      isPublic: audience != null
          ? audience != 'private'
          : _boolValue(data['isPublic'], fallback: true),
      location: _optionalString(data['location']),
      isVerified: _boolValue(data['authorIsVerified'] ?? data['isVerified']),
    );
  }

  /// Convert to the canonical shared post schema used by post repositories.
  Map<String, dynamic> toFirestore() => toSharedPost().toMap();

  shared.PostModel toSharedPost({String? currentUserId}) {
    return shared.PostModel(
      id: id,
      authorUid: userId,
      authorUsername: username,
      authorDisplayName: displayNameOrUsername,
      authorPhotoUrl: userAvatar,
      authorIsVerified: isVerified,
      content: caption,
      mediaUrls: <String>[
        if (imageUrl?.isNotEmpty ?? false) imageUrl!,
        ...?carouselUrls,
        if (audioThumbnail?.isNotEmpty ?? false) audioThumbnail!,
        if (videoThumbnail?.isNotEmpty ?? false) videoThumbnail!,
      ],
      videoUrl: videoUrl,
      pollId: pollId,
      hashtags: allHashtags,
      location: location,
      audience: isPublic ? 'public' : 'private',
      likesCount: likeCount,
      commentsCount: commentCount,
      repostsCount: shareCount,
      likedByUids: likedByUids.isNotEmpty
          ? likedByUids
          : isLiked && currentUserId != null
          ? [currentUserId]
          : [],
      createdAt: createdAt,
    );
  }

  /// Create a copy with updated values
  FeedPost copyWith({
    String? id,
    String? userId,
    String? username,
    String? displayName,
    String? userAvatar,
    String? caption,
    PostMediaType? mediaType,
    String? imageUrl,
    List<String>? carouselUrls,
    String? audioUrl,
    String? audioTitle,
    String? audioThumbnail,
    Duration? audioDuration,
    int? audioPlaybackPosition,
    String? videoUrl,
    String? videoThumbnail,
    Duration? videoDuration,
    int? videoPlaybackPosition,
    List<String>? hashtags,
    String? pollId,
    DateTime? pollEndsAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? likeCount,
    int? loveCount,
    int? commentCount,
    int? shareCount,
    int? saveCount,
    bool? isLiked,
    bool? isLoved,
    bool? isSaved,
    bool? isReposted,
    List<String>? likedByUids,
    bool? isPublic,
    String? location,
    bool? isVerified,
    bool? isReel,
  }) {
    return FeedPost(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      userAvatar: userAvatar ?? this.userAvatar,
      caption: caption ?? this.caption,
      mediaType: mediaType ?? this.mediaType,
      imageUrl: imageUrl ?? this.imageUrl,
      carouselUrls: carouselUrls ?? this.carouselUrls,
      audioUrl: audioUrl ?? this.audioUrl,
      audioTitle: audioTitle ?? this.audioTitle,
      audioThumbnail: audioThumbnail ?? this.audioThumbnail,
      audioDuration: audioDuration ?? this.audioDuration,
      audioPlaybackPosition:
          audioPlaybackPosition ?? this.audioPlaybackPosition,
      videoUrl: videoUrl ?? this.videoUrl,
      videoThumbnail: videoThumbnail ?? this.videoThumbnail,
      videoDuration: videoDuration ?? this.videoDuration,
      videoPlaybackPosition:
          videoPlaybackPosition ?? this.videoPlaybackPosition,
      hashtags: hashtags ?? this.hashtags,
      pollId: pollId ?? this.pollId,
      pollEndsAt: pollEndsAt ?? this.pollEndsAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likeCount: likeCount ?? this.likeCount,
      loveCount: loveCount ?? this.loveCount,
      commentCount: commentCount ?? this.commentCount,
      shareCount: shareCount ?? this.shareCount,
      saveCount: saveCount ?? this.saveCount,
      isLiked: isLiked ?? this.isLiked,
      isLoved: isLoved ?? this.isLoved,
      isSaved: isSaved ?? this.isSaved,
      isReposted: isReposted ?? this.isReposted,
      likedByUids: likedByUids ?? this.likedByUids,
      isPublic: isPublic ?? this.isPublic,
      location: location ?? this.location,
      isVerified: isVerified ?? this.isVerified,
      isReel: isReel ?? this.isReel,
    );
  }

  /// Get formatted timestamp (e.g., "3h ago", "10h ago")
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else if (difference.inDays < 30) {
      return '${(difference.inDays / 7).floor()}w ago';
    } else if (difference.inDays < 365) {
      return '${(difference.inDays / 30).floor()}m ago';
    } else {
      return '${(difference.inDays / 365).floor()}y ago';
    }
  }

  /// Format number with suffix (K, M, B)
  String formatCount(int count) {
    if (count >= 1000000000) {
      return '${(count / 1000000000).toStringAsFixed(1)}B';
    } else if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  /// Get like count formatted
  String get formattedLikeCount => formatCount(likeCount);

  /// Get comment count formatted
  String get formattedCommentCount => formatCount(commentCount);

  /// Get share count formatted
  String get formattedShareCount => formatCount(shareCount);

  /// Extract hashtags from caption if not explicitly set
  List<String> get allHashtags {
    if (hashtags != null && hashtags!.isNotEmpty) {
      return hashtags!;
    }

    final regex = RegExp(r'#(\w+)');
    final matches = regex.allMatches(caption);
    return matches.map((match) => '#${match.group(1)}').toList();
  }

  /// Check if post has media
  bool get hasMedia =>
      imageUrl != null ||
      (carouselUrls != null && carouselUrls!.isNotEmpty) ||
      audioUrl != null ||
      videoUrl != null;

  /// Check if post has image
  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  /// Check if post has carousel
  bool get hasCarousel => carouselUrls != null && carouselUrls!.isNotEmpty;

  /// Check if post has audio
  bool get hasAudio => audioUrl != null && audioUrl!.isNotEmpty;

  /// Check if post has video
  bool get hasVideo => videoUrl != null && videoUrl!.isNotEmpty;

  /// Get display name or username
  String get displayNameOrUsername {
    final name = displayName?.trim();
    return name == null || name.isEmpty ? username : name;
  }

  /// Helper to determine media type from Post
  static PostMediaType _determineMediaType(Post post) {
    if (post.imageUrl != null) {
      return PostMediaType.image;
    }
    return PostMediaType.text;
  }

  /// Parse an explicit legacy media type, or infer it from canonical fields.
  static PostMediaType? _parseMediaType(Object? type) {
    switch (type) {
      case 'carousel':
        return PostMediaType.carousel;
      case 'audio':
        return PostMediaType.audio;
      case 'video':
        return PostMediaType.video;
      case 'image':
        return PostMediaType.image;
      case 'text':
        return PostMediaType.text;
      default:
        return null;
    }
  }

  static PostMediaType _inferMediaType({
    String? videoUrl,
    String? audioUrl,
    String? imageUrl,
    List<String>? carouselUrls,
    required List<String> mediaUrls,
  }) {
    if (videoUrl?.isNotEmpty ?? false) return PostMediaType.video;
    if (audioUrl?.isNotEmpty ?? false) return PostMediaType.audio;
    if ((carouselUrls?.isNotEmpty ?? false) || mediaUrls.length > 1) {
      return PostMediaType.carousel;
    }
    if ((imageUrl?.isNotEmpty ?? false) || mediaUrls.isNotEmpty) {
      return PostMediaType.image;
    }
    return PostMediaType.text;
  }
}

String? _optionalString(Object? value) => value is String ? value : null;

String _string(
  Map<String, dynamic> data,
  String key, {
  String? legacyKey,
  String fallback = '',
}) {
  final value = data[key];
  if (value is String) return value;
  final legacyValue = legacyKey == null ? null : data[legacyKey];
  return legacyValue is String ? legacyValue : fallback;
}

int _intValue(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _boolValue(Object? value, {bool fallback = false}) {
  return value is bool ? value : fallback;
}

List<String>? _stringList(Object? value) {
  if (value is! List) return null;
  return value.whereType<String>().toList();
}

DateTime? _parseDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

Duration? _parseDuration(Object? value) {
  final milliseconds = _intValue(value, fallback: -1);
  return milliseconds < 0 ? null : Duration(milliseconds: milliseconds);
}

/// Adapts the shared post model to the model used by the existing post card.
extension SharedPostModelCardAdapter on shared.PostModel {
  Post toCardPost() {
    return Post(
      id: id,
      userId: authorUid,
      username: authorUsername,
      displayName: authorDisplayName,
      userAvatar: authorPhotoUrl,
      caption: content,
      imageUrl: mediaUrls.isNotEmpty ? mediaUrls.first : null,
      hashtags: hashtags,
      createdAt: createdAt,
      updatedAt: createdAt,
      likeCount: likesCount,
      commentCount: commentsCount,
      shareCount: repostsCount,
      isPublic: audience != 'private',
      location: location,
    );
  }
}
