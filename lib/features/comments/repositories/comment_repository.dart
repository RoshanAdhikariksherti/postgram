import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/shared/models/comment_model.dart';

final commentRepositoryProvider = Provider<CommentRepository>((ref) {
  return CommentRepository();
});

class CommentRepository {
  final FirebaseFirestore? _firestoreInstance;

  CommentRepository([FirebaseFirestore? firestore])
    : _firestoreInstance = firestore;

  /// Resolved on first use so the repository can be created before Firebase is
  /// ready.
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  /// Add a new comment to a post
  Future<CommentModel> addComment({
    required String postId,
    required String authorUid,
    required String authorUsername,
    required String authorDisplayName,
    String? authorPhotoUrl,
    required String content,
    String? parentCommentId,
    String? mediaUrl,
  }) async {
    final commentDoc = _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc();

    final comment = CommentModel(
      id: commentDoc.id,
      postId: postId,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      content: content,
      parentCommentId: parentCommentId,
      mediaUrl: mediaUrl,
      createdAt: DateTime.now(),
    );

    await commentDoc.set(comment.toMap());

    // Update post's comments count
    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .update({
          'commentsCount': FieldValue.increment(1),
          'lastCommentAt': FieldValue.serverTimestamp(),
        });

    return comment;
  }

  /// Get all comments for a post
  Stream<List<CommentModel>> streamComments(String postId) {
    return _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .orderBy('createdAt', descending: false) // Oldest first
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => CommentModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  /// Get top-level comments only (no replies)
  Stream<List<CommentModel>> streamTopLevelComments(String postId) {
    // Older comments may not have a parentCommentId field. Filtering the
    // ordered stream client-side handles those top-level comments too and
    // avoids requiring a composite Firestore index for this screen.
    return streamComments(postId).map(
      (comments) =>
          comments.where((comment) => comment.parentCommentId == null).toList(),
    );
  }

  /// Get replies for a specific comment (nested comments)
  Stream<List<CommentModel>> streamReplies(
    String postId,
    String parentCommentId,
  ) {
    return _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .where('parentCommentId', isEqualTo: parentCommentId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => CommentModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  /// Like a comment
  Future<void> likeComment({
    required String postId,
    required String commentId,
    required String uid,
  }) async {
    final commentRef = _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc(commentId);

    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(commentRef);
      if (!doc.exists) return;

      final likedByUids = List<String>.from(doc.data()?['likedByUids'] ?? []);
      final likesCount = doc.data()?['likesCount'] ?? 0;

      if (likedByUids.contains(uid)) {
        // Unlike - remove from list
        likedByUids.remove(uid);
        transaction.update(commentRef, {
          'likedByUids': likedByUids,
          'likesCount': likesCount - 1,
        });
      } else {
        // Like - add to list
        likedByUids.add(uid);
        transaction.update(commentRef, {
          'likedByUids': likedByUids,
          'likesCount': likesCount + 1,
        });
      }
    });
  }

  /// Edit a comment
  Future<void> editComment({
    required String postId,
    required String commentId,
    required String newContent,
    required String authorUid,
    required String currentUid,
  }) async {
    if (authorUid != currentUid) {
      throw Exception('Unauthorized: Cannot edit another user\'s comment');
    }

    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc(commentId)
        .update({'content': newContent, 'isEdited': true});
  }

  /// Delete a comment
  Future<void> deleteComment({
    required String postId,
    required String commentId,
    required String authorUid,
    required String currentUid,
    required bool deleteForEveryone,
  }) async {
    if (deleteForEveryone && authorUid != currentUid) {
      throw Exception('Unauthorized: Cannot delete another user\'s comment');
    }

    final commentRef = _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc(commentId);

    if (deleteForEveryone) {
      // Soft delete - mark as deleted
      await commentRef.update({'content': '[deleted]', 'isDeleted': true});
    } else {
      // For non-owners, we could implement "hide for me" in the future
      await commentRef.update({'content': '[deleted]', 'isDeleted': true});
    }

    // Update post's comments count
    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .update({'commentsCount': FieldValue.increment(-1)});
  }

  /// Get comments count for a post
  Future<int> getCommentsCount(String postId) async {
    final snapshot = await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .get();

    return snapshot.docs.length;
  }

  /// Get replies count for a comment
  Future<int> getRepliesCount(String postId, String commentId) async {
    final snapshot = await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .where('parentCommentId', isEqualTo: commentId)
        .get();

    return snapshot.docs.length;
  }

  /// Report a comment
  Future<void> reportComment({
    required String postId,
    required String commentId,
    required String reporterUid,
    required String reason,
  }) async {
    await _firestore.collection(AppConstants.reportsCollection).add({
      'type': 'comment',
      'postId': postId,
      'commentId': commentId,
      'reporterUid': reporterUid,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }

  /// Pin a comment to the top
  Future<void> pinComment({
    required String postId,
    required String commentId,
    required String authorUid,
    required String currentUid,
  }) async {
    // Only post author can pin comments
    // This would require getting the post author first
    // For now, we'll implement a simple version

    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc(commentId)
        .update({'isPinned': true});
  }

  /// Unpin a comment
  Future<void> unpinComment({
    required String postId,
    required String commentId,
    required String authorUid,
    required String currentUid,
  }) async {
    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc(commentId)
        .update({'isPinned': false});
  }
}
