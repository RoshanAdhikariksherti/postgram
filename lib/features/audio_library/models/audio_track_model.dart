import 'package:cloud_firestore/cloud_firestore.dart';

/// Audio Track Model for representing audio/sound tracks in the audio library
class AudioTrackModel {
  final String id;
  final String title;
  final String artist;
  final String? artistPhotoUrl;
  final String? coverImageUrl;
  final String audioUrl;
  final Duration duration;
  final bool isVerified;
  final bool isTrending;
  final bool isLiked;
  final int likesCount;
  final int usesCount;
  final DateTime createdAt;
  final String category;
  final String ownerUid;
  final List<String> likedByUids;
  final List<String> savedByUids;

  AudioTrackModel({
    required this.id,
    required this.title,
    required this.artist,
    this.artistPhotoUrl,
    this.coverImageUrl,
    required this.audioUrl,
    required this.duration,
    this.isVerified = false,
    this.isTrending = false,
    this.isLiked = false,
    this.likesCount = 0,
    this.usesCount = 0,
    DateTime? createdAt,
    this.category = 'trending',
    this.ownerUid = '',
    this.likedByUids = const [],
    this.savedByUids = const [],
  }) : createdAt = createdAt ?? DateTime.now();

  /// Create from Firestore document
  factory AudioTrackModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AudioTrackModel(
      id: doc.id,
      title: data['title'] ?? 'Unknown Track',
      artist: data['artist'] ?? 'Unknown Artist',
      artistPhotoUrl: data['artistPhotoUrl'],
      coverImageUrl: data['coverImageUrl'],
      audioUrl: data['audioUrl'] ?? '',
      duration: Duration(
        seconds: data['durationSeconds'] ?? 0,
      ),
      isVerified: data['isVerified'] ?? false,
      isTrending: data['isTrending'] ?? false,
      isLiked: data['isLiked'] ?? false,
      likesCount: data['likesCount'] ?? 0,
      usesCount: data['usesCount'] ?? 0,
      createdAt: switch (data['createdAt']) {
        Timestamp t => t.toDate(),
        String s => DateTime.tryParse(s),
        _ => null,
      },
      category: data['category'] ?? 'trending',
      ownerUid: data['ownerUid'] ?? '',
      likedByUids: List<String>.from(data['likedByUids'] ?? []),
      savedByUids: List<String>.from(data['savedByUids'] ?? []),
    );
  }

  /// Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'artist': artist,
      'artistPhotoUrl': artistPhotoUrl,
      'coverImageUrl': coverImageUrl,
      'audioUrl': audioUrl,
      'durationSeconds': duration.inSeconds,
      'isVerified': isVerified,
      'isTrending': isTrending,
      'isLiked': isLiked,
      'likesCount': likesCount,
      'usesCount': usesCount,
      'createdAt': createdAt.toIso8601String(),
      'category': category,
      'ownerUid': ownerUid,
      'likedByUids': likedByUids,
      'savedByUids': savedByUids,
    };
  }

  /// Format duration as MM:SS
  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Copy with new values
  AudioTrackModel copyWith({
    String? id,
    String? title,
    String? artist,
    String? artistPhotoUrl,
    String? coverImageUrl,
    String? audioUrl,
    Duration? duration,
    bool? isVerified,
    bool? isTrending,
    bool? isLiked,
    int? likesCount,
    int? usesCount,
    DateTime? createdAt,
    String? category,
    String? ownerUid,
    List<String>? likedByUids,
    List<String>? savedByUids,
  }) {
    return AudioTrackModel(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      artistPhotoUrl: artistPhotoUrl ?? this.artistPhotoUrl,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      duration: duration ?? this.duration,
      isVerified: isVerified ?? this.isVerified,
      isTrending: isTrending ?? this.isTrending,
      isLiked: isLiked ?? this.isLiked,
      likesCount: likesCount ?? this.likesCount,
      usesCount: usesCount ?? this.usesCount,
      createdAt: createdAt ?? this.createdAt,
      category: category ?? this.category,
      ownerUid: ownerUid ?? this.ownerUid,
      likedByUids: likedByUids ?? this.likedByUids,
      savedByUids: savedByUids ?? this.savedByUids,
    );
  }

  @override
  String toString() =>
      'AudioTrackModel(id: $id, title: $title, artist: $artist)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AudioTrackModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
