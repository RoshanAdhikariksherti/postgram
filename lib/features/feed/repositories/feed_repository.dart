import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/feed/models/feed_post_model.dart';
import 'package:postgram/features/feed/repositories/feed_ranker.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/repositories/reel_repository.dart';

/// ============================================================================
/// FEED REPOSITORY
/// ============================================================================
///
/// Repository for fetching feed posts
///
/// ============================================================================

class FeedRepository {
  static const _firestoreWhereInLimit = 10;

  /// How long the user-action hydration cache stays fresh. Short TTL keeps
  /// liked/saved state roughly correct across screens without re-reading the
  /// five user subcollections on every feed load.
  static const _hydrateCacheTtl = Duration(minutes: 2);

  final FirebaseFirestore _firestore;

  FeedRepository(this._firestore);

  // ---------------------------------------------------------------------------
  // User-action hydration cache (likes / bookmarks / muted / snoozed / reposts)
  // ---------------------------------------------------------------------------
  // _hydrateUserActions used to read five user subcollections on EVERY feed
  // load (initial + every pagination page + every refresh). This cache serves
  // those reads from memory for [_hydrateCacheTtl] and is invalidated after
  // any like/save/repost/mute/snooze write so the feed never shows stale
  // action state right after the user acted.
  DateTime? _hydrateCachedAt;
  String? _hydrateCacheUserId;
  final Map<String, Set<String>> _hydrateCache = <String, Set<String>>{};

  bool get _hasFreshHydrateCache {
    final cachedAt = _hydrateCachedAt;
    if (cachedAt == null) return false;
    return DateTime.now().difference(cachedAt) < _hydrateCacheTtl;
  }

  void _invalidateHydrateCache() {
    _hydrateCachedAt = null;
    _hydrateCache.clear();
  }

  // ---------------------------------------------------------------------------
  // Pagination cursor cache
  // ---------------------------------------------------------------------------
  // Every paginated fetch used to pay one extra `doc.get()` round-trip just
  // to resolve `lastPostId` into a DocumentSnapshot for startAfterDocument.
  // Since each page query already returns those snapshots, we remember them
  // by post id and serve the cursor from memory.
  static const _cursorCacheMaxEntries = 500;
  final Map<String, DocumentSnapshot<Object?>> _cursorCache =
      <String, DocumentSnapshot<Object?>>{};

  void _cacheCursorDocs(Iterable<DocumentSnapshot<Object?>> docs) {
    for (final doc in docs) {
      _cursorCache[doc.id] = doc;
    }
    if (_cursorCache.length > _cursorCacheMaxEntries) {
      _cursorCache.clear();
    }
  }

  /// Resolve a pagination cursor from the cache when possible; only falls
  /// back to a network `doc.get()` on a cache miss (e.g. cold start or a
  /// cursor id from an older session page).
  Future<DocumentSnapshot<Object?>> _resolveCursor(
    String collectionPath,
    String lastPostId,
  ) async {
    final cached = _cursorCache[lastPostId];
    if (cached != null) return cached;
    final doc = await _firestore.collection(collectionPath).doc(lastPostId).get();
    if (doc.exists) _cursorCache[doc.id] = doc;
    return doc;
  }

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
        final lastDoc = await _resolveCursor(
          AppConstants.postsCollection,
          lastPostId,
        );
        if (lastDoc.exists) {
          query = query.startAfterDocument(lastDoc);
        }
      }

      final snapshot = await query.get();
      _cacheCursorDocs(snapshot.docs);
      final posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();
      return _hydrateUserActions(await _hideExpiredPollPosts(posts));
    } catch (e) {
      throw Exception('Failed to fetch latest posts: $e');
    }
  }

  /// Get posts for "For You" feed (algorithm-based).
  ///
  /// Uses a Facebook / TikTok-style ranking ([FeedRanker]): engagement velocity
  /// with exponential recency decay, author + topic affinity from the viewer's
  /// graph, content-type preference, and an exploration jitter. A batch of
  /// public Reels is fetched, scored with the same engine, and interleaved at a
  /// target density so short-video surfaces naturally in the feed.
  ///
  /// [engagedHashtags] are lower-cased topics/hashtags the viewer interacts with
  /// (passed from the provider's feed preferences).
  Future<List<FeedPost>> getForYouPosts({
    int limit = 20,
    String? lastPostId,
    Set<String> engagedHashtags = const <String>{},
  }) async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;

      // Build the affinity profile (who the viewer follows) and fetch the two
      // candidate pools in parallel — posts and reels — plus the following set.
      final postQuery = _firestore
          .collection(AppConstants.postsCollection)
          .where('audience', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(limit * 2);
      final reelsRepo = ReelRepository(firestore: _firestore);

      final futures = <Future<Object?>>[
        postQuery.get(),
        // Over-fetch reels so the interleave can still spread them out.
        reelsRepo.getTrendingReels(limit: (limit * 0.6).ceil().clamp(4, 20)),
        if (userId != null)
          _firestore
              .collection('users')
              .doc(userId)
              .collection('following')
              .get()
        else
          Future<Object?>.value(null),
      ];

      final results = await Future.wait(futures);
      final postSnapshot = results[0] as QuerySnapshot<Object?>;
      final reels = results[1] as List<ReelModel>;
      final followingSnapshot = results[2] as QuerySnapshot<Object?>?;

      final followedAuthors =
          followingSnapshot?.docs.map((d) => d.id).toSet() ?? const <String>{};

      final posts = await _hideExpiredPollPosts(
        postSnapshot.docs.map((doc) => FeedPost.fromFirestore(doc)).toList(),
      );
      final reelFeedItems = reels.map(_reelToFeedPost).toList();

      final affinity = AffinityProfile(
        followedAuthors: followedAuthors,
        engagedHashtags: engagedHashtags,
        videoAffinity: 1.0,
      );

      final now = DateTime.now();
      final rng = math.Random();

      final rankedPosts = FeedRanker.rank(posts, affinity, now, rng);
      final rankedReels = FeedRanker.rank(reelFeedItems, affinity, now, rng);

      final mixed = FeedRanker.interleaveReels(
        posts: rankedPosts,
        reels: rankedReels,
        rng: rng,
      );

      _cacheCursorDocs(postSnapshot.docs);
      return _hydrateUserActions(mixed.take(limit).toList());
    } catch (e) {
      throw Exception('Failed to fetch for you posts: $e');
    }
  }

  /// Convert a Reel into a feed card model, flagged [FeedPost.isReel] so the
  /// home screen routes its tap to the reel viewer.
  FeedPost _reelToFeedPost(ReelModel reel) {
    final creator = reel.creator;
    return FeedPost(
      id: reel.id,
      userId: reel.creatorId,
      username: creator?.username ?? '',
      displayName: creator?.displayName,
      userAvatar: creator?.profileImageUrl,
      caption: reel.caption.isNotEmpty ? reel.caption : reel.title,
      mediaType: PostMediaType.video,
      videoUrl: reel.videoUrl,
      videoThumbnail: reel.thumbnailUrl ?? reel.coverImageUrl,
      videoDuration: Duration(seconds: reel.duration),
      hashtags: reel.hashtags,
      createdAt: reel.createdAt,
      updatedAt: reel.updatedAt,
      likeCount: reel.likes,
      commentCount: reel.comments,
      shareCount: reel.shares,
      saveCount: reel.saves,
      isLiked: reel.isLiked,
      isSaved: reel.isSaved,
      isPublic: reel.isPublic,
      location: reel.location,
      isReel: true,
    );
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

      // NB: we deliberately do NOT bail when [followingIds] is empty. Close
      // friends are chosen independently of the following graph, so a viewer who
      // follows no one must still see the Close Friends posts their friends
      // shared with them. The public chunk loop below simply runs zero queries in
      // that case, and the Close-friends bucket still executes.
      final postsCollection = _firestore.collection(
        AppConstants.postsCollection,
      );
      DocumentSnapshot<Object?>? cursor;
      if (lastPostId != null) {
        final lastDoc = await _resolveCursor(
          AppConstants.postsCollection,
          lastPostId,
        );
        if (lastDoc.exists) cursor = lastDoc;
      }

      final postsById = <String, FeedPost>{};
      final ids = followingIds.toList();
      // Run every chunk/field query in parallel instead of sequentially —
      // this is the difference between one round-trip and many for large
      // following lists.
      final queries = <Future<QuerySnapshot<Object?>>>[];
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
          queries.add(query.get());
        }
      }

      // Close-friends bucket: restricted posts where the signed-in viewer is
      // explicitly on the author's `allowedViewerUids` snapshot (written at
      // publish time). These are excluded from the `audience == 'public'`
      // queries above, so without this bucket a Close Friends post would never
      // surface in the Following feed. Ordered the same way (createdAt desc) so
      // the shared cursor paginates correctly; requires the composite index
      // (audience ASC, allowedViewerUids ARRAY, createdAt DESC).
      Query cfQuery = postsCollection
          .where('audience', whereIn: ['close_friends', 'closeFriends'])
          .where('allowedViewerUids', arrayContains: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit);
      if (cursor != null) cfQuery = cfQuery.startAfterDocument(cursor);
      queries.add(cfQuery.get());

      final snapshots = await Future.wait(queries);
      for (final snapshot in snapshots) {
        _cacheCursorDocs(snapshot.docs);
        for (final doc in snapshot.docs) {
          final post = FeedPost.fromFirestore(doc);
          postsById.putIfAbsent(post.id, () => post);
        }
      }

      final posts = postsById.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return _hydrateUserActions(
        await _hideExpiredPollPosts(posts.take(limit).toList()),
      );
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
        final lastDoc = await _resolveCursor('posts', lastPostId);
        if (lastDoc.exists) {
          query = query.startAfterDocument(lastDoc);
        }
      }

      final snapshot = await query.get();
      _cacheCursorDocs(snapshot.docs);
      final posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();
      return _hydrateUserActions(await _hideExpiredPollPosts(posts));
    } catch (e) {
      throw Exception('Failed to fetch group posts: $e');
    }
  }

  /// Server-side filtered public feed.
  ///
  /// Pushes the constraints Firestore can express — the hashtag set
  /// (`arrayContainsAny`), a specific author list (`whereIn`) and a date floor
  /// (`createdAt >= since`) — into the query so results are drawn from the whole
  /// collection, not just the already-loaded feed window. To respect Firestore's
  /// "one `in` + one array-contains-any" limit and keep the composite index set
  /// small, we use the author restriction when [authorUids] is supplied and the
  /// hashtag restriction otherwise; the caller still refines content-type /
  /// media / exact people on the returned page.
  Future<List<FeedPost>> getFilteredPosts({
    List<String> hashtags = const [],
    List<String>? authorUids,
    DateTime? since,
    int limit = 60,
    String? lastPostId,
  }) async {
    try {
      final postsCollection = _firestore.collection(
        AppConstants.postsCollection,
      );
      DocumentSnapshot<Object?>? cursor;
      if (lastPostId != null) {
        final lastDoc = await _resolveCursor(
          AppConstants.postsCollection,
          lastPostId,
        );
        if (lastDoc.exists) cursor = lastDoc;
      }

      Query query = postsCollection.where('audience', isEqualTo: 'public');
      final cleanHashtags = hashtags
          .map((h) => h.replaceAll('#', '').trim().toLowerCase())
          .where((h) => h.isNotEmpty)
          .take(30)
          .toList();
      final cleanAuthors = authorUids?.where((u) => u.isNotEmpty).toList();

      if (cleanAuthors != null && cleanAuthors.isNotEmpty) {
        // `whereIn` caps at 30; the caller's selected people are small.
        query = query.where(
          'authorUid',
          whereIn: cleanAuthors.length > 30
              ? cleanAuthors.sublist(0, 30)
              : cleanAuthors,
        );
      } else if (cleanHashtags.isNotEmpty) {
        query = query.where('hashtags', arrayContainsAny: cleanHashtags);
      }

      if (since != null) {
        query = query.where('createdAt', isGreaterThanOrEqualTo: since.toUtc().toIso8601String());
      }
      query = query
          .orderBy('createdAt', descending: true)
          .limit(limit);
      if (cursor != null) query = query.startAfterDocument(cursor);

      final snapshot = await query.get();
      _cacheCursorDocs(snapshot.docs);
      final posts = snapshot.docs
          .map((doc) => FeedPost.fromFirestore(doc))
          .toList();
      return _hydrateUserActions(await _hideExpiredPollPosts(posts));
    } catch (e) {
      throw Exception('Failed to fetch filtered posts: $e');
    }
  }

  /// Best-effort cache of poll end times for legacy poll posts published before
  /// `pollEndsAt` was snapshotted onto the post document.
  final Map<String, DateTime?> _pollEndsAtCache = {};

  /// Removes poll posts whose poll has already ended so expired polls stop
  /// surfacing in the feed. Posts carrying `pollEndsAt` are filtered directly;
  /// legacy poll posts have their end time resolved from the polls collection
  /// once (cached). Lookup failures never hide a post.
  Future<List<FeedPost>> _hideExpiredPollPosts(List<FeedPost> posts) async {
    final unresolved = posts
        .where((p) => (p.pollId?.isNotEmpty ?? false) && p.pollEndsAt == null)
        .map((p) => p.pollId!)
        .where((id) => !_pollEndsAtCache.containsKey(id))
        .toList();
    for (final id in unresolved) {
      try {
        final doc = await _firestore.collection('polls').doc(id).get();
        final ends = doc.data()?['endsAt'];
        _pollEndsAtCache[id] = ends is Timestamp ? ends.toDate() : null;
      } catch (_) {
        _pollEndsAtCache[id] = null;
      }
    }
    final now = DateTime.now();
    return posts.where((p) {
      final pollId = p.pollId;
      if (pollId == null || pollId.isEmpty) return true;
      final endsAt = p.pollEndsAt ?? _pollEndsAtCache[pollId];
      return endsAt == null || endsAt.isAfter(now);
    }).toList();
  }

  Future<List<FeedPost>> _hydrateUserActions(List<FeedPost> posts) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || posts.isEmpty) return posts;

    final userRef = _firestore.collection('users').doc(userId);

    Set<String>? cached(String key) => _hydrateCache[key];

    // Serve the decoration reads from cache when fresh and for the same user.
    if (_hasFreshHydrateCache && _hydrateCacheUserId == userId) {
      return _applyUserActions(
        posts,
        cached('likes') ?? const <String>{},
        cached('loves') ?? const <String>{},
        cached(AppConstants.bookmarksCollection) ?? const <String>{},
        cached('muted_users') ?? const <String>{},
        cached('snoozed_users') ?? const <String>{},
        cached('reposts') ?? const <String>{},
        cached('not_interested') ?? const <String>{},
        cached('hidden_posts') ?? const <String>{},
      );
    }

    // These reads only decorate feed cards. A failure in one user's action
    // collection must not turn an otherwise successful post query into a
    // failed feed (for example, when one collection is temporarily offline or
    // its rules are being deployed).
    Future<Set<String>> readIds(String collection, String cacheKey) async {
      try {
        final snapshot = await userRef.collection(collection).get();
        final ids = snapshot.docs.map((doc) => doc.id).toSet();
        _hydrateCache[cacheKey] = ids;
        return ids;
      } catch (_) {
        // Cache whatever we last knew so a transient failure does not wipe
        // previously hydrated state.
        return cached(cacheKey) ?? <String>{};
      }
    }

    Future<Set<String>> readSnoozedIds() async {
      try {
        final snapshot = await userRef.collection('snoozed_users').get();
        final now = Timestamp.now();
        final ids = snapshot.docs
            .where((doc) {
              final until = doc.data()['snoozedUntil'];
              return until is Timestamp && until.compareTo(now) > 0;
            })
            .map((doc) => doc.id)
            .toSet();
        _hydrateCache['snoozed_users'] = ids;
        return ids;
      } catch (_) {
        return cached('snoozed_users') ?? <String>{};
      }
    }

    final results = await Future.wait<Set<String>>([
      readIds('likes', 'likes'),
      readIds('loves', 'loves'),
      readIds(AppConstants.bookmarksCollection, 'bookmarks'),
      readIds('muted_users', 'muted_users'),
      readSnoozedIds(),
      readIds('reposts', 'reposts'),
      readIds('not_interested', 'not_interested'),
      readIds('hidden_posts', 'hidden_posts'),
    ]);
    _hydrateCacheUserId = userId;
    _hydrateCachedAt = DateTime.now();

    return _applyUserActions(
      posts,
      results[0],
      results[1],
      results[2],
      results[3],
      results[4],
      results[5],
      results[6],
      results[7],
    );
  }

  List<FeedPost> _applyUserActions(
    List<FeedPost> posts,
    Set<String> likedIds,
    Set<String> lovedIds,
    Set<String> savedIds,
    Set<String> mutedIds,
    Set<String> snoozedIds,
    Set<String> repostedIds,
    Set<String> notInterestedIds,
    Set<String> hiddenIds,
  ) {
    return posts
        .where(
          (post) =>
              !mutedIds.contains(post.userId) &&
              !snoozedIds.contains(post.userId) &&
              !notInterestedIds.contains(post.id) &&
              !hiddenIds.contains(post.id),
        )
        .map(
          (post) => post.copyWith(
            isLiked: likedIds.contains(post.id),
            isLoved: lovedIds.contains(post.id),
            isSaved: savedIds.contains(post.id),
            isReposted: repostedIds.contains(post.id),
          ),
        )
        .toList();
  }

  /// Records a "Not interested" negative-feedback signal (spec §3/§5): the post
  /// is hidden from the viewer's feed and counted toward the negative-feedback
  /// rate. Owner-only write (see firestore.rules).
  Future<void> markNotInterested({
    required String userId,
    required String postId,
  }) async {
    if (userId.isEmpty || postId.isEmpty) return;
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection('not_interested')
        .doc(postId)
        .set({'postId': postId, 'createdAt': FieldValue.serverTimestamp()});
    _invalidateHydrateCache();
  }

  /// Explicitly hides a single post from the viewer's feed (spec §3). Owner-only.
  Future<void> hidePost({
    required String userId,
    required String postId,
  }) async {
    if (userId.isEmpty || postId.isEmpty) return;
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection('hidden_posts')
        .doc(postId)
        .set({'postId': postId, 'createdAt': FieldValue.serverTimestamp()});
    _invalidateHydrateCache();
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
      _invalidateHydrateCache();
      return liked;
    } catch (e) {
      throw Exception('Failed to like post: $e');
    }
  }

  /// Toggles the current user's love reaction on [postId]. Mirrors [likePost]
  /// but writes `lovesCount`/`lovedByUids` plus the user's `loves` index doc.
  Future<bool> lovePost({
    required String postId,
    required String userId,
  }) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final userLoveRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('loves')
          .doc(postId);

      var loved = false;
      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        final loveDoc = await transaction.get(userLoveRef);
        if (!postDoc.exists) throw StateError('Post not found');
        final postData = postDoc.data() ?? <String, dynamic>{};
        final lovedBy = List<String>.from(
          postData['lovedByUids'] as List? ?? [],
        );
        final isLoved = loveDoc.exists || lovedBy.contains(userId);
        loved = !isLoved;
        final currentLoves =
            (postData['lovesCount'] as num?)?.toInt() ??
            (postData['loveCount'] as num?)?.toInt() ??
            0;
        final newLoves = isLoved
            ? (currentLoves - 1).clamp(0, 1 << 31)
            : currentLoves + 1;
        if (isLoved) {
          lovedBy.remove(userId);
        } else if (!lovedBy.contains(userId)) {
          lovedBy.add(userId);
        }

        transaction.update(postRef, {
          'lovesCount': newLoves,
          'lovedByUids': lovedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (isLoved) {
          transaction.delete(userLoveRef);
        } else {
          transaction.set(userLoveRef, {
            'postId': postId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });
      _invalidateHydrateCache();
      return loved;
    } catch (e) {
      throw Exception('Failed to love post: $e');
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
      _invalidateHydrateCache();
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

      // Batch-load bookmarked posts in chunks instead of one get() per post
      // (an N+1 pattern that made the saved-posts screen crawl).
      final postIds = bookmarks.docs
          .map((bookmark) =>
              bookmark.data()['postId'] as String? ?? bookmark.id)
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final postsById = <String, FeedPost>{};
      for (var offset = 0; offset < postIds.length; offset += 10) {
        final end = math.min(offset + 10, postIds.length);
        final chunk = postIds.sublist(offset, end);
        final snapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final doc in snapshot.docs) {
          postsById[doc.id] = FeedPost.fromFirestore(doc)
              .copyWith(isSaved: true);
        }
      }
      // Preserve newest-saved-first ordering from the bookmarks query.
      final posts = postIds
          .map((id) => postsById[id])
          .whereType<FeedPost>()
          .toList();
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
      _invalidateHydrateCache();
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
    _invalidateHydrateCache();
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
      _invalidateHydrateCache();
      return false;
    }
    await muteRef.set({'mutedAt': FieldValue.serverTimestamp()});
    _invalidateHydrateCache();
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
    _invalidateHydrateCache();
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
