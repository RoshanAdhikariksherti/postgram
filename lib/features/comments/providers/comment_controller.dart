import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/comments/repositories/comment_repository.dart';
import 'package:postgram/shared/models/comment_model.dart';

final commentControllerProvider =
    StateNotifierProvider<CommentController, AsyncValue<List<CommentModel>>>((
      ref,
    ) {
      final commentRepository = ref.read(commentRepositoryProvider);
      final authRepository = ref.read(authRepositoryProvider);
      return CommentController(commentRepository, authRepository);
    });

class CommentController extends StateNotifier<AsyncValue<List<CommentModel>>> {
  final CommentRepository _commentRepository;
  final AuthRepository _authRepository;
  StreamSubscription<List<CommentModel>>? _commentsSubscription;
  int _loadGeneration = 0;
  String? _activePostId;

  CommentController(this._commentRepository, this._authRepository)
    : super(const AsyncValue.data([]));

  /// Load comments for a post
  void loadComments(String postId) {
    _listenToComments(postId);
  }

  /// Load top-level comments only
  void loadTopLevelComments(String postId) {
    _listenToComments(postId, topLevelOnly: true);
  }

  void _listenToComments(String postId, {bool topLevelOnly = false}) {
    final normalizedPostId = postId.trim();
    final generation = ++_loadGeneration;
    _activePostId = normalizedPostId.isEmpty ? null : normalizedPostId;

    final previousSubscription = _commentsSubscription;
    _commentsSubscription = null;
    if (previousSubscription != null) {
      unawaited(previousSubscription.cancel());
    }

    if (normalizedPostId.isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }

    state = const AsyncValue.loading();

    final stream = topLevelOnly
        ? _commentRepository.streamTopLevelComments(normalizedPostId)
        : _commentRepository.streamComments(normalizedPostId);
    _commentsSubscription = stream.listen(
      (comments) {
        if (!mounted || generation != _loadGeneration) return;
        state = AsyncValue.data(comments);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted || generation != _loadGeneration) return;
        state = AsyncValue.error(error, stackTrace);
      },
    );
  }

  /// Add a new comment
  Future<CommentModel> addComment({
    required String postId,
    required String content,
    String? parentCommentId,
    String? mediaUrl,
  }) async {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) {
      throw Exception('User not authenticated');
    }

    final comment = await _commentRepository.addComment(
      postId: postId,
      authorUid: currentUser.uid,
      authorUsername: currentUser.email?.split('@').first ?? currentUser.uid,
      authorDisplayName:
          currentUser.displayName ??
          currentUser.email?.split('@').first ??
          'User',
      authorPhotoUrl: currentUser.photoURL,
      content: content,
      parentCommentId: parentCommentId,
      mediaUrl: mediaUrl,
    );

    // The active Firestore listener receives the new document automatically.
    // Attach one only when this controller is not already watching this post.
    if (_activePostId != postId) loadComments(postId);

    return comment;
  }

  /// Like/Unlike a comment
  Future<void> toggleLikeComment({
    required String postId,
    required String commentId,
  }) async {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) {
      throw Exception('User not authenticated');
    }

    await _commentRepository.likeComment(
      postId: postId,
      commentId: commentId,
      uid: currentUser.uid,
    );
  }

  /// Edit a comment
  Future<void> editComment({
    required String postId,
    required String commentId,
    required String newContent,
    required String authorUid,
  }) async {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) {
      throw Exception('User not authenticated');
    }

    await _commentRepository.editComment(
      postId: postId,
      commentId: commentId,
      newContent: newContent,
      authorUid: authorUid,
      currentUid: currentUser.uid,
    );
  }

  /// Delete a comment
  Future<void> deleteComment({
    required String postId,
    required String commentId,
    required String authorUid,
    required bool deleteForEveryone,
  }) async {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) {
      throw Exception('User not authenticated');
    }

    await _commentRepository.deleteComment(
      postId: postId,
      commentId: commentId,
      authorUid: authorUid,
      currentUid: currentUser.uid,
      deleteForEveryone: deleteForEveryone,
    );
  }

  /// Report a comment
  Future<void> reportComment({
    required String postId,
    required String commentId,
    required String reason,
  }) async {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) {
      throw Exception('User not authenticated');
    }

    await _commentRepository.reportComment(
      postId: postId,
      commentId: commentId,
      reporterUid: currentUser.uid,
      reason: reason,
    );
  }

  /// Get replies for a comment
  Stream<List<CommentModel>> streamReplies(
    String postId,
    String parentCommentId,
  ) {
    return _commentRepository.streamReplies(postId, parentCommentId);
  }

  /// Get comments count
  Future<int> getCommentsCount(String postId) async {
    return _commentRepository.getCommentsCount(postId);
  }

  /// Get replies count for a comment
  Future<int> getRepliesCount(String postId, String commentId) async {
    return _commentRepository.getRepliesCount(postId, commentId);
  }

  /// Check if current user has liked a comment
  bool hasLikedComment(CommentModel comment) {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) return false;
    return comment.likedByUids.contains(currentUser.uid);
  }

  /// Check if current user is the author of a comment
  bool isCommentAuthor(CommentModel comment) {
    final currentUser = _authRepository.currentUser;
    if (currentUser == null) return false;
    return comment.authorUid == currentUser.uid;
  }

  @override
  void dispose() {
    ++_loadGeneration;
    final subscription = _commentsSubscription;
    _commentsSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }
}
