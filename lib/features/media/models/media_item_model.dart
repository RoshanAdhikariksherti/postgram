/// ============================================================================
/// MEDIA ITEM MODEL
/// ============================================================================
///
/// Model for media items (images, videos) in Postgram.
///
/// ============================================================================

class MediaItem {
  final String id;
  final String userId;
  final String username;
  final String? userAvatar;
  final String mediaUrl;
  final String? thumbnailUrl;
  final MediaType type;
  final String? caption;
  final String? location;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isSaved;
  final double? latitude;
  final double? longitude;

  const MediaItem({
    required this.id,
    required this.userId,
    required this.username,
    this.userAvatar,
    required this.mediaUrl,
    this.thumbnailUrl,
    this.type = MediaType.image,
    this.caption,
    this.location,
    required this.createdAt,
    required this.updatedAt,
    this.viewCount = 0,
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.latitude,
    this.longitude,
  });

  MediaItem copyWith({
    String? id,
    String? userId,
    String? username,
    String? userAvatar,
    String? mediaUrl,
    String? thumbnailUrl,
    MediaType? type,
    String? caption,
    String? location,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? viewCount,
    int? likeCount,
    int? commentCount,
    bool? isLiked,
    bool? isSaved,
    double? latitude,
    double? longitude,
  }) {
    return MediaItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      userAvatar: userAvatar ?? this.userAvatar,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      type: type ?? this.type,
      caption: caption ?? this.caption,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  /// Get formatted username with @
  String get formattedUsername => '@$username';

  /// Check if this is an image
  bool get isImage => type == MediaType.image;

  /// Check if this is a video
  bool get isVideo => type == MediaType.video;

  /// Get formatted location display
  String get formattedLocation {
    if (location != null && location!.isNotEmpty) {
      return location!;
    }
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(2)}, ${longitude!.toStringAsFixed(2)}';
    }
    return '';
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'username': username,
        'userAvatar': userAvatar,
        'mediaUrl': mediaUrl,
        'thumbnailUrl': thumbnailUrl,
        'type': type.index,
        'caption': caption,
        'location': location,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'viewCount': viewCount,
        'likeCount': likeCount,
        'commentCount': commentCount,
        'isLiked': isLiked,
        'isSaved': isSaved,
        'latitude': latitude,
        'longitude': longitude,
      };

  /// Create from JSON
  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        username: json['username'] as String? ?? '',
        userAvatar: json['userAvatar'] as String?,
        mediaUrl: json['mediaUrl'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String?,
        type: MediaType.values[json['type'] as int? ?? 0],
        caption: json['caption'] as String?,
        location: json['location'] as String?,
        createdAt: DateTime.parse(
            json['createdAt'] as String? ?? DateTime.now().toIso8601String()),
        updatedAt: DateTime.parse(
            json['updatedAt'] as String? ?? DateTime.now().toIso8601String()),
        viewCount: json['viewCount'] as int? ?? 0,
        likeCount: json['likeCount'] as int? ?? 0,
        commentCount: json['commentCount'] as int? ?? 0,
        isLiked: json['isLiked'] as bool? ?? false,
        isSaved: json['isSaved'] as bool? ?? false,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );
}

/// Media type enum
enum MediaType {
  image,
  video,
  reel,
  story,
}
