import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';

/// Reel Repository - Handles all data operations for reels
class ReelRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ReelRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _reelsCollection = 'reels';
  static const String _reelCommentsCollection = 'reel_comments';
  static const String _reelLikesCollection = 'reel_likes';
  static const String _reelSavesCollection = 'reel_saves';
  static const String _reelViewsCollection = 'reel_views';
  static const String _reelCommentLikesCollection = 'reel_comment_likes';
  static const String _reelSoundSavesCollection = 'reel_sound_saves';

  // Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;
  String get _currentUserId => currentUserId ?? '';

  String _requireCurrentUserId() {
    final userId = currentUserId;
    if (userId == null || userId.isEmpty) {
      throw StateError('Sign in to interact with reels.');
    }
    return userId;
  }

  String generateReelId() => _firestore.collection(_reelsCollection).doc().id;

  // ===========================================================================
  // REELS CRUD OPERATIONS
  // ===========================================================================

  /// Create a new reel
  Future<ReelModel> createReel({
    String? reelId,
    required String videoUrl,
    String? thumbnailUrl,
    String? title,
    String? caption,
    List<String>? hashtags,
    List<String>? mentions,
    String? musicId,
    String? musicName,
    String? musicArtist,
    required int duration,
    bool isPublic = true,
    bool allowComments = true,
    bool allowDuet = true,
    bool allowRemix = true,
    String? location,
    String privacySetting = 'public',
    String? coverImageUrl,
  }) async {
    try {
      final userId = _requireCurrentUserId();
      final id = reelId ?? generateReelId();
      final reel = ReelModel(
        id: id,
        creatorId: userId,
        videoUrl: videoUrl,
        thumbnailUrl: thumbnailUrl,
        title: title ?? '',
        caption: caption ?? '',
        hashtags: hashtags ?? [],
        mentions: mentions ?? [],
        musicId: musicId,
        musicName: musicName,
        musicArtist: musicArtist,
        duration: duration,
        isPublic: isPublic,
        allowComments: allowComments,
        allowDuet: allowDuet,
        allowRemix: allowRemix,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        location: location,
        privacySetting: privacySetting,
        coverImageUrl: coverImageUrl,
      );

      await _firestore
          .collection(_reelsCollection)
          .doc(id)
          .set(reel.toFirestore());

      // Update user's reels count (best-effort; don't fail the reel creation)
      try {
        await _firestore.collection('users').doc(userId).update({
          'reelsCount': FieldValue.increment(1),
        });
      } catch (_) {
        // User doc may not exist yet; reel was created successfully.
      }

      return reel;
    } catch (e) {
      throw Exception('Failed to create reel: $e');
    }
  }

  /// Get a single reel by ID
  Future<ReelModel?> getReel(String reelId) async {
    try {
      final doc = await _firestore
          .collection(_reelsCollection)
          .doc(reelId)
          .get();
      if (doc.exists) {
        final reel = ReelModel.fromFirestore(doc);
        final creator = await _firestore
            .collection('users')
            .doc(reel.creatorId)
            .get();
        final withCreator = creator.exists
            ? reel.copyWith(creator: ReelCreatorModel.fromFirestore(creator))
            : reel;
        final withViewerState = await _applyViewerState([withCreator]);
        return withViewerState.first;
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get reel: $e');
    }
  }

  /// Get reels from users that current user follows.
  /// Falls back to the user's own reels if the composite index is not yet deployed.
  Future<List<ReelModel>> getFollowingReels({
    int limit = 20,
    DocumentSnapshot? lastDocument,
    String? lastReelId,
  }) async {
    try {
      final userId = _requireCurrentUserId();
      // FollowRepository stores the relationship under users/{uid}/following.
      final followsSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('following')
          .get();

      final followingUserIds = <String>{
        ...followsSnapshot.docs.map((doc) => doc.id),
        userId,
      }.toList();
      final cursor = lastDocument ?? await _resolveCursor(lastReelId);

      final creatorChunks = <List<String>>[];
      for (var start = 0; start < followingUserIds.length; start += 30) {
        creatorChunks.add(followingUserIds.skip(start).take(30).toList());
      }
      final pages = await Future.wait(
        creatorChunks.map((creatorIds) async {
          Query<Map<String, dynamic>> query = _firestore
              .collection(_reelsCollection)
              .where('creatorId', whereIn: creatorIds)
              .where('isPublic', isEqualTo: true)
              .orderBy('createdAt', descending: true)
              .limit(limit);
          if (cursor != null) query = query.startAfterDocument(cursor);
          return query.get();
        }),
      );

      final byId = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final page in pages) {
        for (final document in page.docs) {
          byId[document.id] = document;
        }
      }
      final documents = byId.values.toList()
        ..sort((a, b) {
          final aCreated = (a.data()['createdAt'] as Timestamp?)?.toDate();
          final bCreated = (b.data()['createdAt'] as Timestamp?)?.toDate();
          return (bCreated ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
            aCreated ?? DateTime.fromMillisecondsSinceEpoch(0),
          );
        });

      // Populate creator data
      final reels = <ReelModel>[];
      for (final doc in documents.take(limit)) {
        final reel = ReelModel.fromFirestore(doc);
        // Get creator
        final creatorDoc = await _firestore
            .collection('users')
            .doc(reel.creatorId)
            .get();
        if (creatorDoc.exists) {
          reels.add(
            reel.copyWith(creator: ReelCreatorModel.fromFirestore(creatorDoc)),
          );
        } else {
          reels.add(reel);
        }
      }

      // Viewer like/save state is decorative; never fail the feed over it.
      return _applyViewerState(reels).catchError((_) => reels);
    } on FirebaseException {
      // Composite index not deployed — fall back to user's own reels only.
      final userId = currentUserId;
      if (userId == null || userId.isEmpty) return [];
      try {
        final snapshot = await _firestore
            .collection(_reelsCollection)
            .where('creatorId', isEqualTo: userId)
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .get();
        return snapshot.docs.map((d) => ReelModel.fromFirestore(d)).toList();
      } catch (_) {
        return [];
      }
    }
  }

  /// Get trending reels (newest public reels, sorted by createdAt desc)
  ///
  /// Uses a 2-field composite index (isPublic ASC, createdAt DESC) to avoid
  /// the brittle 5-field index that is often missing, causing "no reels" bugs.
  Future<List<ReelModel>> getTrendingReels({
    int limit = 20,
    DocumentSnapshot? lastDocument,
    String? lastReelId,
  }) async {
    try {
      final cursor = lastDocument ?? await _resolveCursor(lastReelId);
      Query<Map<String, dynamic>> query = _firestore
          .collection(_reelsCollection)
          .where('isPublic', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (cursor != null) {
        query = query.startAfterDocument(cursor);
      }

      final snapshot = await query.get();

      final reels = <ReelModel>[];
      for (final doc in snapshot.docs) {
        final reel = ReelModel.fromFirestore(doc);
        final creatorDoc = await _firestore
            .collection('users')
            .doc(reel.creatorId)
            .get();
        if (creatorDoc.exists) {
          reels.add(
            reel.copyWith(creator: ReelCreatorModel.fromFirestore(creatorDoc)),
          );
        } else {
          reels.add(reel);
        }
      }

      return _applyViewerState(reels).catchError((_) => reels);
    } catch (e) {
      // Keep the public-feed failure visible; silently replacing it with the
      // current user's reels makes uploads from everyone else disappear.
      throw Exception('Failed to get public reels: $e');
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _resolveCursor(
    String? reelId,
  ) async {
    if (reelId == null || reelId.isEmpty) return null;
    final snapshot = await _firestore
        .collection(_reelsCollection)
        .doc(reelId)
        .get();
    return snapshot.exists ? snapshot : null;
  }

  Future<List<ReelModel>> _applyViewerState(List<ReelModel> reels) async {
    final userId = currentUserId;
    if (userId == null || userId.isEmpty || reels.isEmpty) return reels;
    final reelIds = reels.map((reel) => reel.id).toList();
    final results = await Future.wait([
      _firestore
          .collection(_reelLikesCollection)
          .where('userId', isEqualTo: userId)
          .where('reelId', whereIn: reelIds)
          .get(),
      _firestore
          .collection(_reelSavesCollection)
          .where('userId', isEqualTo: userId)
          .where('reelId', whereIn: reelIds)
          .get(),
    ]);
    final likedIds = results[0].docs
        .map((document) => document.data()['reelId'] as String?)
        .whereType<String>()
        .toSet();
    final savedIds = results[1].docs
        .map((document) => document.data()['reelId'] as String?)
        .whereType<String>()
        .toSet();
    return reels
        .map(
          (reel) => reel.copyWith(
            isLiked: likedIds.contains(reel.id),
            isSaved: savedIds.contains(reel.id),
          ),
        )
        .toList();
  }

  /// Get reels from a specific user
  Future<List<ReelModel>> getUserReels(
    String userId, {
    int limit = 20,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      Query query = _firestore
          .collection(_reelsCollection)
          .where('creatorId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit);
      if (userId != currentUserId) {
        query = query.where('isPublic', isEqualTo: true);
      }

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snapshot = await query.get();

      final reels = snapshot.docs
          .map((doc) => ReelModel.fromFirestore(doc))
          .toList();

      return reels;
    } catch (e) {
      throw Exception('Failed to get user reels: $e');
    }
  }

  /// Get saved reels for current user
  Future<List<ReelModel>> getSavedReels() async {
    try {
      final savesSnapshot = await _firestore
          .collection(_reelSavesCollection)
          .where('userId', isEqualTo: _currentUserId)
          .orderBy('savedAt', descending: true)
          .limit(30)
          .get();

      final reelIds = savesSnapshot.docs
          .map((doc) => doc['reelId'] as String)
          .toList();

      if (reelIds.isEmpty) return [];

      final reels = <ReelModel>[];
      for (final reelId in reelIds) {
        try {
          final doc = await _firestore
              .collection(_reelsCollection)
              .doc(reelId)
              .get();
          if (!doc.exists) continue;
          final reel = ReelModel.fromFirestore(doc);
          final creatorDoc = await _firestore
              .collection('users')
              .doc(reel.creatorId)
              .get();
          if (creatorDoc.exists) {
            reels.add(
              reel.copyWith(
                creator: ReelCreatorModel.fromFirestore(creatorDoc),
              ),
            );
          } else {
            reels.add(reel);
          }
        } on FirebaseException catch (error) {
          if (error.code != 'permission-denied') rethrow;
        }
      }

      // Sort by save order
      final savedReelIds = savesSnapshot.docs
          .map((doc) => doc['reelId'] as String)
          .toList();

      reels.sort(
        (a, b) =>
            savedReelIds.indexOf(a.id).compareTo(savedReelIds.indexOf(b.id)),
      );

      return _applyViewerState(reels);
    } catch (e) {
      throw Exception('Failed to get saved reels: $e');
    }
  }

  /// Update a reel
  Future<void> updateReel(ReelModel reel) async {
    try {
      await _firestore
          .collection(_reelsCollection)
          .doc(reel.id)
          .update(reel.toFirestore());
    } catch (e) {
      throw Exception('Failed to update reel: $e');
    }
  }

  /// Delete a reel
  Future<void> deleteReel(String reelId) async {
    try {
      // Read the reel first (before deletion) to get the creatorId.
      final reelDoc = await _firestore
          .collection(_reelsCollection)
          .doc(reelId)
          .get();

      // Delete reel document
      await _firestore.collection(_reelsCollection).doc(reelId).delete();

      // Delete all related comments
      final commentsSnapshot = await _firestore
          .collection(_reelCommentsCollection)
          .where('reelId', isEqualTo: reelId)
          .get();
      for (final doc in commentsSnapshot.docs) {
        await _firestore
            .collection(_reelCommentsCollection)
            .doc(doc.id)
            .delete();
      }

      // Delete all related likes
      final likesSnapshot = await _firestore
          .collection(_reelLikesCollection)
          .where('reelId', isEqualTo: reelId)
          .get();
      for (final doc in likesSnapshot.docs) {
        await _firestore.collection(_reelLikesCollection).doc(doc.id).delete();
      }

      // Delete all related saves
      final savesSnapshot = await _firestore
          .collection(_reelSavesCollection)
          .where('reelId', isEqualTo: reelId)
          .get();
      for (final doc in savesSnapshot.docs) {
        await _firestore.collection(_reelSavesCollection).doc(doc.id).delete();
      }

      // Delete all related views
      final viewsSnapshot = await _firestore
          .collection(_reelViewsCollection)
          .where('reelId', isEqualTo: reelId)
          .get();
      for (final doc in viewsSnapshot.docs) {
        await _firestore.collection(_reelViewsCollection).doc(doc.id).delete();
      }

      // Update user's reels count
      if (reelDoc.exists) {
        final creatorId = (reelDoc.data() as Map)['creatorId'] as String? ?? '';
        if (creatorId.isNotEmpty) {
          await _firestore.collection('users').doc(creatorId).update({
            'reelsCount': FieldValue.increment(-1),
          });
        }
      }
    } catch (e) {
      throw Exception('Failed to delete reel: $e');
    }
  }

  // ===========================================================================
  // REEL STATS OPERATIONS
  // ===========================================================================

  /// Increment reel view count
  Future<void> incrementViewCount(String reelId) async {
    try {
      // Check if user already viewed today
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      final existingView = await _firestore
          .collection(_reelViewsCollection)
          .where('reelId', isEqualTo: reelId)
          .where('userId', isEqualTo: _currentUserId)
          .where(
            'viewedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
          )
          .where('viewedAt', isLessThan: Timestamp.fromDate(endOfDay))
          .get();

      if (existingView.docs.isEmpty) {
        await _firestore.collection(_reelViewsCollection).add({
          'reelId': reelId,
          'userId': _currentUserId,
          'viewedAt': Timestamp.now(),
        });

        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'views': FieldValue.increment(1),
        });
      }
    } catch (e) {
      // Silently fail - don't block user experience
    }
  }

  /// Like a reel
  Future<bool> likeReel(String reelId) async {
    try {
      // Check if already liked
      final existingLike = await _firestore
          .collection(_reelLikesCollection)
          .where('reelId', isEqualTo: reelId)
          .where('userId', isEqualTo: _currentUserId)
          .get();

      if (existingLike.docs.isNotEmpty) {
        // Unlike
        await _firestore
            .collection(_reelLikesCollection)
            .doc(existingLike.docs.first.id)
            .delete();
        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'likes': FieldValue.increment(-1),
        });
        return false;
      } else {
        // Like
        await _firestore.collection(_reelLikesCollection).add({
          'reelId': reelId,
          'userId': _currentUserId,
          'createdAt': Timestamp.now(),
        });
        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'likes': FieldValue.increment(1),
        });

        // Send notification
        final reelDoc = await _firestore
            .collection(_reelsCollection)
            .doc(reelId)
            .get();
        if (reelDoc.exists) {
          final creatorId = (reelDoc.data() as Map)['creatorId'] as String;
          if (creatorId != _currentUserId) {
            await _firestore.collection('notifications').add({
              'userId': creatorId,
              'fromUserId': _currentUserId,
              'type': 'reel_like',
              'reelId': reelId,
              'isRead': false,
              'createdAt': Timestamp.now(),
            });
          }
        }

        return true;
      }
    } catch (e) {
      throw Exception('Failed to like reel: $e');
    }
  }

  /// Check if current user liked a reel
  Future<bool> isLiked(String reelId) async {
    try {
      final snapshot = await _firestore
          .collection(_reelLikesCollection)
          .where('reelId', isEqualTo: reelId)
          .where('userId', isEqualTo: _currentUserId)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  Future<void> reportReel({
    required String reelId,
    required String reason,
  }) async {
    final reporterId = _requireCurrentUserId();
    final reel = await _firestore
        .collection(_reelsCollection)
        .doc(reelId)
        .get();
    if (!reel.exists) throw StateError('This reel is no longer available.');
    await _firestore.collection('reports').add({
      'contentType': 'reel',
      'reelId': reelId,
      'reporterUid': reporterId,
      'targetUid': reel.data()?['creatorId'] as String? ?? '',
      'reason': reason,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Save a reel (bookmark)
  Future<bool> saveReel(String reelId) async {
    try {
      // Check if already saved
      final existingSave = await _firestore
          .collection(_reelSavesCollection)
          .where('reelId', isEqualTo: reelId)
          .where('userId', isEqualTo: _currentUserId)
          .get();

      if (existingSave.docs.isNotEmpty) {
        // Unsaved
        await _firestore
            .collection(_reelSavesCollection)
            .doc(existingSave.docs.first.id)
            .delete();
        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'saves': FieldValue.increment(-1),
        });
        return false;
      } else {
        // Save
        await _firestore.collection(_reelSavesCollection).add({
          'reelId': reelId,
          'userId': _currentUserId,
          'savedAt': Timestamp.now(),
        });
        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'saves': FieldValue.increment(1),
        });
        return true;
      }
    } catch (e) {
      throw Exception('Failed to save reel: $e');
    }
  }

  /// Check if current user saved a reel
  Future<bool> isSaved(String reelId) async {
    try {
      final snapshot = await _firestore
          .collection(_reelSavesCollection)
          .where('reelId', isEqualTo: reelId)
          .where('userId', isEqualTo: _currentUserId)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  // ===========================================================================
  // REEL COMMENTS OPERATIONS
  // ===========================================================================

  /// Add a comment to a reel
  Future<ReelCommentModel> addComment({
    required String reelId,
    required String text,
    String? parentCommentId,
  }) async {
    try {
      final commentId = _firestore.collection(_reelCommentsCollection).doc().id;
      final comment = ReelCommentModel(
        id: commentId,
        reelId: reelId,
        userId: _currentUserId,
        text: text,
        createdAt: DateTime.now(),
        isReply: parentCommentId != null,
        parentCommentId: parentCommentId,
      );

      await _firestore
          .collection(_reelCommentsCollection)
          .doc(commentId)
          .set(comment.toFirestore());

      // Update reel comment count
      await _firestore.collection(_reelsCollection).doc(reelId).update({
        'comments': FieldValue.increment(1),
      });

      // Send notification
      final reelDoc = await _firestore
          .collection(_reelsCollection)
          .doc(reelId)
          .get();
      if (reelDoc.exists) {
        final creatorId = (reelDoc.data() as Map)['creatorId'] as String;
        if (creatorId != _currentUserId) {
          await _firestore.collection('notifications').add({
            'userId': creatorId,
            'fromUserId': _currentUserId,
            'type': 'reel_comment',
            'reelId': reelId,
            'commentId': commentId,
            'isRead': false,
            'createdAt': Timestamp.now(),
          });
        }
      }

      // If this is a reply, notify the parent comment author
      if (parentCommentId != null) {
        final parentCommentDoc = await _firestore
            .collection(_reelCommentsCollection)
            .doc(parentCommentId)
            .get();
        if (parentCommentDoc.exists) {
          final parentUserId =
              (parentCommentDoc.data() as Map)['userId'] as String;
          if (parentUserId != _currentUserId) {
            await _firestore.collection('notifications').add({
              'userId': parentUserId,
              'fromUserId': _currentUserId,
              'type': 'reel_comment_reply',
              'reelId': reelId,
              'commentId': commentId,
              'parentCommentId': parentCommentId,
              'isRead': false,
              'createdAt': Timestamp.now(),
            });
          }
        }
      }

      return comment;
    } catch (e) {
      throw Exception('Failed to add comment: $e');
    }
  }

  /// Top-level comments for a reel (replies excluded), newest first.
  Future<List<ReelCommentModel>> getComments(String reelId) async {
    final all = await getAllComments(reelId);
    return all.where((c) => !c.isReply).toList();
  }

  /// Every comment and reply for a reel, newest first.
  ///
  /// Deliberately a single `reelId` + `createdAt` query so it only needs the
  /// composite index that already ships with the app; reply grouping is done
  /// client-side.
  Future<List<ReelCommentModel>> getAllComments(String reelId) async {
    try {
      final snapshot = await _firestore
          .collection(_reelCommentsCollection)
          .where('reelId', isEqualTo: reelId)
          .orderBy('createdAt', descending: true)
          .get();
      return snapshot.docs.map(ReelCommentModel.fromFirestore).toList();
    } catch (e) {
      throw Exception('Failed to get comments: $e');
    }
  }

  /// Get replies for a comment (oldest first).
  Future<List<ReelCommentModel>> getReplies(String commentId) async {
    try {
      final snapshot = await _firestore
          .collection(_reelCommentsCollection)
          .where('parentCommentId', isEqualTo: commentId)
          .get();
      final replies = snapshot.docs.map(ReelCommentModel.fromFirestore).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return replies;
    } catch (e) {
      throw Exception('Failed to get replies: $e');
    }
  }

  /// Ids (among [commentIds]) of comments the current user has liked.
  ///
  /// Queries only by `userId` (single-field index) and filters client-side.
  Future<Set<String>> getLikedCommentIds(Iterable<String> commentIds) async {
    final userId = currentUserId;
    final wanted = commentIds.toSet();
    if (userId == null || userId.isEmpty || wanted.isEmpty) return {};
    try {
      final snapshot = await _firestore
          .collection(_reelCommentLikesCollection)
          .where('userId', isEqualTo: userId)
          .get();
      return snapshot.docs
          .map((doc) => doc.data()['commentId'] as String?)
          .whereType<String>()
          .where(wanted.contains)
          .toSet();
    } on FirebaseException catch (error) {
      // A liked comment whose reel is no longer readable fails the whole read;
      // treat as "no likes known" rather than breaking the sheet.
      if (error.code == 'permission-denied') return {};
      rethrow;
    }
  }

  /// Like a comment
  Future<bool> likeComment(String commentId) async {
    try {
      // Check if already liked
      final existingLike = await _firestore
          .collection(_reelCommentLikesCollection)
          .where('commentId', isEqualTo: commentId)
          .where('userId', isEqualTo: _currentUserId)
          .get();

      if (existingLike.docs.isNotEmpty) {
        // Unlike
        await _firestore
            .collection(_reelCommentLikesCollection)
            .doc(existingLike.docs.first.id)
            .delete();
        await _firestore
            .collection(_reelCommentsCollection)
            .doc(commentId)
            .update({'likes': FieldValue.increment(-1)});
        return false;
      } else {
        // Like
        await _firestore.collection(_reelCommentLikesCollection).add({
          'commentId': commentId,
          'userId': _currentUserId,
          'createdAt': Timestamp.now(),
        });
        await _firestore
            .collection(_reelCommentsCollection)
            .doc(commentId)
            .update({'likes': FieldValue.increment(1)});
        return true;
      }
    } catch (e) {
      throw Exception('Failed to like comment: $e');
    }
  }

  /// Delete a comment
  Future<void> deleteComment(String commentId) async {
    try {
      final commentDoc = await _firestore
          .collection(_reelCommentsCollection)
          .doc(commentId)
          .get();

      if (commentDoc.exists) {
        final reelId = (commentDoc.data() as Map)['reelId'] as String;

        await _firestore
            .collection(_reelCommentsCollection)
            .doc(commentId)
            .delete();

        // Update reel comment count
        await _firestore.collection(_reelsCollection).doc(reelId).update({
          'comments': FieldValue.increment(-1),
        });

        // Delete all replies
        final repliesSnapshot = await _firestore
            .collection(_reelCommentsCollection)
            .where('parentCommentId', isEqualTo: commentId)
            .get();
        for (final doc in repliesSnapshot.docs) {
          await _firestore
              .collection(_reelCommentsCollection)
              .doc(doc.id)
              .delete();
          await _firestore.collection(_reelsCollection).doc(reelId).update({
            'comments': FieldValue.increment(-1),
          });
        }
      }
    } catch (e) {
      throw Exception('Failed to delete comment: $e');
    }
  }

  // ===========================================================================
  // REEL SEARCH AND DISCOVERY
  // ===========================================================================

  /// Search reels by hashtag
  Future<List<ReelModel>> searchByHashtag(
    String hashtag, {
    int limit = 20,
  }) async {
    try {
      final snapshot = await _firestore
          .collection(_reelsCollection)
          .where('hashtags', arrayContains: hashtag)
          .where('isPublic', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      final reels = <ReelModel>[];
      for (final doc in snapshot.docs) {
        final reel = ReelModel.fromFirestore(doc);
        final creatorDoc = await _firestore
            .collection('users')
            .doc(reel.creatorId)
            .get();
        if (creatorDoc.exists) {
          reels.add(
            reel.copyWith(creator: ReelCreatorModel.fromFirestore(creatorDoc)),
          );
        } else {
          reels.add(reel);
        }
      }

      return reels;
    } catch (e) {
      throw Exception('Failed to search reels: $e');
    }
  }

  /// Get reels by music
  Future<List<ReelModel>> getReelsByMusic(
    String musicId, {
    int limit = 20,
  }) async {
    try {
      final snapshot = await _firestore
          .collection(_reelsCollection)
          .where('musicId', isEqualTo: musicId)
          .where('isPublic', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      final reels = <ReelModel>[];
      for (final doc in snapshot.docs) {
        final reel = ReelModel.fromFirestore(doc);
        final creatorDoc = await _firestore
            .collection('users')
            .doc(reel.creatorId)
            .get();
        if (creatorDoc.exists) {
          reels.add(
            reel.copyWith(creator: ReelCreatorModel.fromFirestore(creatorDoc)),
          );
        } else {
          reels.add(reel);
        }
      }

      // Viewer like/save state is decorative; never fail the list over it.
      return _applyViewerState(reels).catchError((_) => reels);
    } catch (e) {
      throw Exception('Failed to get reels by music: $e');
    }
  }

  /// All public reels that play [soundId] — a library track id or an
  /// `original_<reelId>` sound id. The reel that owns an original sound is
  /// always included first, followed by reels created with "Use this sound".
  Future<List<ReelModel>> getReelsBySound(String soundId, {int limit = 60}) async {
    final sourceReelId = ReelSound.sourceReelIdOf(soundId);
    if (sourceReelId == null) {
      return getReelsByMusic(soundId, limit: limit);
    }
    final reels = <ReelModel>[];
    try {
      final source = await getReel(sourceReelId);
      if (source != null) reels.add(source);
    } catch (_) {
      // Source may be private/deleted; reused reels can still be listed.
    }
    final reused = await getReelsByMusic(soundId, limit: limit);
    for (final reel in reused) {
      if (reel.id != sourceReelId) reels.add(reel);
    }
    return reels;
  }

  /// Document id for the per-user sound bookmark (direct access, no query,
  /// so it needs no composite index).
  String _soundSaveDocId(String userId, String soundId) => '${userId}_$soundId';

  /// Whether the signed-in user bookmarked [soundId].
  Future<bool> isSoundSaved(String soundId) async {
    final userId = currentUserId;
    if (userId == null || userId.isEmpty || soundId.isEmpty) return false;
    try {
      final doc = await _firestore
          .collection(_reelSoundSavesCollection)
          .doc(_soundSaveDocId(userId, soundId))
          .get();
      return doc.exists;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') return false;
      rethrow;
    }
  }

  /// Toggles the signed-in user's bookmark for [sound]. Returns `true` when
  /// the sound is now saved.
  Future<bool> toggleSaveSound(ReelSound sound) async {
    final userId = _requireCurrentUserId();
    final ref = _firestore
        .collection(_reelSoundSavesCollection)
        .doc(_soundSaveDocId(userId, sound.id));
    final existing = await ref.get();
    if (existing.exists) {
      await ref.delete();
      return false;
    }
    await ref.set({
      'userId': userId,
      'soundId': sound.id,
      'title': sound.title,
      'artist': sound.artist,
      'coverUrl': sound.coverUrl,
      'isOriginal': sound.isOriginal,
      'sourceReelId': sound.sourceReelId,
      'savedAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  /// Get related reels (similar hashtags, music, or from same creator)
  Future<List<ReelModel>> getRelatedReels(
    String reelId, {
    int limit = 10,
  }) async {
    try {
      final reelDoc = await _firestore
          .collection(_reelsCollection)
          .doc(reelId)
          .get();
      if (!reelDoc.exists) return [];

      final reelData = reelDoc.data() as Map;
      final creatorId = reelData['creatorId'] as String;
      final hashtags = List<String>.from(reelData['hashtags'] ?? []);
      final musicId = reelData['musicId'] as String?;

      // Get reels from same creator
      final sameCreatorReels = await getUserReels(creatorId, limit: limit ~/ 3);

      // Get reels with same hashtags
      List<ReelModel> sameHashtagReels = [];
      if (hashtags.isNotEmpty) {
        for (final hashtag in hashtags.take(3)) {
          final reels = await searchByHashtag(hashtag, limit: limit ~/ 3);
          sameHashtagReels.addAll(reels.where((r) => r.id != reelId));
        }
      }

      // Get reels with same music
      List<ReelModel> sameMusicReels = [];
      if (musicId != null) {
        sameMusicReels = await getReelsByMusic(musicId, limit: limit ~/ 3);
        sameMusicReels = sameMusicReels.where((r) => r.id != reelId).toList();
      }

      // Combine and deduplicate
      final allReels = <ReelModel>{
        ...sameCreatorReels.where((r) => r.id != reelId),
        ...sameHashtagReels,
        ...sameMusicReels,
      }.toList();

      // Sort by engagement
      allReels.sort(
        (a, b) => (b.views + b.likes + b.shares).compareTo(
          a.views + a.likes + a.shares,
        ),
      );

      return allReels.take(limit).toList();
    } catch (e) {
      throw Exception('Failed to get related reels: $e');
    }
  }

  /// Increments the share counter for a reel.
  Future<void> incrementShareCount(String reelId) async {
    await _firestore.collection(_reelsCollection).doc(reelId).update({
      'shares': FieldValue.increment(1),
    });
  }
}
