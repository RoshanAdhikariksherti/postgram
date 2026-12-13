import 'package:cloud_firestore/cloud_firestore.dart';

class CommentModel {
  final String id;
  final String postId;
  final String authorUid;
  final String authorUsername;
  final String authorDisplayName;
  final String? authorPhotoUrl;
  final String content;
  final String?
  parentCommentId; // Null for top-level, non-null for nested replies
  final String? mediaUrl;
  final int likesCount;
  final List<String> likedByUids;
  final bool isEdited;
  final DateTime createdAt;

  CommentModel({
    required this.id,
    required this.postId,
    required this.authorUid,
    required this.authorUsername,
    required this.authorDisplayName,
    this.authorPhotoUrl,
    required this.content,
    this.parentCommentId,
    this.mediaUrl,
    this.likesCount = 0,
    this.likedByUids = const [],
    this.isEdited = false,
    required this.createdAt,
  });

  /// Prefer the author's name in UI and fall back to the handle for old data.
  String get displayNameOrUsername => authorDisplayName.trim().isNotEmpty
      ? authorDisplayName.trim()
      : authorUsername;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'postId': postId,
      'authorUid': authorUid,
      'authorUsername': authorUsername,
      'authorDisplayName': authorDisplayName,
      'authorPhotoUrl': authorPhotoUrl,
      'content': content,
      'parentCommentId': parentCommentId,
      'mediaUrl': mediaUrl,
      'likesCount': likesCount,
      'likedByUids': likedByUids,
      'isEdited': isEdited,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CommentModel.fromMap(Map<String, dynamic> map, String docId) {
    return CommentModel(
      id: docId,
      postId: map['postId'] ?? '',
      authorUid: map['authorUid'] ?? '',
      authorUsername: map['authorUsername'] ?? '',
      authorDisplayName: map['authorDisplayName'] ?? '',
      authorPhotoUrl: map['authorPhotoUrl'],
      content: map['content'] ?? '',
      parentCommentId: map['parentCommentId'],
      mediaUrl: map['mediaUrl'],
      likesCount: map['likesCount'] ?? 0,
      likedByUids: List<String>.from(map['likedByUids'] ?? []),
      isEdited: map['isEdited'] ?? false,
      createdAt: _parseCreatedAt(map['createdAt']),
    );
  }

  static DateTime _parseCreatedAt(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return DateTime.now();
  }

  CommentModel copyWith({
    String? content,
    int? likesCount,
    List<String>? likedByUids,
    bool? isEdited,
  }) {
    return CommentModel(
      id: id,
      postId: postId,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      content: content ?? this.content,
      parentCommentId: parentCommentId,
      mediaUrl: mediaUrl,
      likesCount: likesCount ?? this.likesCount,
      likedByUids: likedByUids ?? this.likedByUids,
      isEdited: isEdited ?? this.isEdited,
      createdAt: createdAt,
    );
  }
}
