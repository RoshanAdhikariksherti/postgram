import 'package:cloud_firestore/cloud_firestore.dart';

/// Creator data resolved from the reel author's user document.
class ReelCreatorModel {
  final String username;
  final String? displayName;
  final String? profileImageUrl;
  final bool isPrivate;

  ReelCreatorModel({
    required this.username,
    this.displayName,
    this.profileImageUrl,
    this.isPrivate = false,
  });

  String get displayNameOrUsername =>
      displayName?.trim().isNotEmpty == true ? displayName!.trim() : username;

  factory ReelCreatorModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReelCreatorModel(
      username: data['username'] as String? ?? '',
      displayName: data['displayName'] as String?,
      profileImageUrl:
          (data['profileImageUrl'] ??
                  data['photoUrl'] ??
                  data['userAvatar'] ??
                  data['avatarUrl'])
              as String?,
      isPrivate: data['isPrivate'] as bool? ?? false,
    );
  }
}

/// Reel Model - Represents a short vertical video post
///
/// Reels are short-form video content (15-60 seconds) that play
/// in a vertical, full-screen format with scrolling navigation.
class ReelModel {
  final String id;
  final String creatorId;
  final ReelCreatorModel? creator;
  final String videoUrl;
  final String? thumbnailUrl;
  final String title;
  final String caption;
  final List<String> hashtags;
  final List<String> mentions;
  final String? musicId;
  final String? musicName;
  final String? musicArtist;
  final int duration; // in seconds
  final int views;
  final int likes;
  final int comments;
  final int shares;
  final int saves;

  /// Viewer-specific interaction state. These flags are resolved for the
  /// authenticated user and are not part of the public reel document.
  final bool isLiked;
  final bool isSaved;
  final bool isPublic;
  final bool allowComments;
  final bool allowDuet;
  final bool allowRemix;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? location;
  final String? privacySetting; // 'public', 'followers', 'private'
  final String? coverImageUrl;

  ReelModel({
    required this.id,
    required this.creatorId,
    this.creator,
    required this.videoUrl,
    this.thumbnailUrl,
    this.title = '',
    this.caption = '',
    this.hashtags = const [],
    this.mentions = const [],
    this.musicId,
    this.musicName,
    this.musicArtist,
    required this.duration,
    this.views = 0,
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
    this.saves = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.isPublic = true,
    this.allowComments = true,
    this.allowDuet = true,
    this.allowRemix = true,
    required this.createdAt,
    required this.updatedAt,
    this.location,
    this.privacySetting = 'public',
    this.coverImageUrl,
  });

  // Factory from Firestore
  factory ReelModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReelModel(
      id: doc.id,
      creatorId: data['creatorId'] ?? '',
      videoUrl: data['videoUrl'] ?? '',
      thumbnailUrl: data['thumbnailUrl'],
      title: data['title'] ?? '',
      caption: data['caption'] ?? '',
      hashtags: List<String>.from(data['hashtags'] ?? []),
      mentions: List<String>.from(data['mentions'] ?? []),
      musicId: data['musicId'],
      musicName: data['musicName'],
      musicArtist: data['musicArtist'],
      duration: data['duration'] ?? 15,
      views: data['views'] ?? 0,
      likes: data['likes'] ?? 0,
      comments: data['comments'] ?? 0,
      shares: data['shares'] ?? 0,
      saves: data['saves'] ?? 0,
      isPublic: data['isPublic'] ?? true,
      allowComments: data['allowComments'] ?? true,
      allowDuet: data['allowDuet'] ?? true,
      allowRemix: data['allowRemix'] ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      location: data['location'],
      privacySetting: data['privacySetting'] ?? 'public',
      coverImageUrl: data['coverImageUrl'],
    );
  }

  // To Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'creatorId': creatorId,
      'videoUrl': videoUrl,
      'thumbnailUrl': thumbnailUrl,
      'title': title,
      'caption': caption,
      'hashtags': hashtags,
      'mentions': mentions,
      'musicId': musicId,
      'musicName': musicName,
      'musicArtist': musicArtist,
      'duration': duration,
      'views': views,
      'likes': likes,
      'comments': comments,
      'shares': shares,
      'saves': saves,
      'isPublic': isPublic,
      'allowComments': allowComments,
      'allowDuet': allowDuet,
      'allowRemix': allowRemix,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'location': location,
      'privacySetting': privacySetting,
      'coverImageUrl': coverImageUrl,
    };
  }

  // Copy with method
  ReelModel copyWith({
    String? id,
    String? creatorId,
    ReelCreatorModel? creator,
    String? videoUrl,
    String? thumbnailUrl,
    String? caption,
    List<String>? hashtags,
    List<String>? mentions,
    String? musicId,
    String? musicName,
    String? musicArtist,
    int? duration,
    int? views,
    int? likes,
    int? comments,
    int? shares,
    int? saves,
    bool? isLiked,
    bool? isSaved,
    bool? isPublic,
    bool? allowComments,
    bool? allowDuet,
    bool? allowRemix,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? location,
    String? privacySetting,
    String? coverImageUrl,
  }) {
    return ReelModel(
      id: id ?? this.id,
      creatorId: creatorId ?? this.creatorId,
      creator: creator ?? this.creator,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      caption: caption ?? this.caption,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      musicId: musicId ?? this.musicId,
      musicName: musicName ?? this.musicName,
      musicArtist: musicArtist ?? this.musicArtist,
      duration: duration ?? this.duration,
      views: views ?? this.views,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      shares: shares ?? this.shares,
      saves: saves ?? this.saves,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      isPublic: isPublic ?? this.isPublic,
      allowComments: allowComments ?? this.allowComments,
      allowDuet: allowDuet ?? this.allowDuet,
      allowRemix: allowRemix ?? this.allowRemix,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      location: location ?? this.location,
      privacySetting: privacySetting ?? this.privacySetting,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
    );
  }

  // Equatable
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReelModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'ReelModel(id: $id, creatorId: $creatorId, duration: $duration)';
}

/// Reel Comment Model
class ReelCommentModel {
  final String id;
  final String reelId;
  final String userId;
  final String text;
  final int likes;
  final DateTime createdAt;
  final bool isReply;
  final String? parentCommentId;

  ReelCommentModel({
    required this.id,
    required this.reelId,
    required this.userId,
    required this.text,
    this.likes = 0,
    required this.createdAt,
    this.isReply = false,
    this.parentCommentId,
  });

  factory ReelCommentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReelCommentModel(
      id: doc.id,
      reelId: data['reelId'] ?? '',
      userId: data['userId'] ?? '',
      text: data['text'] ?? '',
      likes: data['likes'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isReply: data['isReply'] ?? false,
      parentCommentId: data['parentCommentId'],
    );
  }

  ReelCommentModel copyWith({
    String? id,
    String? reelId,
    String? userId,
    String? text,
    int? likes,
    DateTime? createdAt,
    bool? isReply,
    String? parentCommentId,
  }) {
    return ReelCommentModel(
      id: id ?? this.id,
      reelId: reelId ?? this.reelId,
      userId: userId ?? this.userId,
      text: text ?? this.text,
      likes: likes ?? this.likes,
      createdAt: createdAt ?? this.createdAt,
      isReply: isReply ?? this.isReply,
      parentCommentId: parentCommentId ?? this.parentCommentId,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'reelId': reelId,
      'userId': userId,
      'text': text,
      'likes': likes,
      'createdAt': Timestamp.fromDate(createdAt),
      'isReply': isReply,
      'parentCommentId': parentCommentId,
    };
  }
}

/// Reel Like Model
class ReelLikeModel {
  final String id;
  final String reelId;
  final String userId;
  final DateTime createdAt;

  ReelLikeModel({
    required this.id,
    required this.reelId,
    required this.userId,
    required this.createdAt,
  });

  factory ReelLikeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReelLikeModel(
      id: doc.id,
      reelId: data['reelId'] ?? '',
      userId: data['userId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'reelId': reelId,
      'userId': userId,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// Reel Save Model (Bookmark)
class ReelSaveModel {
  final String id;
  final String reelId;
  final String userId;
  final DateTime savedAt;

  ReelSaveModel({
    required this.id,
    required this.reelId,
    required this.userId,
    required this.savedAt,
  });

  factory ReelSaveModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReelSaveModel(
      id: doc.id,
      reelId: data['reelId'] ?? '',
      userId: data['userId'] ?? '',
      savedAt: (data['savedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'reelId': reelId,
      'userId': userId,
      'savedAt': Timestamp.fromDate(savedAt),
    };
  }
}
