import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/core/services/storage/cloudinary_admin_client.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/features/creator/repositories/creator_stats_ledger.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/features/polls/models/poll_model.dart' as poll_models;
import 'package:postgram/features/polls/repositories/poll_repository.dart';
import 'package:postgram/features/posts/models/composer_state.dart';
import 'package:postgram/features/posts/utils/composer_parser.dart';
import 'package:postgram/shared/models/comment_model.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/shared/models/post_model.dart';

/// The single entry point for every post write in the app.
///
/// Posts live in the `posts` collection and always use the canonical field
/// names of [PostModel]. The composer, the feed, the hashtag detail screen,
/// the drafts list and the scheduler all go through this repository so the
/// stored document is identical no matter where it was created from.
final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository(firestore: FirebaseFirestore.instance);
});

class PostRepository {
  PostRepository({
    FirebaseFirestore? firestore,
    NotificationRepository? notifications,
    PollRepository? polls,
  }) : _firestoreInstance = firestore,
       _notifications = notifications,
       _polls = polls;

  final FirebaseFirestore? _firestoreInstance;
  final NotificationRepository? _notifications;
  final PollRepository? _polls;

  /// The Firestore instance is resolved on first use, so a screen that is
  /// built before Firebase is ready does not crash.
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;

  static const String scheduledPostsCollection = 'scheduled_posts';

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection(AppConstants.postsCollection);

  CollectionReference<Map<String, dynamic>> get _scheduled =>
      _firestore.collection(scheduledPostsCollection);

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(AppConstants.usersCollection);

  NotificationRepository get _notificationRepository =>
      _notifications ?? NotificationRepository(_firestore);

  PollRepository get _pollRepository => _polls ?? PollRepository();

  // ==========================================================================
  // CREATE
  // ==========================================================================

  /// Uploads composer media and returns the stored URLs.
  ///
  /// Files are uploaded to Cloudinary as bytes so the same code path works on
  /// mobile and on the web build (where `File` paths are blob URLs).
  Future<({List<String> mediaUrls, String? videoUrl})> uploadMedia({
    required String authorUid,
    List<XFile> images = const [],
    XFile? video,
    List<String> existingMediaUrls = const [],
    String? existingVideoUrl,
    void Function(double progress)? onProgress,
  }) async {
    final mediaUrls = <String>[...existingMediaUrls];
    var videoUrl = existingVideoUrl;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final mediaStorage = MediaStorageService();
    final totalUnits = images.length + (video != null ? 1 : 0);
    var completedUnits = 0;

    void report() =>
        onProgress?.call(totalUnits == 0 ? 1.0 : completedUnits / totalUnits);

    for (var i = 0; i < images.length; i++) {
      final file = images[i];
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        completedUnits++;
        report();
        continue;
      }
      final extension = _extensionOf(file, fallback: 'jpg');
      final result = await mediaStorage.uploadImageBytes(
        bytes,
        folder: 'posts/$authorUid/images',
        fileName: '${stamp}_$i.$extension',
        contentType: _contentType(extension),
        maxBytes: MediaSizeLimits.postMaxImageBytes,
        onProgress: (fileProgress) => onProgress?.call(
          (completedUnits + fileProgress.clamp(0.0, 1.0)) /
              (totalUnits == 0 ? 1 : totalUnits),
        ),
      );
      completedUnits++;
      report();
      mediaUrls.add(result.url);
    }

    if (video != null) {
      final bytes = await video.readAsBytes();
      if (bytes.isNotEmpty) {
        final extension = _extensionOf(video, fallback: 'mp4');
        final result = await mediaStorage.uploadVideoBytes(
          bytes,
          folder: 'posts/$authorUid/videos',
          fileName: '$stamp.$extension',
          contentType: _contentType(extension),
          maxBytes: MediaSizeLimits.postMaxVideoBytes,
          onProgress: (fileProgress) => onProgress?.call(
            (completedUnits + fileProgress.clamp(0.0, 1.0)) /
                (totalUnits == 0 ? 1 : totalUnits),
          ),
        );
        videoUrl = result.url;
      }
      completedUnits++;
      report();
    }

    return (mediaUrls: mediaUrls, videoUrl: videoUrl);
  }

  /// Publishes a post.
  ///
  /// The hashtag and mention lists are derived from the caption and merged
  /// with the values the composer collected, stored in the canonical form and
  /// mirrored into the `hashtags` catalogue so the hashtag screens and the
  /// trending list stay in sync with the feed.
  Future<PostModel> createPost({
    required String authorUid,
    required String authorUsername,
    required String authorDisplayName,
    String? authorPhotoUrl,
    bool authorIsVerified = false,
    required String content,
    List<XFile> images = const [],
    XFile? video,
    List<String> mediaUrls = const [],
    String? videoUrl,
    List<String> hashtags = const [],
    List<String> mentions = const [],
    List<String> taggedUserIds = const [],
    List<String> taggedUsernames = const [],
    String? location,
    String audience = 'public',
    bool isSensitive = false,
    String? spoilerText,
    PostPollDraft? poll,
    String? originalPostId,
    String? groupId,
    DateTime? scheduledFor,
    bool notify = true,
    void Function(double progress)? onProgress,
  }) async {
    final trimmedContent = content.trim();
    final hasMedia =
        images.isNotEmpty ||
        mediaUrls.isNotEmpty ||
        video != null ||
        (videoUrl?.isNotEmpty ?? false);
    if (trimmedContent.isEmpty && !hasMedia) {
      throw const PostRepositoryException('A post needs a caption or media.');
    }

    final uploaded = await uploadMedia(
      authorUid: authorUid,
      images: images,
      video: video,
      existingMediaUrls: mediaUrls,
      existingVideoUrl: videoUrl,
      onProgress: onProgress,
    );

    final normalizedHashtags = ComposerParser.normalizeHashtags([
      ...ComposerParser.extractHashtags(trimmedContent),
      ...hashtags,
    ]);
    final normalizedMentions = ComposerParser.normalizeMentions([
      ...ComposerParser.extractMentions(trimmedContent),
      ...mentions,
    ]);

    // The poll document is created first so the post can point at it.
    String? pollId;
    if (poll != null && poll.isValid) {
      pollId = await _createPollDocument(
        poll: poll,
        authorUid: authorUid,
        authorUsername: authorUsername,
        authorDisplayName: authorDisplayName,
        authorPhotoUrl: authorPhotoUrl,
      );
    }

    final docRef = _posts.doc();
    // For restricted audiences, snapshot the granted viewer ids so the
    // audience-constrained feed/profile queries (`allowedViewerUids
    // arrayContains viewer`) can surface the post. Close friends are read from
    // the author's live list at publish time.
    List<String> allowedViewerUids = const [];
    final normalizedAudience = audience.toLowerCase();
    if (normalizedAudience == 'close_friends' ||
        normalizedAudience == 'closefriends') {
      try {
        final cfSnap = await _users
            .doc(authorUid)
            .collection('closeFriends')
            .get();
        allowedViewerUids = cfSnap.docs.map((doc) => doc.id).toList();
      } catch (_) {
        allowedViewerUids = const [];
      }
    }
    final post = PostModel(
      id: docRef.id,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      authorIsVerified: authorIsVerified,
      content: trimmedContent,
      spoilerText: spoilerText,
      isSensitive: isSensitive,
      mediaUrls: uploaded.mediaUrls,
      videoUrl: uploaded.videoUrl,
      pollId: pollId,
      pollQuestion: poll?.question.trim(),
      pollEndsAt: pollId != null
          ? DateTime.now().add(Duration(hours: poll!.durationHours))
          : null,
      pollOptions: poll?.toPollOptions(),
      hashtags: normalizedHashtags,
      mentions: normalizedMentions,
      taggedUserIds: taggedUserIds.isEmpty ? null : taggedUserIds,
      taggedUsernames: taggedUsernames,
      location: location,
      audience: audience,
      allowedViewerUids: allowedViewerUids,
      originalPostId: originalPostId,
      groupId: groupId,
      scheduledFor: scheduledFor,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final batch = _firestore.batch();
    batch.set(docRef, post.toMap());
    batch.set(_users.doc(authorUid), {
      'postsCount': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (pollId != null) {
      batch.set(_firestore.collection('polls').doc(pollId), {
        'postId': docRef.id,
      }, SetOptions(merge: true));
    }
    await batch.commit();

    await _syncHashtagCounters(normalizedHashtags, delta: 1);

    if (notify) {
      await _notifyTaggedAndMentioned(
        post: post,
        taggedUserIds: taggedUserIds,
        mentions: normalizedMentions,
      );
      // Broadcast to followers so new posts (including polls) surface in
      // their notifications. Best-effort; never blocks publishing.
      if (groupId == null && (audience == 'public' || pollId != null)) {
        await _notifyFollowersNewPost(post, isPoll: pollId != null);
      }
    }

    return post;
  }

  /// Updates an existing post. Only the author may edit a post.
  Future<PostModel> updatePost({
    required PostModel post,
    required String authorUid,
    String? content,
    String? location,
    String? audience,
    bool? isSensitive,
    String? spoilerText,
  }) async {
    if (post.authorUid != authorUid) {
      throw const PostRepositoryException('You can only edit your own posts.');
    }

    final updated = post.copyWith(
      content: content?.trim() ?? post.content,
      location: location,
      audience: audience,
      isSensitive: isSensitive,
      spoilerText: spoilerText,
      hashtags: ComposerParser.normalizeHashtags([
        ...ComposerParser.extractHashtags(content ?? post.content),
        ...post.hashtags,
      ]),
      updatedAt: DateTime.now(),
    );

    await _posts.doc(post.id).update(updated.toMap());
    await _syncHashtagCounters(updated.hashtags, delta: 0);
    return updated;
  }

  /// Deletes a post together with its comments and stored media.
  Future<void> deletePost({
    required String postId,
    required String authorUid,
  }) async {
    final docRef = _posts.doc(postId);
    final snapshot = await docRef.get();
    if (!snapshot.exists) {
      throw const PostRepositoryException('This post no longer exists.');
    }
    final data = snapshot.data() ?? <String, dynamic>{};
    if (data['authorUid'] != authorUid) {
      throw const PostRepositoryException(
        'You can only delete your own posts.',
      );
    }

    final comments = await docRef
        .collection(AppConstants.commentsCollection)
        .get();
    final batch = _firestore.batch();
    // Archive this post's counters to the lifetime ledger BEFORE the doc is
    // deleted, in the same batch, so its views/likes/comments/shares survive
    // in Creator Studio.
    batch.set(
      CreatorStatsLedger.ref(_firestore, authorUid),
      CreatorStatsLedger.postIncrements(data),
      SetOptions(merge: true),
    );
    for (final comment in comments.docs) {
      batch.delete(comment.reference);
    }
    batch.delete(docRef);
    final hashtags =
        (data['hashtags'] as List?)?.map((e) => e.toString()) ?? [];
    if (hashtags.isNotEmpty) {
      batch.set(_users.doc(authorUid), {
        'postsCount': FieldValue.increment(-1),
      }, SetOptions(merge: true));
    }
    await batch.commit();

    await _syncHashtagCounters(hashtags, delta: -1);
    await _deleteMediaFiles(data['mediaUrls'], data['videoUrl']);
  }

  // ==========================================================================
  // ENGAGEMENT
  // ==========================================================================

  /// Toggles the like of [postId] for [userId] and returns the new state.
  Future<bool> toggleLike({
    required String postId,
    required String userId,
    String actorUsername = '',
    String actorDisplayName = '',
    String? actorPhotoUrl,
  }) async {
    final postRef = _posts.doc(postId);
    final likeRef = _users.doc(userId).collection('likes').doc(postId);

    var liked = false;
    String? authorUid;
    await _firestore.runTransaction((transaction) async {
      final postSnapshot = await transaction.get(postRef);
      if (!postSnapshot.exists) {
        throw const PostRepositoryException('This post no longer exists.');
      }
      final data = postSnapshot.data() ?? <String, dynamic>{};
      authorUid = data['authorUid'] as String?;

      final likedBy = List<String>.from(data['likedByUids'] as List? ?? []);
      final current = (data['likesCount'] as num?)?.toInt() ?? 0;

      if (likedBy.contains(userId)) {
        likedBy.remove(userId);
        liked = false;
        transaction.update(postRef, {
          'likesCount': current > 0 ? current - 1 : 0,
          'likedByUids': likedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(likeRef);
      } else {
        likedBy.add(userId);
        liked = true;
        transaction.update(postRef, {
          'likesCount': current + 1,
          'likedByUids': likedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(likeRef, {
          'postId': postId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });

    final recipientUid = authorUid;
    if (liked && recipientUid != null && recipientUid != userId) {
      await _createNotification(
        targetUid: recipientUid,
        actorUid: userId,
        actorUsername: actorUsername,
        actorDisplayName: actorDisplayName,
        actorPhotoUrl: actorPhotoUrl,
        type: NotificationType.like,
        postId: postId,
        previewText: 'liked your post',
      );
    }
    return liked;
  }

  /// Toggles the repost of [postId] for [userId].
  Future<bool> toggleRepost({
    required String postId,
    required String userId,
    String actorUsername = '',
    String actorDisplayName = '',
    String? actorPhotoUrl,
  }) async {
    final postRef = _posts.doc(postId);
    final repostRef = _users.doc(userId).collection('reposts').doc(postId);
    final repostIndexRef = postRef.collection('reposts').doc(userId);

    var reposted = false;
    String? authorUid;
    await _firestore.runTransaction((transaction) async {
      final postSnapshot = await transaction.get(postRef);
      if (!postSnapshot.exists) {
        throw const PostRepositoryException('This post no longer exists.');
      }
      final data = postSnapshot.data() ?? <String, dynamic>{};
      authorUid = data['authorUid'] as String?;

      final repostedBy = List<String>.from(
        data['repostedByUids'] as List? ?? [],
      );
      final current = (data['repostsCount'] as num?)?.toInt() ?? 0;

      if (repostedBy.contains(userId)) {
        repostedBy.remove(userId);
        reposted = false;
        transaction.update(postRef, {
          'repostsCount': current > 0 ? current - 1 : 0,
          'repostedByUids': repostedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(repostRef);
        transaction.delete(repostIndexRef);
      } else {
        repostedBy.add(userId);
        reposted = true;
        transaction.update(postRef, {
          'repostsCount': current + 1,
          'repostedByUids': repostedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(repostRef, {
          'postId': postId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        // Reverse index so the reposter list can be read for a post.
        transaction.set(repostIndexRef, {
          'userId': userId,
          'username': actorUsername,
          'displayName': actorDisplayName,
          'photoUrl': actorPhotoUrl,
          'repostedAt': FieldValue.serverTimestamp(),
        });
      }
    });

    final recipientUid = authorUid;
    if (reposted && recipientUid != null && recipientUid != userId) {
      await _createNotification(
        targetUid: recipientUid,
        actorUid: userId,
        actorUsername: actorUsername,
        actorDisplayName: actorDisplayName,
        actorPhotoUrl: actorPhotoUrl,
        type: NotificationType.repost,
        postId: postId,
        previewText: 'reposted your post',
      );
    }
    return reposted;
  }

  /// Toggles the saved state of [postId] for [userId].
  Future<bool> toggleSave({
    required String postId,
    required String userId,
  }) async {
    final postRef = _posts.doc(postId);
    final bookmarkRef = _users
        .doc(userId)
        .collection(AppConstants.bookmarksCollection)
        .doc(postId);

    var saved = false;
    await _firestore.runTransaction((transaction) async {
      final postSnapshot = await transaction.get(postRef);
      if (!postSnapshot.exists) {
        throw const PostRepositoryException('This post no longer exists.');
      }
      final bookmarkSnapshot = await transaction.get(bookmarkRef);
      final data = postSnapshot.data() ?? <String, dynamic>{};
      final current = (data['saveCount'] as num?)?.toInt() ?? 0;

      if (bookmarkSnapshot.exists) {
        saved = false;
        transaction.update(postRef, {
          'saveCount': current > 0 ? current - 1 : 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(bookmarkRef);
      } else {
        saved = true;
        transaction.update(postRef, {
          'saveCount': current + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(bookmarkRef, {
          'postId': postId,
          'savedAt': FieldValue.serverTimestamp(),
        });
      }
    });
    return saved;
  }

  /// Pins or unpins a post of the current user.
  Future<bool> togglePin({
    required String postId,
    required String authorUid,
  }) async {
    final snapshot = await _posts.doc(postId).get();
    if (!snapshot.exists) {
      throw const PostRepositoryException('This post no longer exists.');
    }
    final data = snapshot.data() ?? <String, dynamic>{};
    if (data['authorUid'] != authorUid) {
      throw const PostRepositoryException('You can only pin your own posts.');
    }
    final pinned = !(data['isPinned'] as bool? ?? false);
    await _posts.doc(postId).update({
      'isPinned': pinned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return pinned;
  }

  /// Increments the view counter of a post.
  Future<void> incrementView(String postId) async {
    try {
      await _posts.doc(postId).update({'viewsCount': FieldValue.increment(1)});
    } catch (_) {
      // A failed view counter must never break the reading flow.
    }
  }

  // ==========================================================================
  // COMMENTS
  // ==========================================================================

  /// Adds a comment to a post and notifies the author.
  Future<CommentModel> addComment({
    required String postId,
    required String authorUid,
    required String authorUsername,
    required String authorDisplayName,
    String? authorPhotoUrl,
    required String content,
    String? parentCommentId,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw const PostRepositoryException('A comment cannot be empty.');
    }

    final commentRef = _posts
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .doc();
    final comment = CommentModel(
      id: commentRef.id,
      postId: postId,
      authorUid: authorUid,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorPhotoUrl: authorPhotoUrl,
      content: trimmed,
      parentCommentId: parentCommentId,
      createdAt: DateTime.now(),
    );

    final batch = _firestore.batch();
    batch.set(commentRef, comment.toMap());
    // `update` keeps the rest of the post document intact.
    batch.update(_posts.doc(postId), {
      'commentsCount': FieldValue.increment(1),
      'lastCommentAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    final postSnapshot = await _posts.doc(postId).get();
    final postAuthorUid = postSnapshot.data()?['authorUid'] as String?;
    if (postAuthorUid != null && postAuthorUid != authorUid) {
      await _createNotification(
        targetUid: postAuthorUid,
        actorUid: authorUid,
        actorUsername: authorUsername,
        actorDisplayName: authorDisplayName,
        actorPhotoUrl: authorPhotoUrl,
        type: NotificationType.comment,
        postId: postId,
        previewText: trimmed,
      );
    }
    return comment;
  }

  /// Live comments of a post, oldest first.
  Stream<List<CommentModel>> streamComments(String postId) {
    return _posts
        .doc(postId)
        .collection(AppConstants.commentsCollection)
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => CommentModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // ==========================================================================
  // READ
  // ==========================================================================

  Future<PostModel?> getPost(String postId) async {
    if (postId.trim().isEmpty) return null;
    final snapshot = await _posts.doc(postId).get();
    if (!snapshot.exists) return null;
    return PostModel.fromMap(
      snapshot.data() ?? <String, dynamic>{},
      snapshot.id,
    );
  }

  /// Loads a post for the detail, quote, insights and deep-link screens.
  /// Returns `null` when the document does not exist.
  Future<PostModel?> getSharedPost(String postId) async {
    if (postId.trim().isEmpty) return null;
    try {
      return await getPost(postId);
    } catch (_) {
      return null;
    }
  }

  /// Another account's posts are only public ones: the rules allow a list
  /// query either on the caller's own authorUid or on a public audience, so
  /// every query over someone else's posts carries the audience filter.
  Query<Map<String, dynamic>> _visibleToCaller(
    Query<Map<String, dynamic>> query,
    String userId,
  ) {
    if (FirebaseAuth.instance.currentUser?.uid == userId) return query;
    return query.where('audience', isEqualTo: 'public');
  }

  /// Restricted-audience posts (close friends / custom) authored by [userId]
  /// that explicitly list [viewerUid] in their `allowedViewerUids` snapshot.
  ///
  /// The public profile/feed queries only carry `audience == 'public'`, so these
  /// would otherwise be invisible to the very people they were shared with. The
  /// caller merges these into the public grid so a close friend sees the author's
  /// Close Friends posts (the rules now allow the list via `canViewPost`).
  Future<List<PostModel>> getViewerAllowedPosts(
    String userId,
    String viewerUid, {
    int limit = 100,
  }) async {
    if (userId.isEmpty || viewerUid.isEmpty) return const [];
    try {
      final snapshot = await _posts
          .where('authorUid', isEqualTo: userId)
          .where('allowedViewerUids', arrayContains: viewerUid)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snapshot.docs
          .map((doc) => PostModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Live posts authored by [userId].
  Stream<List<PostModel>> streamSharedPostsByUser(
    String userId, {
    int limit = 100,
  }) {
    if (userId.isEmpty) return Stream.value([]);
    return _visibleToCaller(
          _posts.where('authorUid', isEqualTo: userId),
          userId,
        )
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => PostModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// One page of a user's posts, newest first, for cursor pagination.
  /// Returns the page, the cursor (last doc) and whether more remain. Uses the
  /// same query shape (and therefore the same composite index) as
  /// [streamSharedPostsByUser].
  Future<ProfilePostsPage> getSharedPostsByUserPage(
    String userId, {
    int pageSize = 30,
    DocumentSnapshot<Map<String, dynamic>>? before,
  }) async {
    if (userId.isEmpty) {
      return const ProfilePostsPage(
        posts: <PostModel>[],
        cursor: null,
        hasMore: false,
      );
    }
    Query<Map<String, dynamic>> query = _visibleToCaller(
      _posts.where('authorUid', isEqualTo: userId),
      userId,
    ).orderBy('createdAt', descending: true).limit(pageSize + 1);
    if (before != null) query = query.startAfterDocument(before);
    final snapshot = await query.get();
    final hasMore = snapshot.docs.length > pageSize;
    final docs = hasMore ? snapshot.docs.sublist(0, pageSize) : snapshot.docs;
    return ProfilePostsPage(
      posts: docs
          .map((doc) => PostModel.fromMap(doc.data(), doc.id))
          .toList(),
      cursor: docs.isEmpty ? null : docs.last,
      hasMore: hasMore,
    );
  }

  /// Live posts liked by [userId].
  Stream<List<PostModel>> streamLikedSharedPosts(
    String userId, {
    int limit = 100,
  }) {
    if (userId.isEmpty) return Stream.value([]);
    return _visibleToCaller(
          _posts.where('likedByUids', arrayContains: userId),
          userId,
        )
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => PostModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<PostModel?> watchPost(String postId) {
    return _posts.doc(postId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return PostModel.fromMap(
        snapshot.data() ?? <String, dynamic>{},
        snapshot.id,
      );
    });
  }

  /// Live posts of a user, newest first.
  Stream<List<PostModel>> streamUserPosts(String userId, {int limit = 100}) {
    if (userId.isEmpty) return Stream.value([]);
    return _visibleToCaller(
          _posts.where('authorUid', isEqualTo: userId),
          userId,
        )
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => PostModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Posts that carry [hashtag], newest first.
  Future<List<PostModel>> getPostsForHashtag(
    String hashtag, {
    int limit = 30,
  }) async {
    final variants = ComposerParser.queryVariants(hashtag);
    if (variants.isEmpty) return [];

    final byId = <String, PostModel>{};
    for (final variant in variants) {
      final snapshot = await _posts
          .where('hashtags', arrayContains: variant)
          .limit(limit)
          .get();
      for (final doc in snapshot.docs) {
        byId.putIfAbsent(doc.id, () => PostModel.fromMap(doc.data(), doc.id));
      }
    }
    final posts = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return posts.take(limit).toList();
  }

  // ==========================================================================
  // SCHEDULING
  // ==========================================================================

  /// Stores a post that is published automatically once its time is reached.
  Future<String> schedulePost({
    required String ownerUid,
    required String ownerUsername,
    required String ownerDisplayName,
    String? ownerPhotoUrl,
    required PostComposerSnapshot payload,
    required DateTime scheduledFor,
  }) async {
    if (!scheduledFor.isAfter(DateTime.now())) {
      throw const PostRepositoryException(
        'Pick a time in the future to schedule a post.',
      );
    }

    final docRef = _scheduled.doc();
    final record = ScheduledPost(
      id: docRef.id,
      ownerUid: ownerUid,
      scheduledFor: scheduledFor,
      payload: payload,
      createdAt: DateTime.now(),
    );
    await docRef.set({
      ...record.toMap(),
      'ownerUsername': ownerUsername,
      'ownerDisplayName': ownerDisplayName,
      'ownerPhotoUrl': ownerPhotoUrl,
    });
    return docRef.id;
  }

  /// Live list of the posts the user scheduled.
  Stream<List<ScheduledPost>> streamScheduledPosts(String ownerUid) {
    if (ownerUid.isEmpty) return Stream.value([]);
    return _scheduled
        .where('ownerUid', isEqualTo: ownerUid)
        .orderBy('scheduledFor')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ScheduledPost.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Future<void> deleteScheduledPost(String id, String ownerUid) async {
    final snapshot = await _scheduled.doc(id).get();
    if (!snapshot.exists) return;
    if (snapshot.data()?['ownerUid'] != ownerUid) {
      throw const PostRepositoryException(
        'You can only delete your own scheduled posts.',
      );
    }
    await _scheduled.doc(id).delete();
  }

  /// Moves a scheduled post in time.
  Future<void> rescheduleScheduledPost({
    required String id,
    required String ownerUid,
    required DateTime scheduledFor,
  }) async {
    if (!scheduledFor.isAfter(DateTime.now())) {
      throw const PostRepositoryException(
        'Pick a time in the future to reschedule a post.',
      );
    }
    final snapshot = await _scheduled.doc(id).get();
    if (!snapshot.exists) return;
    if (snapshot.data()?['ownerUid'] != ownerUid) {
      throw const PostRepositoryException(
        'You can only change your own scheduled posts.',
      );
    }
    await _scheduled.doc(id).update({
      'scheduledFor': scheduledFor.toUtc().toIso8601String(),
    });
  }

  /// Edits a scheduled post in place without a delete/recreate round-trip.
  ///
  /// Only the fields passed are changed: the caption and audience live inside
  /// the stored `payload` map (updated via dotted field paths so the rest of the
  /// payload — media, poll, mentions — is preserved), while the publish time
  /// lives on the document root. Owner-guarded like the other operations.
  Future<void> updateScheduledPost({
    required String id,
    required String ownerUid,
    String? content,
    String? audience,
    DateTime? scheduledFor,
  }) async {
    if (scheduledFor != null && !scheduledFor.isAfter(DateTime.now())) {
      throw const PostRepositoryException(
        'Pick a time in the future to schedule a post.',
      );
    }
    final snapshot = await _scheduled.doc(id).get();
    if (!snapshot.exists) return;
    if (snapshot.data()?['ownerUid'] != ownerUid) {
      throw const PostRepositoryException(
        'You can only edit your own scheduled posts.',
      );
    }
    final updates = <String, Object?>{};
    if (content != null) updates['payload.content'] = content;
    if (audience != null) updates['payload.audience'] = audience;
    if (scheduledFor != null) {
      updates['scheduledFor'] = scheduledFor.toUtc().toIso8601String();
    }
    if (updates.isEmpty) return;
    await _scheduled.doc(id).update(updates);
  }

  /// Archives or restores a scheduled post.
  Future<void> archiveScheduledPost({
    required String id,
    required String ownerUid,
    bool archived = true,
  }) async {
    final snapshot = await _scheduled.doc(id).get();
    if (!snapshot.exists) return;
    if (snapshot.data()?['ownerUid'] != ownerUid) {
      throw const PostRepositoryException(
        'You can only change your own scheduled posts.',
      );
    }
    await _scheduled.doc(id).update({
      'status': archived ? 'archived' : 'pending',
    });
  }

  /// Publishes a scheduled post immediately.
  Future<void> publishScheduledPostNow({
    required String id,
    required String ownerUid,
    required String ownerUsername,
    required String ownerDisplayName,
    String? ownerPhotoUrl,
  }) async {
    final snapshot = await _scheduled.doc(id).get();
    if (!snapshot.exists) return;
    final data = snapshot.data() ?? <String, dynamic>{};
    if (data['ownerUid'] != ownerUid) {
      throw const PostRepositoryException(
        'You can only publish your own scheduled posts.',
      );
    }
    final payload = PostComposerSnapshot.fromMap(
      Map<String, dynamic>.from(data['payload'] as Map? ?? {}),
    );
    if (payload.isEmpty) {
      await _scheduled.doc(id).delete();
      return;
    }
    await createPost(
      authorUid: ownerUid,
      authorUsername: (data['ownerUsername'] as String?) ?? ownerUsername,
      authorDisplayName:
          (data['ownerDisplayName'] as String?) ?? ownerDisplayName,
      authorPhotoUrl: (data['ownerPhotoUrl'] as String?) ?? ownerPhotoUrl,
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
      poll: payload.poll,
    );
    await _scheduled.doc(id).delete();
  }

  /// Publishes every scheduled post of [ownerUid] whose time has been
  /// reached. Returns the number of published posts.
  Future<int> publishDueScheduledPosts({
    required String ownerUid,
    required String ownerUsername,
    required String ownerDisplayName,
    String? ownerPhotoUrl,
  }) async {
    final now = DateTime.now();
    final snapshot = await _scheduled
        .where('ownerUid', isEqualTo: ownerUid)
        .where(
          'scheduledFor',
          isLessThanOrEqualTo: now.toUtc().toIso8601String(),
        )
        .get();

    var published = 0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      // Archived entries must never auto-publish. Entries claimed by the
      // server-side scheduler (status: 'publishing') are skipped so the
      // client timer can never double-publish them.
      final status = (data['status'] as String?) ?? 'pending';
      if (status == 'archived' || status == 'publishing') {
        continue;
      }
      final payload = PostComposerSnapshot.fromMap(
        Map<String, dynamic>.from(data['payload'] as Map? ?? {}),
      );
      if (payload.isEmpty) {
        await doc.reference.delete();
        continue;
      }
      try {
        await createPost(
          authorUid: ownerUid,
          authorUsername: (data['ownerUsername'] as String?) ?? ownerUsername,
          authorDisplayName:
              (data['ownerDisplayName'] as String?) ?? ownerDisplayName,
          authorPhotoUrl: (data['ownerPhotoUrl'] as String?) ?? ownerPhotoUrl,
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
          poll: payload.poll,
          scheduledFor: payload.scheduledFor,
        );
        await doc.reference.delete();
        published++;
      } catch (_) {
        // Keep the schedule entry so a later run can retry it.
      }
    }
    return published;
  }

  // ==========================================================================
  // HELPERS
  // ==========================================================================

  Future<String> _createPollDocument({
    required PostPollDraft poll,
    required String authorUid,
    required String authorUsername,
    required String authorDisplayName,
    String? authorPhotoUrl,
  }) async {
    final options = poll.cleanedOptions;
    final id = await _pollRepository.createPoll(
      question: poll.question,
      options: [
        for (var i = 0; i < options.length; i++)
          poll_models.PollOption(id: 'option_$i', text: options[i]),
      ],
      duration: Duration(hours: poll.durationHours),
    );
    await _firestore.collection('polls').doc(id).update({
      'postQuestion': poll.question.trim(),
      'authorDisplayName': authorDisplayName,
      'authorPhotoUrl': authorPhotoUrl,
      'userId': authorUid,
      'username': authorUsername,
    });
    return id;
  }

  /// Keeps the `hashtags` catalogue in sync with the published posts.
  Future<void> _syncHashtagCounters(
    Iterable<String> hashtags, {
    required int delta,
  }) async {
    for (final hashtag in hashtags) {
      final normalized = ComposerParser.storageForm(hashtag);
      if (normalized.isEmpty) continue;
      final ref = _firestore
          .collection(AppConstants.hashtagsCollection)
          .doc(normalized);
      if (delta == 0) {
        await ref.set({
          'name': normalized,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        await ref.set({
          'name': normalized,
          'postCount': FieldValue.increment(delta),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }
  }

  Future<void> _notifyTaggedAndMentioned({
    required PostModel post,
    required List<String> taggedUserIds,
    required List<String> mentions,
  }) async {
    final recipients = <String>{...taggedUserIds};

    // Resolve @mentions (usernames) to user ids through the username catalogue.
    for (final mention in mentions.take(10)) {
      final snapshot = await _firestore
          .collection('usernames')
          .doc(mention.toLowerCase())
          .get();
      final uid = snapshot.data()?['uid'] as String?;
      if (uid != null && uid.isNotEmpty) recipients.add(uid);
    }

    recipients.remove(post.authorUid);

    for (final uid in recipients) {
      await _createNotification(
        targetUid: uid,
        actorUid: post.authorUid,
        actorUsername: post.authorUsername,
        actorDisplayName: post.authorDisplayName,
        actorPhotoUrl: post.authorPhotoUrl,
        type: NotificationType.mention,
        postId: post.id,
        previewText: 'tagged you in a post',
      );
    }
  }

  /// Notifies the author's followers about a newly published post. Batched
  /// fan-out, capped at 200 followers, fire-and-forget.
  Future<void> _notifyFollowersNewPost(
    PostModel post, {
    required bool isPoll,
  }) async {
    try {
      final followers = await _users
          .doc(post.authorUid)
          .collection('followers')
          .limit(200)
          .get();
      await _notificationRepository.createNotifications(
        followers.docs
            .map((doc) => doc.id)
            .where((uid) => uid.isNotEmpty && uid != post.authorUid)
            .map(
              (uid) => NotificationModel(
                id: '',
                targetUid: uid,
                actorUid: post.authorUid,
                actorUsername: post.authorUsername,
                actorDisplayName: post.authorDisplayName,
                actorPhotoUrl: post.authorPhotoUrl,
                type: NotificationType.system,
                postId: post.id,
                targetPath: '/post/${post.id}',
                previewText: isPoll ? 'shared a new poll' : 'shared a new post',
                createdAt: DateTime.now(),
              ),
            ),
      );
    } catch (_) {
      // Notification fan-out is best-effort.
    }
  }

  Future<void> _createNotification({
    required String targetUid,
    required String actorUid,
    required String actorUsername,
    required String actorDisplayName,
    String? actorPhotoUrl,
    required NotificationType type,
    String? postId,
    String? previewText,
  }) async {
    if (targetUid.isEmpty || targetUid == actorUid) return;
    await _notificationRepository.createNotification(
      NotificationModel(
        id: '',
        targetUid: targetUid,
        actorUid: actorUid,
        actorUsername: actorUsername,
        actorDisplayName: actorDisplayName,
        actorPhotoUrl: actorPhotoUrl,
        type: type,
        postId: postId,
        previewText: previewText,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _deleteMediaFiles(Object? mediaUrls, Object? videoUrl) async {
    final urls = <String>[
      if (mediaUrls is List) ...mediaUrls.map((e) => e.toString()),
      if (videoUrl is String) videoUrl,
    ];
    if (urls.every((url) => url.isEmpty)) return;
    final admin = await cloudinaryAdminClient();
    for (final url in urls) {
      if (url.isEmpty) continue;
      // Media cleanup is best effort; a missing object or third-party URL
      // (e.g. a Cloudflare R2 object) is ignored.
      await admin.deleteByUrl(url, resourceType: 'image');
      await admin.deleteByUrl(url, resourceType: 'video');
    }
  }

  String _extensionOf(XFile file, {required String fallback}) {
    final name = file.name;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return fallback;
    final extension = name.substring(dot + 1).toLowerCase();
    if (!RegExp(r'^[a-z0-9]{1,10}$').hasMatch(extension)) return fallback;
    return extension;
  }

  String _contentType(String extension) => switch (extension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    'heic' || 'heif' => 'image/heic',
    'bmp' => 'image/bmp',
    'avif' => 'image/avif',
    'mp4' => 'video/mp4',
    'webm' => 'video/webm',
    'mov' => 'video/quicktime',
    'mkv' => 'video/x-matrosoup',
    _ =>
      extension.startsWith('video') ? 'application/octet-stream' : 'image/jpeg',
  };
}

/// A repository failure with a message that is safe to show in the UI.
class PostRepositoryException implements Exception {
  const PostRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One page of paginated profile posts (see
/// [PostRepository.getSharedPostsByUserPage]).
class ProfilePostsPage {
  const ProfilePostsPage({
    required this.posts,
    required this.cursor,
    required this.hasMore,
  });

  final List<PostModel> posts;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}
