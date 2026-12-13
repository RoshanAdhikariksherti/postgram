import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:postgram/core/utils/constants.dart';
import '../models/comment_model.dart';

/// ============================================================================
/// COMMENT REPOSITORY
/// ============================================================================
///
/// Repository for managing comments in Firestore.
///
/// ============================================================================

class CommentRepository {
  final FirebaseFirestore _firestore;

  CommentRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Get the comments collection reference
  CollectionReference<Comment> get _commentsCollection =>
      _firestore.collection(AppConstants.commentsCollection).withConverter(
            fromFirestore: (doc, _) => Comment.fromFirestore(doc),
            toFirestore: (comment, _) => comment.toFirestore(),
          );

  /// ==========================================================================
  /// CREATE
  /// ==========================================================================

  /// Create a new comment
  Future<Comment> createComment(Comment comment) async {
    final docRef = _commentsCollection.doc();
    final newComment = comment.copyWith(
      id: docRef.id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await docRef.set(newComment);

    // Update post comment count
    await _firestore
        .collection(AppConstants.postsCollection)
        .doc(comment.postId)
        .update({
      'commentCount': FieldValue.increment(1),
      'updatedAt': Timestamp.now(),
    });

    return newComment;
  }

  /// ==========================================================================
  /// READ
  /// ==========================================================================

  /// Get a comment by ID
  Future<Comment?> getComment(String commentId) async {
    try {
      final doc = await _commentsCollection.doc(commentId).get();
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get comment: $e');
    }
  }

  /// Get comments for a post
  Future<List<Comment>> getCommentsByPost(String postId,
      {int limit = 50}) async {
    try {
      final query = await _commentsCollection
          .where('postId', isEqualTo: postId)
          .where('parentId', isNull: true) // Only top-level comments
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      final comments = query.docs.map((doc) => doc.data()).toList();

      // Load replies for each comment
      final withReplies = await Future.wait(
        comments.map((comment) async {
          final replies = await getReplies(comment.id);
          return comment.copyWith(replies: replies);
        }),
      );

      return withReplies;
    } catch (e) {
      throw Exception('Failed to get post comments: $e');
    }
  }

  /// Get replies for a comment
  Future<List<Comment>> getReplies(String parentId) async {
    try {
      final query = await _commentsCollection
          .where('parentId', isEqualTo: parentId)
          .orderBy('createdAt', descending: true)
          .get();
      return query.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw Exception('Failed to get replies: $e');
    }
  }

  /// Get comments by user
  Future<List<Comment>> getCommentsByUser(String userId,
      {int limit = 20}) async {
    try {
      final query = await _commentsCollection
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return query.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw Exception('Failed to get user comments: $e');
    }
  }

  /// Get comment count for a post
  Future<int> getCommentCount(String postId) async {
    try {
      final query = await _commentsCollection
          .where('postId', isEqualTo: postId)
          .count()
          .get();
      return query.count ?? 0;
    } catch (e) {
      throw Exception('Failed to get comment count: $e');
    }
  }

  /// ==========================================================================
  /// UPDATE
  /// ==========================================================================

  /// Update a comment
  Future<Comment> updateComment(Comment comment) async {
    try {
      final newComment = comment.copyWith(updatedAt: DateTime.now());
      await _commentsCollection
          .doc(comment.id)
          .update(newComment.toFirestore());
      return newComment;
    } catch (e) {
      throw Exception('Failed to update comment: $e');
    }
  }

  /// Like/Unlike a comment
  Future<Comment> toggleLike(String commentId, String userId) async {
    try {
      final docRef = _commentsCollection.doc(commentId);
      final doc = await docRef.get();

      if (!doc.exists) {
        throw Exception('Comment not found');
      }

      final comment = doc.data();
      if (comment == null) {
        throw Exception('Comment not found');
      }
      // Note: Comment model doesn't have likedBy, would need to be added
      // For now, just toggle isLiked and likeCount
      final isLiked = comment.isLiked;
      final newLikeCount =
          isLiked ? comment.likeCount - 1 : comment.likeCount + 1;

      await docRef.update({
        'isLiked': !isLiked,
        'likeCount': newLikeCount,
        'updatedAt': Timestamp.now(),
      });

      return comment.copyWith(
        isLiked: !isLiked,
        likeCount: newLikeCount,
        updatedAt: DateTime.now(),
      );
    } catch (e) {
      throw Exception('Failed to toggle comment like: $e');
    }
  }

  /// ==========================================================================
  /// DELETE
  /// ==========================================================================

  /// Delete a comment
  Future<void> deleteComment(String commentId, String postId) async {
    try {
      // Get the comment to check if it has replies
      final commentDoc = await _commentsCollection.doc(commentId).get();
      final comment = commentDoc.data();

      if (comment != null) {
        // If comment has replies, mark it as deleted instead
        // Or delete all replies first
        final repliesQuery = await _commentsCollection
            .where('parentId', isEqualTo: commentId)
            .get();

        for (final replyDoc in repliesQuery.docs) {
          await replyDoc.reference.delete();
        }

        await _commentsCollection.doc(commentId).delete();

        // Update post comment count
        await _firestore
            .collection(AppConstants.postsCollection)
            .doc(postId)
            .update({
          'commentCount': FieldValue.increment(-1 - repliesQuery.docs.length),
          'updatedAt': Timestamp.now(),
        });
      }
    } catch (e) {
      throw Exception('Failed to delete comment: $e');
    }
  }

  /// ==========================================================================
  /// LISTENERS
  /// ==========================================================================

  /// Listen to comments for a post
  Stream<List<Comment>> commentsStream(String postId) {
    return _commentsCollection
        .where('postId', isEqualTo: postId)
        .where('parentId', isNull: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
      final comments = snapshot.docs.map((doc) => doc.data()).toList();

      // Load replies for each comment
      final withReplies = await Future.wait(
        comments.map((comment) async {
          final replies = await getReplies(comment.id);
          return comment.copyWith(replies: replies);
        }),
      );

      return withReplies;
    });
  }

  /// Listen to comments by user
  Stream<List<Comment>> userCommentsStream(String userId) {
    return _commentsCollection
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }
}
