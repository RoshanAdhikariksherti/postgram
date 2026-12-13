import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';

/// ============================================================================
/// FEED REPOSITORY
/// ============================================================================
///
/// Repository for fetching feed posts
///
/// ============================================================================

class FeedRepository {
  static const _firestoreWhereInLimit = 10;

  final FirebaseFirestore _firestore;

  FeedRepository(this._firestore);

  /// Get latest posts for the feed
  Future<List<FeedPost>> getLatestPosts({
    int limit = 20,
    String? lastPostId,
  }) async {
    try {
      Query query = _firestore
          .collection(AppConstants.postsCollection)
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (lastPostId != null) {
        final lastDoc = await _firestore
            .collection(AppConstants.postsCollection)
            .doc(lastPostId)
            .get();
        if (lastDoc.exists) {
          query = query.startAfterDocument(lastDoc);
        }
      }

      final snapshot = await query.get();
      final posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();
      return _hydrateUserActions(posts);
    } catch (e) {
      throw Exception('Failed to fetch latest posts: $e');
    }
  }

  /// Get posts for "For You" feed (algorithm-based)
  Future<List<FeedPost>> getForYouPosts({
    int limit = 20,
    String? lastPostId,
  }) async {
    try {
      // Get all recent posts first
      Query query = _firestore
          .collection(AppConstants.postsCollection)
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(limit * 2); // Fetch more for ranking

      if (lastPostId != null) {
        final lastDoc = await _firestore
            .collection(AppConstants.postsCollection)
            .doc(lastPostId)
            .get();
        if (lastDoc.exists) {
          query = query.startAfterDocument(lastDoc);
        }
      }

      final snapshot = await query.get();
      var posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();

      // Apply ranking algorithm
      posts = _rankPosts(posts);

      return _hydrateUserActions(posts.take(limit).toList());
    } catch (e) {
      throw Exception('Failed to fetch for you posts: $e');
    }
  }

  /// Apply ranking algorithm to posts
  List<FeedPost> _rankPosts(List<FeedPost> posts) {
    final now = DateTime.now();

    // Sort by engagement score + recency
    posts.sort((a, b) {
      final scoreA = _calculatePostScore(a, now);
      final scoreB = _calculatePostScore(b, now);
      return scoreB.compareTo(scoreA);
    });

    return posts;
  }

  /// Calculate engagement score for a post
  double _calculatePostScore(FeedPost post, DateTime now) {
    final ageInHours = now.difference(post.createdAt).inHours.toDouble();
    final engagementScore =
        (post.likeCount * 2.0) +
        (post.commentCount * 3.0) +
        (post.shareCount * 4.0);

    // Recency factor - newer posts get higher score
    final recencyFactor = ageInHours + 1.0;

    // Quality bonus
    double qualityBonus = 0.0;
    if (post.isVerified) qualityBonus += 5.0;
    if (post.hasMedia) qualityBonus += 3.0;
    if (post.hashtags != null && post.hashtags!.isNotEmpty) qualityBonus += 1.0;

    // Final score (higher is better)
    return (engagementScore / recencyFactor) + qualityBonus;
  }

  /// Get posts from followed users.
  ///
  /// Firestore limits each `whereIn` to ten values. Query fixed-size chunks for
  /// both the canonical author field and its legacy alias, then merge by date.
  /// The `audience == public` filter is required: the `posts` list rule only
  /// admits public posts (or the caller's own), and Firestore rejects list
  /// queries it cannot prove satisfy the rule with `permission-denied`.
  Future<List<FeedPost>> getFollowingPosts({
    required String userId,
    int limit = 20,
    String? lastPostId,
  }) async {
    if (userId.trim().isEmpty) {
      throw StateError('Sign in to view your following feed.');
    }

    try {
      final followingSnapshot = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .collection('following')
          .get();
      final followingIds = followingSnapshot.docs.map((doc) => doc.id).toSet();

      if (followingIds.isEmpty) return [];

      final postsCollection = _firestore.collection(
        AppConstants.postsCollection,
      );
      DocumentSnapshot? cursor;
      if (lastPostId != null) {
        final lastDoc = await postsCollection.doc(lastPostId).get();
        if (lastDoc.exists) cursor = lastDoc;
      }

      final postsById = <String, FeedPost>{};
      final ids = followingIds.toList();
      for (
        var offset = 0;
        offset < ids.length;
        offset += _firestoreWhereInLimit
      ) {
        final end = math.min(offset + _firestoreWhereInLimit, ids.length);
        final chunk = ids.sublist(offset, end);
        for (final authorField in ['authorUid', 'userId']) {
          Query query = postsCollection
              .where(authorField, whereIn: chunk)
              .where('audience', isEqualTo: 'public')
              .orderBy('createdAt', descending: true)
              .limit(limit);
          if (cursor != null) query = query.startAfterDocument(cursor);

          final snapshot = await query.get();
          for (final doc in snapshot.docs) {
            final post = FeedPost.fromFirestore(doc);
            postsById.putIfAbsent(post.id, () => post);
          }
        }
      }

      final posts = postsById.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return _hydrateUserActions(posts.take(limit).toList());
    } catch (e) {
      throw Exception('Failed to fetch following posts: $e');
    }
  }

  /// Get group posts.
  ///
  /// Group posts are stored in the shared `posts` collection with a `groupId`
  /// marker, which is where the composer writes them.
  Future<List<FeedPost>> getGroupPosts({
    required String groupId,
    int limit = 20,
    String? lastPostId,
  }) async {
    try {
      Query query = _firestore
          .collection('posts')
          .where('groupId', isEqualTo: groupId)
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (lastPostId != null) {
        final lastDoc = await _firestore
            .collection('posts')
            .doc(lastPostId)
            .get();
        if (lastDoc.exists) {
          query = query.startAfterDocument(lastDoc);
        }
      }

      final snapshot = await query.get();
      final posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();
      return _hydrateUserActions(posts);
    } catch (e) {
      throw Exception('Failed to fetch group posts: $e');
    }
  }

  Future<List<FeedPost>> _hydrateUserActions(List<FeedPost> posts) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || posts.isEmpty) return posts;

    final userRef = _firestore.collection('users').doc(userId);
    // These reads only decorate feed cards. A failure in one user's action
    // collection must not turn an otherwise successful post query into a
    // failed feed (for example, when one collection is temporarily offline or
    // its rules are being deployed).
    Future<Set<String>> readIds(String collection) async {
      try {
        final snapshot = await userRef.collection(collection).get();
        return snapshot.docs.map((doc) => doc.id).toSet();
      } catch (_) {
        return <String>{};
      }
    }

    Future<Set<String>> readSnoozedIds() async {
      try {
        final snapshot = await userRef.collection('snoozed_users').get();
        final now = Timestamp.now();
        return snapshot.docs
            .where((doc) {
              final until = doc.data()['snoozedUntil'];
              return until is Timestamp && until.compareTo(now) > 0;
            })
            .map((doc) => doc.id)
            .toSet();
      } catch (_) {
        return <String>{};
      }
    }

    final results = await Future.wait<Set<String>>([
      readIds('likes'),
      readIds(AppConstants.bookmarksCollection),
      readIds('muted_users'),
      readSnoozedIds(),
      readIds('reposts'),
    ]);
    final likedIds = results[0];
    final savedIds = results[1];
    final mutedIds = results[2];
    final snoozedIds = results[3];
    final repostedIds = results[4];

    return posts
        .where(
          (post) =>
              !mutedIds.contains(post.userId) &&
              !snoozedIds.contains(post.userId),
        )
        .map(
          (post) => post.copyWith(
            isLiked: likedIds.contains(post.id),
            isSaved: savedIds.contains(post.id),
            isReposted: repostedIds.contains(post.id),
          ),
        )
        .toList();
  }

  Future<bool> likePost({
    required String postId,
    required String userId,
  }) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final userLikeRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('likes')
          .doc(postId);

      var liked = false;
      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        final likeDoc = await transaction.get(userLikeRef);
        if (!postDoc.exists) throw StateError('Post not found');
        final postData = postDoc.data() ?? <String, dynamic>{};
        final likedBy = List<String>.from(
          postData['likedByUids'] as List? ?? [],
        );
        final isLiked = likeDoc.exists || likedBy.contains(userId);
        liked = !isLiked;
        final currentLikes =
            (postData['likesCount'] as num?)?.toInt() ??
            (postData['likeCount'] as num?)?.toInt() ??
            0;
        final newLikes = isLiked
            ? (currentLikes - 1).clamp(0, 1 << 31)
            : currentLikes + 1;
        if (isLiked) {
          likedBy.remove(userId);
        } else if (!likedBy.contains(userId)) {
          likedBy.add(userId);
        }

        transaction.update(postRef, {
          'likesCount': newLikes,
          'likedByUids': likedBy,
        });
        if (isLiked) {
          transaction.delete(userLikeRef);
        } else {
          transaction.set(userLikeRef, {
            'postId': postId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });
      return liked;
    } catch (e) {
      throw Exception('Failed to like post: $e');
    }
  }

  /// Toggles the current user's repost of [postId] and keeps the shared
  /// repost counter in sync.
  Future<bool> repostPost({
    required String postId,
    required String userId,
    String actorUsername = '',
    String actorDisplayName = '',
    String? actorPhotoUrl,
  }) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final repostRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('reposts')
          .doc(postId);
      final postRepostRef = postRef.collection('reposts').doc(userId);

      var reposted = false;
      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        final repostDoc = await transaction.get(repostRef);
        final postRepostDoc = await transaction.get(postRepostRef);
        if (!postDoc.exists) throw StateError('Post not found');
        final postData = postDoc.data() ?? <String, dynamic>{};
        final current =
            (postData['repostsCount'] as num?)?.toInt() ??
            (postData['shareCount'] as num?)?.toInt() ??
            0;
        final repostedBy = List<String>.from(
          postData['repostedByUids'] as List? ?? [],
        );
        final isReposted =
            repostDoc.exists ||
            postRepostDoc.exists ||
            repostedBy.contains(userId);
        reposted = !isReposted;
        final next = isReposted ? (current - 1).clamp(0, 1 << 31) : current + 1;
        if (isReposted) {
          repostedBy.remove(userId);
        } else if (!repostedBy.contains(userId)) {
          repostedBy.add(userId);
        }

        transaction.update(postRef, {
          'repostsCount': next,
          'repostedByUids': repostedBy,
        });
        if (isReposted) {
          transaction.delete(repostRef);
          transaction.delete(postRepostRef);
        } else {
          final repostData = {
            'postId': postId,
            'createdAt': FieldValue.serverTimestamp(),
          };
          transaction.set(repostRef, repostData);
          transaction.set(postRepostRef, {
            ...repostData,
            'userId': userId,
            'username': actorUsername,
            'displayName': actorDisplayName,
            'photoUrl': actorPhotoUrl,
            'repostedAt': FieldValue.serverTimestamp(),
          });
        }
      });
      return reposted;
    } catch (e) {
      throw Exception('Failed to repost: $e');
    }
  }

  /// Posts the user has saved, newest saved first.
  Future<List<FeedPost>> getSavedPosts({
    required String userId,
    int limit = 30,
  }) async {
    if (userId.trim().isEmpty) return [];
    try {
      final bookmarks = await _firestore
          .collection('users')
          .doc(userId)
          .collection(AppConstants.bookmarksCollection)
          .orderBy('savedAt', descending: true)
          .limit(limit)
          .get();
      if (bookmarks.docs.isEmpty) return [];

      final posts = <FeedPost>[];
      for (final bookmark in bookmarks.docs) {
        final postId = bookmark.data()['postId'] as String? ?? bookmark.id;
        final doc = await _firestore.collection('posts').doc(postId).get();
        if (!doc.exists) continue;
        posts.add(FeedPost.fromFirestore(doc).copyWith(isSaved: true));
      }
      return _hydrateUserActions(posts);
    } catch (e) {
      throw Exception('Failed to load saved posts: $e');
    }
  }

  Future<bool> savePost({
    required String postId,
    required String userId,
  }) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final bookmarkRef = _firestore
          .collection('users')
          .doc(userId)
          .collection(AppConstants.bookmarksCollection)
          .doc(postId);

      var saved = false;
      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        final bookmarkDoc = await transaction.get(bookmarkRef);
        if (!postDoc.exists) throw StateError('Post not found');
        final currentSaves =
            (postDoc.data()?['saveCount'] as num?)?.toInt() ?? 0;
        final isSaved = bookmarkDoc.exists;
        saved = !isSaved;
        final newSaves = isSaved
            ? (currentSaves - 1).clamp(0, 1 << 31)
            : currentSaves + 1;

        transaction.update(postRef, {'saveCount': newSaves});
        if (isSaved) {
          transaction.delete(bookmarkRef);
        } else {
          transaction.set(bookmarkRef, {
            'postId': postId,
            'savedAt': FieldValue.serverTimestamp(),
          });
        }
      });
      return saved;
    } catch (e) {
      throw Exception('Failed to save post: $e');
    }
  }

  Future<void> muteAuthor({
    required String userId,
    required String authorId,
  }) async {
    if (userId.isEmpty || authorId.isEmpty || userId == authorId) return;
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection('muted_users')
        .doc(authorId)
        .set({'mutedAt': FieldValue.serverTimestamp()});
  }

  Future<bool> toggleMutedAuthor({
    required String userId,
    required String authorId,
  }) async {
    if (userId.isEmpty || authorId.isEmpty || userId == authorId) {
      throw ArgumentError('A user cannot mute their own posts.');
    }
    final muteRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection('muted_users')
        .doc(authorId);
    final current = await muteRef.get();
    if (current.exists) {
      await muteRef.delete();
      return false;
    }
    await muteRef.set({'mutedAt': FieldValue.serverTimestamp()});
    return true;
  }

  Future<void> snoozeAuthor({
    required String userId,
    required String authorId,
  }) async {
    if (userId.isEmpty || authorId.isEmpty || userId == authorId) return;
    final until = DateTime.now().add(const Duration(days: 30));
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection('snoozed_users')
        .doc(authorId)
        .set({
          'snoozedUntil': Timestamp.fromDate(until),
          'snoozedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String authorId,
    required String reason,
  }) async {
    await _firestore.collection('reports').add({
      'postId': postId,
      'reporterId': reporterId,
      'authorId': authorId,
      'reason': reason,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Get new posts count (for "Showing new posts" button)
  Future<int> getNewPostsCount({required DateTime lastViewedAt}) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('audience', isEqualTo: 'public')
          .where('createdAt', isGreaterThan: Timestamp.fromDate(lastViewedAt))
          .count()
          .get();

      return snapshot.count ?? 0;
    } catch (e) {
      return 0;
    }
  }
}

/// Repository provider
final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(FirebaseFirestore.instance);
});
