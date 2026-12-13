import 'package:cloud_firestore/cloud_firestore.dart';

/// ============================================================================
/// COMMENT MODEL
/// ============================================================================
///
/// Model for comments on posts in Postgram.
///
/// ============================================================================

class Comment {
  final String id;
  final String postId;
  final String userId;
  final String username;
  final String? displayName;
  final String? userAvatar;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int likeCount;
  final bool isLiked;
  final String? parentId; // For nested replies
  final List<Comment>? replies;

  Comment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.username,
    this.displayName,
    this.userAvatar,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.likeCount = 0,
    this.isLiked = false,
    this.parentId,
    this.replies,
  });

  String get displayNameOrUsername =>
      displayName?.trim().isNotEmpty == true ? displayName!.trim() : username;

  /// Create from Firestore document
  factory Comment.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Comment(
      id: doc.id,
      postId: data['postId'] as String? ?? '',
      userId: data['userId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      displayName: data['displayName'] as String?,
      userAvatar: data['userAvatar'] as String?,
      text: data['text'] as String? ?? '',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      likeCount: data['likeCount'] as int? ?? 0,
      isLiked: data['isLiked'] as bool? ?? false,
      parentId: data['parentId'] as String?,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'userId': userId,
      'username': username,
      'displayName': displayName,
      'userAvatar': userAvatar,
      'text': text,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'likeCount': likeCount,
      'isLiked': isLiked,
      'parentId': parentId,
    };
  }

  /// Create a copy with updated values
  Comment copyWith({
    String? id,
    String? postId,
    String? userId,
    String? username,
    String? displayName,
    String? userAvatar,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? likeCount,
    bool? isLiked,
    String? parentId,
    List<Comment>? replies,
  }) {
    return Comment(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      userAvatar: userAvatar ?? this.userAvatar,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      parentId: parentId ?? this.parentId,
      replies: replies ?? this.replies,
    );
  }

  /// Get formatted timestamp
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else if (difference.inDays < 30) {
      return '${(difference.inDays / 7).floor()}w';
    } else if (difference.inDays < 365) {
      return '${(difference.inDays / 30).floor()}m';
    } else {
      return '${(difference.inDays / 365).floor()}y';
    }
  }

  /// Check if this is a reply
  bool get isReply => parentId != null;

  /// Get total replies count (including nested)
  int get totalReplies {
    if (replies == null) return 0;
    return replies!.length +
        replies!.fold(0, (sum, reply) => sum + reply.totalReplies);
  }
}
