import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/drafts/models/draft_model.dart';
import 'package:postgram/features/drafts/repositories/draft_repository.dart';
import 'package:postgram/features/posts/models/composer_state.dart';
import 'package:postgram/features/posts/repositories/post_repository.dart';
import 'package:postgram/shared/models/post_model.dart';

/// Provider for ScheduledPostsRepository
final scheduledPostsRepositoryProvider =
    Provider<ScheduledPostsRepository>((ref) {
  FirebaseFirestore? firestore;
  try {
    firestore = FirebaseFirestore.instance;
  } catch (_) {}
  return ScheduledPostsRepository(firestore, ref);
});

/// Repository for managing scheduled posts and drafts.
///
/// Scheduled posts live in the `scheduled_posts` collection, drafts live in
/// `users/{uid}/drafts` and published posts live in the `posts` collection.
/// All three tabs of the scheduled-posts screen are served from here.
class ScheduledPostsRepository {
  final FirebaseFirestore? _firestore;
  final Ref _ref;

  ScheduledPostsRepository(this._firestore, this._ref);

  String? get _uid => _ref.read(authRepositoryProvider).currentUser?.uid;

  /// Every scheduled post of the current user, oldest first.
  Stream<List<PostModel>> getScheduledPosts() {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return Stream.value([]);
    return _ref
        .read(postRepositoryProvider)
        .streamScheduledPosts(uid)
        .map((posts) => posts.map(_toPostModel).toList());
  }

  /// Scheduled posts whose time has not been reached yet.
  ///
  /// Archived entries are excluded so the Upcoming tab only shows entries
  /// that will actually be published.
  Stream<List<PostModel>> getUpcomingPosts() {
    final now = DateTime.now();
    final uid = _uid;
    if (uid == null || uid.isEmpty) return Stream.value([]);
    return _ref
        .read(postRepositoryProvider)
        .streamScheduledPosts(uid)
        .map((posts) => posts
            .where((scheduled) =>
                scheduled.status == 'pending' &&
                scheduled.scheduledFor.isAfter(now))
            .map(_toPostModel)
            .toList());
  }

  /// Scheduled posts the user archived.
  Stream<List<PostModel>> getArchivedScheduledPosts() {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return Stream.value([]);
    return _ref
        .read(postRepositoryProvider)
        .streamScheduledPosts(uid)
        .map((posts) => posts
            .where((post) => post.status == 'archived')
            .map(_toPostModel)
            .toList());
  }

  /// Drafts of the current user.
  Stream<List<PostModel>> getDraftPosts() {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return Stream.value([]);
    return _ref
        .read(draftRepositoryProvider)
        .getUserDrafts(uid)
        .then((drafts) => drafts.map(_draftToPostModel).toList())
        .asStream();
  }

  /// Posts that were published through the scheduler.
  Stream<List<PostModel>> getPublishedScheduledPosts() {
    final now = DateTime.now();
    return getScheduledAndPublished().map((posts) => posts
        .where((post) =>
            post.scheduledFor != null && !post.scheduledFor!.isAfter(now))
        .toList());
  }

  /// All posts of the current user that carry a schedule.
  Stream<List<PostModel>> getScheduledAndPublished() {
    final fs = _firestore;
    final uid = _uid;
    if (fs == null || uid == null || uid.isEmpty) {
      return Stream.value([]);
    }
    return fs
        .collection(AppConstants.postsCollection)
        .where('authorUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PostModel.fromMap(doc.data(), doc.id))
            .where((post) => post.scheduledFor != null)
            .toList());
  }

  /// Reschedule a post
  Future<void> reschedulePost(String postId, DateTime newScheduledDate) async {
    final uid = _uid;
    if (uid == null) return;
    await _ref.read(postRepositoryProvider).rescheduleScheduledPost(
          id: postId,
          ownerUid: uid,
          scheduledFor: newScheduledDate,
        );
  }

  /// Edit a scheduled post's caption and/or publish time in place.
  Future<void> editScheduledPost({
    required String postId,
    String? content,
    DateTime? scheduledFor,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    await _ref.read(postRepositoryProvider).updateScheduledPost(
          id: postId,
          ownerUid: uid,
          content: content,
          scheduledFor: scheduledFor,
        );
  }

  /// Delete a scheduled post
  Future<void> deleteScheduledPost(String postId) async {
    final uid = _uid;
    if (uid == null) return;
    await _ref.read(postRepositoryProvider).deleteScheduledPost(postId, uid);
  }

  /// Publish a scheduled post immediately
  Future<void> publishNow(String postId) async {
    final uid = _uid;
    if (uid == null) return;
    final user = _ref.read(authRepositoryProvider).currentUser;
    await _ref.read(postRepositoryProvider).publishScheduledPostNow(
          id: postId,
          ownerUid: uid,
          ownerUsername: user?.email?.split('@').first ?? 'user',
          ownerDisplayName: user?.displayName ?? 'Postgram User',
          ownerPhotoUrl: user?.photoURL,
        );
  }

  /// Archive a scheduled post
  Future<void> archivePost(String postId) async {
    final uid = _uid;
    if (uid == null) return;
    await _ref.read(postRepositoryProvider).archiveScheduledPost(
          id: postId,
          ownerUid: uid,
        );
  }

  /// Unarchive a scheduled post
  Future<void> unarchivePost(String postId) async {
    final uid = _uid;
    if (uid == null) return;
    await _ref.read(postRepositoryProvider).archiveScheduledPost(
          id: postId,
          ownerUid: uid,
          archived: false,
        );
  }

  PostModel _toPostModel(ScheduledPost scheduled) {
    final payload = scheduled.payload;
    return PostModel(
      id: scheduled.id,
      authorUid: scheduled.ownerUid,
      authorUsername: scheduled.ownerUsername,
      authorDisplayName: scheduled.ownerDisplayName,
      authorPhotoUrl: scheduled.ownerPhotoUrl,
      content: payload.content,
      mediaUrls: payload.mediaUrls,
      videoUrl: payload.videoUrl,
      hashtags: payload.hashtags,
      mentions: payload.mentions,
      taggedUserIds: payload.taggedUserIds,
      location: payload.location,
      audience: payload.audience,
      isSensitive: payload.isSensitive,
      spoilerText: payload.spoilerText,
      // A scheduled post has no live poll document yet — the real pollId is
      // only minted by [PostRepository.createPost] when it publishes, and is
      // then surfaced through the `posts` collection (see
      // [getScheduledAndPublished]). Fabricating a placeholder here made
      // `hasPoll` true and fed a non-existent id into the live poll widget,
      // which rendered "This poll is no longer available". Keep the embedded
      // question + options so the upcoming preview can still show the poll.
      pollId: null,
      pollQuestion: payload.poll?.question,
      pollOptions: payload.poll?.toPollOptions(),
      scheduledFor: scheduled.scheduledFor,
      createdAt: scheduled.createdAt,
    );
  }

  PostModel _draftToPostModel(DraftModel draft) {
    return PostModel(
      id: draft.id,
      authorUid: draft.uid,
      authorUsername: draft.username,
      authorDisplayName: draft.displayName,
      authorPhotoUrl: draft.photoUrl,
      content: draft.content,
      mediaUrls: draft.mediaUrls,
      hashtags: draft.hashtags,
      mentions: draft.mentions,
      location: draft.location,
      isDraft: true,
      createdAt: draft.createdAt,
    );
  }
}
