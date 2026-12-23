import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/features/creator/repositories/creator_stats_ledger.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/features/reels/models/reel_model.dart';
import 'package:postgram/features/reels/models/reel_sound_model.dart';
import 'package:postgram/shared/models/notification_model.dart';

/// A saved reel paired with the moment it was bookmarked. Used by the unified
/// bookmarks system so reels and posts can be merged and sorted together.
class SavedReel {
  const SavedReel({required this.reel, required this.savedAt});

  final ReelModel reel;
  final DateTime savedAt;
}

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

  final NotificationRepository _notifications =
      NotificationRepository(FirebaseFirestore.instance);

  Map<String, dynamic>? _actorCache;

  /// Current user's profile fields for notification rendering, fetched once.
  Future<Map<String, dynamic>> _actorInfo() async {
    final cached = _actorCache;
    if (cached != null) return cached;
    final uid = _currentUserId;
    if (uid.isEmpty) return <String, dynamic>{};
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return _actorCache = doc.data() ?? <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Writes a schema-correct notification doc (targetUid/actorUid/…) so it
  /// renders in the unified notifications stream and supports markAllRead.
  Future<void> _notify({
    required String targetUid,
    required NotificationType type,
    required String previewText,
    required String reelId,
  }) async {
    final uid = _currentUserId;
    if (uid.isEmpty || targetUid.isEmpty || targetUid == uid) return;
    final actor = await _actorInfo();
    await _notifications.createNotification(
      NotificationModel(
        id: '',
        targetUid: targetUid,
        actorUid: uid,
        actorUsername: (actor['username'] as String?) ?? '',
        actorDisplayName: (actor['displayName'] as String?) ?? 'Someone',
        actorPhotoUrl: actor['photoUrl'] as String?,
        type: type,
        postId: reelId,
        targetPath: '/reels/$reelId',
        previewText: previewText,
        createdAt: DateTime.now(),
      ),
    );
  }

  /// Notifies a creator's followers that a new reel was published.
  Future<void> _notifyFollowersNewReel(String userId, String reelId) async {
    try {
      final followers = await _firestore
          .collection('users')
          .doc(userId)
          .collection('followers')
          .limit(200)
          .get();
      final actor = await _actorInfo();
      await _notifications.createNotifications(
        followers.docs
            .map((doc) => doc.id)
            .where((followerUid) => followerUid.isNotEmpty)
            .map(
              (followerUid) => NotificationModel(
                id: '',
                targetUid: followerUid,
                actorUid: userId,
                actorUsername: (actor['username'] as String?) ?? '',
                actorDisplayName:
                    (actor['displayName'] as String?) ?? 'Someone',
                actorPhotoUrl: actor['photoUrl'] as String?,
                type: NotificationType.system,
                postId: reelId,
                targetPath: '/reels/$reelId',
                previewText: 'shared a new reel',
                createdAt: DateTime.now(),
              ),
            ),
      );
    } catch (_) {
      // Notification fan-out is best-effort.
    }
  }

  /// Records seconds the viewer spent on [reelId] by [creatorId].
  ///
  /// Increments the reel's aggregate watch seconds and upserts a per-user
  /// engagement doc used by the personalized For You ranking.
  Future<void> recordWatchTime(
    String reelId,
    String creatorId,
    Duration watched,
  ) async {
    final seconds = watched.inSeconds;
    if (seconds <= 0) return;
    try {
      final userId = _currentUserId;
      await _firestore.collection(_reelsCollection).doc(reelId).update({
        'watchSeconds': FieldValue.increment(seconds),
      });
      if (userId.isEmpty || creatorId.isEmpty) return;
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .doc(reelId)
          .set({
            'reelId': reelId,
            'creatorId': creatorId,
            'watchSeconds': FieldValue.increment(seconds),
            'updatedAt': Timestamp.now(),
          }, SetOptions(merge: true));
    } catch (_) {
      // Watch-time tracking must never break playback.
    }
  }

  /// Creators the user recently engaged with (watched/liked their reels).
  Future<Set<String>> getEngagedCreatorIds({int limit = 40}) async {
    try {
      final userId = _currentUserId;
      if (userId.isEmpty) return const <String>{};
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .orderBy('updatedAt', descending: true)
          .limit(limit)
          .get();
      return snapshot.docs
          .map((doc) => doc.data()['creatorId'] as String?)
          .whereType<String>()
          .where((id) => id.trim().isNotEmpty)
          .toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  /// Creator uids the viewer follows (For You relationship signal, spec §2).
  Future<Set<String>> getFollowedCreatorIds({int limit = 400}) async {
    try {
      final userId = _currentUserId;
      if (userId.isEmpty) return const <String>{};
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('following')
          .limit(limit)
          .get();
      return snapshot.docs
          .map((doc) => doc.id)
          .where((id) => id.trim().isNotEmpty)
          .toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  /// Lower-cased interest hashtags/topics the viewer selected (onboarding
  /// `users/{uid}.interests`) or engaged with (`feed_preferences/{uid}`), used
  /// for the interest-matching signal. Fetched once; never blocks the feed.
  Future<Set<String>> getInterestHashtags() async {
    final userId = _currentUserId;
    if (userId.isEmpty) return const <String>{};
    final tags = <String>{};
    try {
      final results = await Future.wait([
        _firestore.collection('users').doc(userId).get(),
        _firestore.collection('feed_preferences').doc(userId).get(),
      ]);
      final userData = results[0].data();
      final rawInterests = userData?['interests'];
      if (rawInterests is List) {
        for (final i in rawInterests) {
          final norm = i?.toString().trim().toLowerCase().replaceAll('#', '');
          if (norm != null && norm.isNotEmpty) tags.add(norm);
        }
      }
      final prefsData = results[1].data();
      final topics = prefsData?['selectedTopics'];
      if (topics is List) {
        for (final t in topics) {
          String? name;
          if (t is Map) {
            name = t['name']?.toString();
          } else {
            name = t?.toString();
          }
          final norm = name?.trim().toLowerCase().replaceAll('#', '');
          if (norm != null && norm.isNotEmpty) tags.add(norm);
        }
      }
    } catch (_) {
      // Interest signals are optional; absence must not break the feed.
    }
    return tags;
  }

  /// Records an intentional replay (distinct from an auto-loop). Increments the
  /// reel's aggregate `replays` counter and the per-user engagement doc, which
  /// feeds the For You replay signal (spec §4, §3).
  Future<void> recordReplay(String reelId, String creatorId) async {
    try {
      final userId = _currentUserId;
      await _firestore.collection(_reelsCollection).doc(reelId).update({
        'replays': FieldValue.increment(1),
      });
      if (userId.isEmpty || creatorId.isEmpty) return;
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .doc(reelId)
          .set({
            'reelId': reelId,
            'creatorId': creatorId,
            'replays': FieldValue.increment(1),
            'updatedAt': Timestamp.now(),
          }, SetOptions(merge: true));
    } catch (_) {
      // Replay tracking must never break playback.
    }
  }

  /// Marks a reel the viewer skipped almost immediately, so the ranker can
  /// demote it (spec §3 skip behaviour, §6 negative feedback).
  Future<void> recordSkip(String reelId, String creatorId) async {
    final userId = _currentUserId;
    if (userId.isEmpty || reelId.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .doc(reelId)
          .set({
            'reelId': reelId,
            'creatorId': creatorId,
            'skipped': true,
            'updatedAt': Timestamp.now(),
          }, SetOptions(merge: true));
    } catch (_) {
      // Skip tracking is best-effort.
    }
  }

  /// Persists an explicit "Not interested" so the exclusion survives refreshes
  /// and devices (spec §4 reel_not_interested, §6). Stores the reel's creator +
  /// hashtags so similar content is demoted too.
  Future<void> markNotInterested(
    String reelId,
    String creatorId,
    List<String> hashtags,
  ) async {
    final userId = _currentUserId;
    if (userId.isEmpty || reelId.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .doc(reelId)
          .set({
            'reelId': reelId,
            'creatorId': creatorId,
            'hashtags': hashtags,
            'notInterested': true,
            'updatedAt': Timestamp.now(),
          }, SetOptions(merge: true));
    } catch (_) {
      // Negative feedback is best-effort; the session-level exclusion still
      // applies via the feed notifier.
    }
  }

  /// Per-user behavioural signals for the For You ranker: intentional replays,
  /// skipped reels, and not-interested reels/creators/hashtags. Reads the
  /// owner-only `users/{uid}/reel_engagements` subcollection (rules-gated).
  Future<ReelEngagementSignals> getReelEngagementSignals({
    int limit = 80,
  }) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return const ReelEngagementSignals();
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('reel_engagements')
          .orderBy('updatedAt', descending: true)
          .limit(limit)
          .get();
      final replays = <String, int>{};
      final skipped = <String>{};
      final notInterestedReels = <String>{};
      final notInterestedCreators = <String>{};
      final notInterestedHashtags = <String>{};
      for (final doc in snapshot.docs) {
        final d = doc.data();
        final reelId = (d['reelId'] as String?) ?? doc.id;
        final creatorId = (d['creatorId'] as String?) ?? '';
        if (d['replays'] is num && (d['replays'] as num) > 0) {
          replays[reelId] = (d['replays'] as num).toInt();
        }
        if (d['skipped'] == true) skipped.add(reelId);
        if (d['notInterested'] == true) {
          notInterestedReels.add(reelId);
          if (creatorId.isNotEmpty) notInterestedCreators.add(creatorId);
          final tags = d['hashtags'];
          if (tags is List) {
            for (final t in tags) {
              final norm = t?.toString().trim().toLowerCase().replaceAll('#', '');
              if (norm != null && norm.isNotEmpty) {
                notInterestedHashtags.add(norm);
              }
            }
          }
        }
      }
      return ReelEngagementSignals(
        replaysByReel: replays,
        skippedReelIds: skipped,
        notInterestedReelIds: notInterestedReels,
        notInterestedCreators: notInterestedCreators,
        notInterestedHashtags: notInterestedHashtags,
      );
    } catch (_) {
      return const ReelEngagementSignals();
    }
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
    String? duetOfReelId,
    String? replyToCommentId,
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
        duetOfReelId: duetOfReelId,
        replyToCommentId: replyToCommentId,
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

      // Tell followers about the new reel (best-effort, never blocks upload).
      if (isPublic && privacySetting == 'public') {
        await _notifyFollowersNewReel(userId, id);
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
        // Creator hydration and viewer like/save state are independent —
        // resolve them in parallel instead of two serial round-trips.
        final hydratedTask = _hydrateCreators([reel]);
        final setsTask = _viewerStateSets([reel]);
        final hydrated = await hydratedTask;
        final sets = await setsTask;
        return _applyViewerSets(hydrated, sets).first;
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

      // Populate creator data + viewer state in ONE parallel batch (both only
      // depend on the raw reel docs, not on each other).
      final reels = documents.take(limit).map(ReelModel.fromFirestore).toList();
      final hydratedTask = _hydrateCreators(reels);
      final setsTask = _viewerStateSets(reels).catchError(
        (_) => const (<String>{}, <String>{}),
      );
      return _applyViewerSets(await hydratedTask, await setsTask);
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
      final reels = snapshot.docs
          .map((doc) => ReelModel.fromFirestore(doc))
          .toList();

      // Creator hydration and viewer state resolved in parallel.
      final hydratedTask = _hydrateCreators(reels);
      final setsTask = _viewerStateSets(reels).catchError(
        (_) => const (<String>{}, <String>{}),
      );
      return _applyViewerSets(await hydratedTask, await setsTask);
    } catch (e) {
      // Keep the public-feed failure visible; silently replacing it with the
      // current user's reels makes uploads from everyone else disappear.
      throw Exception('Failed to get public reels: $e');
    }
  }

  /// Fetches creator docs for [reels] in ONE parallel batch instead of one
  /// sequential await per reel. This is the reels tab's main latency source:
  /// 10 reels used to mean 10 serial Firestore round-trips.
  Future<List<ReelModel>> _hydrateCreators(List<ReelModel> reels) async {
    if (reels.isEmpty) return reels;
    final creatorIds = reels
        .map((reel) => reel.creatorId)
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .toList();
    if (creatorIds.isEmpty) return reels;
    final creatorDocs = await Future.wait(
      creatorIds.map(_getCreatorDoc),
    );
    final creators = <String, ReelCreatorModel>{};
    for (final doc in creatorDocs) {
      if (doc != null && doc.exists) {
        creators[doc.id] = ReelCreatorModel.fromFirestore(doc);
      }
    }
    return [
      for (final reel in reels)
        creators.containsKey(reel.creatorId)
            ? reel.copyWith(creator: creators[reel.creatorId])
            : reel,
    ];
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _getCreatorDoc(String id) {
    return _firestore
        .collection('users')
        .doc(id)
        .get()
        .then(
          (doc) => doc.exists ? doc : null,
          onError: (_) => null,
        );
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

  /// Viewer like/save ids for [reels] (batched, user-scoped queries).
  Future<(Set<String> likedIds, Set<String> savedIds)> _viewerStateSets(
    List<ReelModel> reels,
  ) async {
    final userId = currentUserId;
    if (userId == null || userId.isEmpty || reels.isEmpty) {
      return const (<String>{}, <String>{});
    }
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
    return (likedIds, savedIds);
  }

  /// Copies the resolved like/save ids onto [reels].
  List<ReelModel> _applyViewerSets(
    List<ReelModel> reels,
    (Set<String> likedIds, Set<String> savedIds) sets,
  ) {
    return reels
        .map(
          (reel) => reel.copyWith(
            isLiked: sets.$1.contains(reel.id),
            isSaved: sets.$2.contains(reel.id),
          ),
        )
        .toList();
  }

  Future<List<ReelModel>> _applyViewerState(List<ReelModel> reels) async {
    return _applyViewerSets(reels, await _viewerStateSets(reels));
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

  /// One page of a user's reels, newest first, for cursor pagination. Uses the
  /// same query shape (and therefore the same composite index) as
  /// [getUserReels]. Returns the page, the cursor (last doc) and hasMore.
  Future<ReelsPage> getReelsPage(
    String userId, {
    int pageSize = 30,
    DocumentSnapshot<Map<String, dynamic>>? before,
  }) async {
    if (userId.isEmpty) {
      return const ReelsPage(
        reels: <ReelModel>[],
        cursor: null,
        hasMore: false,
      );
    }
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection(_reelsCollection)
          .where('creatorId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(pageSize + 1);
      if (userId != currentUserId) {
        query = query.where('isPublic', isEqualTo: true);
      }
      if (before != null) query = query.startAfterDocument(before);
      final snapshot = await query.get();
      final hasMore = snapshot.docs.length > pageSize;
      final docs = hasMore ? snapshot.docs.sublist(0, pageSize) : snapshot.docs;
      return ReelsPage(
        reels: docs.map((doc) => ReelModel.fromFirestore(doc)).toList(),
        cursor: docs.isEmpty ? null : docs.last,
        hasMore: hasMore,
      );
    } catch (e) {
      throw Exception('Failed to get user reels: $e');
    }
  }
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

      final fetched = await Future.wait(
        reelIds.map(_getReelDocIfReadable),
      );
      final readable = fetched.whereType<DocumentSnapshot>().toList();

      // Sort by save order
      final savedReelIds = savesSnapshot.docs
          .map((doc) => doc['reelId'] as String)
          .toList();

      final reels = await _hydrateCreators(
        readable.map(ReelModel.fromFirestore).toList(),
      );
      reels.sort(
        (a, b) =>
            savedReelIds.indexOf(a.id).compareTo(savedReelIds.indexOf(b.id)),
      );

      return _applyViewerState(reels);
    } catch (e) {
      throw Exception('Failed to get saved reels: $e');
    }
  }

  /// Live stream of the signed-in user's saved reels, newest save first, each
  /// paired with its `savedAt`.
  ///
  /// Backed by `reel_saves` using the same query shape as [getSavedReels] (and
  /// therefore the same composite index), so saving or un-saving a reel updates
  /// the bookmarks screen immediately without a manual refresh.
  Stream<List<SavedReel>> streamSavedReels({int limit = 200}) {
    final uid = _currentUserId;
    if (uid.isEmpty) return Stream.value(const <SavedReel>[]);
    return _firestore
        .collection(_reelSavesCollection)
        .where('userId', isEqualTo: uid)
        .orderBy('savedAt', descending: true)
        .limit(limit)
        .snapshots()
        .asyncMap((snapshot) async {
          final ids = <String>[];
          final savedAtById = <String, DateTime>{};
          for (final doc in snapshot.docs) {
            final reelId = doc['reelId'] as String?;
            if (reelId == null || reelId.isEmpty) continue;
            if (savedAtById.containsKey(reelId)) continue;
            ids.add(reelId);
            final raw = doc['savedAt'];
            savedAtById[reelId] = raw is Timestamp
                ? raw.toDate()
                : (raw is DateTime ? raw : DateTime.now());
          }
          if (ids.isEmpty) return const <SavedReel>[];

          final fetched = await Future.wait(ids.map(_getReelDocIfReadable));
          final readable = fetched.whereType<DocumentSnapshot>().toList();
          final reels = await _hydrateCreators(
            readable.map(ReelModel.fromFirestore).toList(),
          );
          // Every reel in this stream is saved by definition.
          final hydrated = _applyViewerSets(reels, (<String>{}, ids.toSet()));
          hydrated.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
          return [
            for (final reel in hydrated)
              SavedReel(reel: reel, savedAt: savedAtById[reel.id] ?? DateTime.now()),
          ];
        });
  }

  /// Live set of reel ids the signed-in user has saved (bookmarked). This is the
  /// shared source of truth that keeps the reels feed save button in sync with
  /// the bookmark system and across devices. Firestore snapshots emit local
  /// pending writes immediately, so the button also reflects a tap without
  /// waiting for the server round-trip.
  Stream<Set<String>> streamSavedReelIds() {
    final uid = _currentUserId;
    if (uid.isEmpty) return Stream.value(const <String>{});
    return _firestore
        .collection(_reelSavesCollection)
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc['reelId'] as String?)
              .whereType<String>()
              .toSet(),
        );
  }

  /// One saved-reel doc read that swallows permission-denied (a reel the user
  /// can no longer read must not break the whole saved list).
  Future<DocumentSnapshot<Map<String, dynamic>>?> _getReelDocIfReadable(
    String reelId,
  ) {
    return _firestore
        .collection(_reelsCollection)
        .doc(reelId)
        .get()
        .then(
          (doc) => doc.exists ? doc : null,
          onError: (Object error) {
            if (error is FirebaseException && error.code == 'permission-denied') {
              return null;
            }
            throw error;
          },
        );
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
        final reelData = reelDoc.data() as Map;
        final creatorId = reelData['creatorId'] as String? ?? '';
        if (creatorId.isNotEmpty) {
          await _firestore.collection('users').doc(creatorId).update({
            'reelsCount': FieldValue.increment(-1),
          });
          // Archive this reel's counters to the lifetime ledger so its
          // views/likes/comments/shares survive deletion in Creator Studio.
          await CreatorStatsLedger.ref(
            _firestore,
            creatorId,
          ).set(
            CreatorStatsLedger.reelIncrements(
              Map<String, dynamic>.from(reelData),
            ),
            SetOptions(merge: true),
          );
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
          await _notify(
            targetUid: creatorId,
            type: NotificationType.like,
            previewText: 'liked your reel',
            reelId: reelId,
          );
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

  /// Links [commentId] to the newly posted [reelId] so the comment renders a
  /// "video reply" chip that opens the reply reel.
  Future<void> attachVideoReplyToComment(
    String commentId,
    String reelId,
  ) async {
    try {
      await _firestore
          .collection(_reelCommentsCollection)
          .doc(commentId)
          .update({'videoReplyReelId': reelId});
    } catch (_) {
      // The reply reel is already published; linking is best-effort.
    }
  }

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
        await _notify(
          targetUid: creatorId,
          type: NotificationType.comment,
          previewText: 'commented on your reel',
          reelId: reelId,
        );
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
          await _notify(
            targetUid: parentUserId,
            type: NotificationType.comment,
            previewText: 'replied to your comment',
            reelId: reelId,
          );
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

      return _hydrateCreators(
        snapshot.docs.map(ReelModel.fromFirestore).toList(),
      );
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

      final reels = await _hydrateCreators(
        snapshot.docs.map(ReelModel.fromFirestore).toList(),
      );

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

/// One page of paginated user reels (see [ReelRepository.getReelsPage]).
class ReelsPage {
  const ReelsPage({
    required this.reels,
    required this.cursor,
    required this.hasMore,
  });

  final List<ReelModel> reels;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}

/// Per-user reel behavioural signals consumed by [ReelRankContext] (spec §4, §6).
class ReelEngagementSignals {
  const ReelEngagementSignals({
    this.replaysByReel = const <String, int>{},
    this.skippedReelIds = const <String>{},
    this.notInterestedReelIds = const <String>{},
    this.notInterestedCreators = const <String>{},
    this.notInterestedHashtags = const <String>{},
  });

  final Map<String, int> replaysByReel;
  final Set<String> skippedReelIds;
  final Set<String> notInterestedReelIds;
  final Set<String> notInterestedCreators;
  final Set<String> notInterestedHashtags;
}
