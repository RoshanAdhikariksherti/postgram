import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/discovery/models/user_suggestion_model.dart';
import 'package:postgram/features/discovery/repositories/discovery_ranking.dart';
import 'package:postgram/features/onboarding/models/interest_model.dart';

/// Internal accumulator while building a personalized suggestion set.
class _Candidate {
  _Candidate(this.uid);
  final String uid;
  int mutualCount = 0;
  int interestOverlap = 0;
  String? sharedInterestId;
  int followers = 0;
  UserSuggestionModel? model;
}

/// Discovery Repository — user suggestions and find-people search.
///
/// Follow/unfollow is intentionally NOT implemented here; every follow surface
/// delegates to the canonical `FollowRepository` via `followUserProvider` so the
/// relationship, counters, private-account requests and notifications stay in
/// one place.
class DiscoveryRepository {
  DiscoveryRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _currentUserId => _auth.currentUser?.uid ?? '';

  static const int _friendScanCap = 40;
  static const int _friendFollowingCap = 120;
  static const int _poolCap = 60;

  /// Personalized suggestions for the current user.
  ///
  /// Signals (in priority order): accounts that people the user follows also
  /// follow (second-degree / "N people you follow"), accounts sharing the user's
  /// selected interests, then overall popularity as a fallback. Already
  /// followed, pending-request, blocked and deactivated accounts are excluded.
  Future<List<UserSuggestionModel>> getSuggestedUsers({int limit = 10}) async {
    final uid = _currentUserId;
    try {
      final candidates = <String, _Candidate>{};

      // 1. The viewer's own context: interests, following, requests, blocks.
      Set<String> followingUids = <String>{};
      Set<String> requestedUids = <String>{};
      Set<String> blockedUids = <String>{};
      List<String> myInterests = const [];

      if (uid.isNotEmpty) {
        final meDocFuture =
            _firestore.collection(AppConstants.usersCollection).doc(uid).get();
        final followingFuture = _firestore
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .collection('following')
            .limit(500)
            .get();
        final requestsFuture = _firestore
            .collectionGroup(AppConstants.followRequestsCollection)
            .where('fromUid', isEqualTo: uid)
            .get();
        final blocksFuture = _firestore
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .collection(AppConstants.blocksCollection)
            .get();

        final meDoc = await meDocFuture;
        final followingSnap = await followingFuture;
        final requestsSnap = await requestsFuture;
        final blocksSnap = await blocksFuture;

        final meData = meDoc.data();
        if (meData != null) {
          final raw = meData['interests'];
          if (raw is List) myInterests = raw.map((e) => e.toString()).toList();
        }
        followingUids = followingSnap.docs.map((d) => d.id).toSet();
        requestedUids = requestsSnap.docs
            .map((d) => d.reference.parent.parent?.id ?? '')
            .where((s) => s.isNotEmpty)
            .toSet();
        blockedUids = blocksSnap.docs.map((d) => d.id).toSet();
      }

      bool excluded(String candidateId) =>
          candidateId == uid ||
          followingUids.contains(candidateId) ||
          requestedUids.contains(candidateId) ||
          blockedUids.contains(candidateId);

      // 2. Second-degree: friends-of-friends -> mutualCount.
      final friends = followingUids.take(_friendScanCap).toList();
      if (friends.isNotEmpty) {
        final friendFollowing = await Future.wait(
          friends.map(
            (f) => _firestore
                .collection(AppConstants.usersCollection)
                .doc(f)
                .collection('following')
                .limit(_friendFollowingCap)
                .get(),
          ),
        );
        for (final snap in friendFollowing) {
          for (final doc in snap.docs) {
            final candidateId = doc.id;
            if (excluded(candidateId)) continue;
            (candidates[candidateId] ??= _Candidate(candidateId)).mutualCount++;
          }
        }
      }

      // 3. Interest overlap pool.
      if (myInterests.isNotEmpty) {
        final chunks = <List<String>>[];
        for (var i = 0; i < myInterests.length; i += 10) {
          chunks.add(myInterests.skip(i).take(10).toList());
        }
        final interestSnaps = await Future.wait(
          chunks.map(
            (chunk) => _firestore
                .collection(AppConstants.usersCollection)
                .where('interests', arrayContainsAny: chunk)
                .limit(_poolCap)
                .get(),
          ),
        );
        for (final snap in interestSnaps) {
          for (final doc in snap.docs) {
            final candidateId = doc.id;
            if (excluded(candidateId)) continue;
            final theirInterests = (doc.data()['interests'] is List)
                ? (doc.data()['interests'] as List)
                      .map((e) => e.toString())
                      .toList()
                : const <String>[];
            final shared = theirInterests
                .where(myInterests.contains)
                .toList();
            if (shared.isEmpty) continue;
            final candidate =
                candidates[candidateId] ??= _Candidate(candidateId);
            if (shared.length > candidate.interestOverlap) {
              candidate.interestOverlap = shared.length;
              candidate.sharedInterestId = shared.first;
            }
          }
        }
      }

      // 4. Popularity pool (also the fallback when there is no graph yet).
      final popular = await _firestore
          .collection(AppConstants.usersCollection)
          .orderBy('followersCount', descending: true)
          .limit(_poolCap)
          .get();
      for (final doc in popular.docs) {
        final candidateId = doc.id;
        if (excluded(candidateId)) continue;
        candidates[candidateId] ??= _Candidate(candidateId);
      }

      if (candidates.isEmpty) {
        return _fallbackPopular(uid, followingUids, requestedUids, blockedUids,
            limit: limit);
      }

      // 5. Hydrate candidate docs (chunked documentId queries) and drop invalid.
      final candidateIds = candidates.keys.toList();
      final hydrateChunks = <List<String>>[];
      for (var i = 0; i < candidateIds.length; i += 30) {
        hydrateChunks.add(candidateIds.skip(i).take(30).toList());
      }
      final hydrateSnaps = await Future.wait(
        hydrateChunks.map(
          (chunk) => _firestore
              .collection(AppConstants.usersCollection)
              .where(FieldPath.documentId, whereIn: chunk)
              .get(),
        ),
      );
      for (final snap in hydrateSnaps) {
        for (final doc in snap.docs) {
          final data = doc.data();
          if (data['isDeactivated'] == true) continue;
          final username = (data['username'] ?? '').toString();
          if (username.isEmpty) continue;
          final candidate = candidates[doc.id];
          if (candidate == null) continue;
          candidate.followers = _asInt(data['followersCount']);
          candidate.model = UserSuggestionModel.fromMap({...data, 'id': doc.id});
        }
      }

      // 6-7. Exclude + rank + reason via the shared, unit-tested pure function.
      final excludeUids = <String>{
        if (uid.isNotEmpty) uid,
        ...followingUids,
        ...requestedUids,
        ...blockedUids,
      };
      final fed = candidates.values
          .where((c) => c.model != null)
          .map(
            (c) => SuggestionCandidate(
              uid: c.uid,
              model: c.model!,
              mutualCount: c.mutualCount,
              interestOverlap: c.interestOverlap,
              sharedInterestId: c.sharedInterestId,
              followers: c.followers,
            ),
          )
          .toList();
      return rankSuggestions(
        candidates: fed,
        excludeUids: excludeUids,
        limit: limit,
        interestName: _interestName,
      );
    } catch (_) {
      return [];
    }
  }

  /// Used when the graph signals yield nothing (brand-new account / cold start):
  /// a plain popularity list, still excluding self/followed/requested/blocked.
  Future<List<UserSuggestionModel>> _fallbackPopular(
    String uid,
    Set<String> followingUids,
    Set<String> requestedUids,
    Set<String> blockedUids, {
    required int limit,
  }) async {
    final fetch = await _firestore
        .collection(AppConstants.usersCollection)
        .orderBy('followersCount', descending: true)
        .limit(limit + followingUids.length + 5)
        .get();
    final out = <UserSuggestionModel>[];
    for (final doc in fetch.docs) {
      if (out.length >= limit) break;
      if (doc.id == uid ||
          followingUids.contains(doc.id) ||
          requestedUids.contains(doc.id) ||
          blockedUids.contains(doc.id)) {
        continue;
      }
      final data = doc.data();
      if (data['isDeactivated'] == true) continue;
      if ((data['username'] ?? '').toString().isEmpty) continue;
      out.add(
        UserSuggestionModel.fromMap({...data, 'id': doc.id}).copyWith(
          reason: SuggestionReason.popular,
        ),
      );
    }
    return out;
  }

  /// Search users by username prefix (server-side, bounded) with a name
  /// fallback so display-name queries still return results.
  Future<List<UserSuggestionModel>> searchUsers(String query) async {
    final uid = _currentUserId;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    try {
      final prefix = await _firestore
          .collection(AppConstants.usersCollection)
          .where('username', isGreaterThanOrEqualTo: q)
          .where('username', isLessThan: '$q\uFFFF')
          .limit(30)
          .get();

      final seen = <String>{
        for (final doc in prefix.docs) doc.id,
      };
      final out = <UserSuggestionModel>[];
      for (final doc in prefix.docs) {
        if (doc.id == uid) continue;
        final data = doc.data();
        if (data['isDeactivated'] == true) continue;
        out.add(UserSuggestionModel.fromMap({...data, 'id': doc.id}));
      }

      // Name fallback (only when the username prefix returned little). Bounded
      // by a capped scan so it never downloads the whole collection.
      if (out.length < 8) {
        final byName = await _firestore
            .collection(AppConstants.usersCollection)
            .limit(400)
            .get();
        for (final doc in byName.docs) {
          if (out.length >= 20) break;
          if (doc.id == uid || seen.contains(doc.id)) continue;
          final data = doc.data();
          if (data['isDeactivated'] == true) continue;
          final name = (data['displayName'] ?? data['name'] ?? '')
              .toString()
              .toLowerCase();
          if (name.contains(q)) {
            seen.add(doc.id);
            out.add(UserSuggestionModel.fromMap({...data, 'id': doc.id}));
          }
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  /// One cursor-paginated page of the Popular Accounts feed for a category.
  ///
  /// Each category uses a single-field ordering (or an equality + documentId
  /// ordering) so it stays index-safe without a composite index:
  /// - All -> followersCount desc
  /// - New -> createdAt desc
  /// - Verified -> isVerified == true, ordered by document id
  /// - Creators -> postsCount desc
  ///
  /// [after] is the previous page's cursor snapshot; [excludeUids] (self,
  /// already-followed, pending requests) are filtered out in memory.
  Future<PopularAccountsPage> getPopularAccountsPage({
    required String category,
    required int limit,
    DocumentSnapshot? after,
    Set<String> excludeUids = const {},
  }) async {
    try {
      final col = _firestore.collection(AppConstants.usersCollection);
      Query<Map<String, dynamic>> query;
      switch (category) {
        case 'Verified':
          query = col
              .where('isVerified', isEqualTo: true)
              .orderBy(FieldPath.documentId);
        case 'New':
          query = col.orderBy('createdAt', descending: true);
        case 'Creators':
          query = col.orderBy('postsCount', descending: true);
        case 'All':
        default:
          query = col.orderBy('followersCount', descending: true);
      }
      if (after != null) {
        query = query.startAfterDocument(after);
      }
      final snapshot = await query.limit(limit + 1).get();

      var docs = snapshot.docs;
      final hasMore = docs.length > limit;
      if (hasMore) docs = docs.sublist(0, limit);

      final users = <UserSuggestionModel>[];
      for (final doc in docs) {
        if (excludeUids.contains(doc.id)) continue;
        final data = doc.data();
        if (data['isDeactivated'] == true) continue;
        if ((data['username'] ?? '').toString().isEmpty) continue;
        users.add(
          UserSuggestionModel.fromMap({...data, 'id': doc.id}).copyWith(
            reason: SuggestionReason.popular,
          ),
        );
      }

      return PopularAccountsPage(
        users: users,
        cursor: docs.isNotEmpty ? docs.last : null,
        hasMore: hasMore,
      );
    } catch (_) {
      return PopularAccountsPage(users: const [], cursor: null, hasMore: false);
    }
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  String? _interestName(String id) {
    for (final topic in InterestTopic.defaultTopics) {
      if (topic.id == id) return topic.name;
    }
    return null;
  }
}

/// A single page of the cursor-paginated Popular Accounts feed.
class PopularAccountsPage {
  const PopularAccountsPage({
    required this.users,
    required this.cursor,
    required this.hasMore,
  });

  final List<UserSuggestionModel> users;

  /// The last document snapshot on this page, used as the next `startAfter`
  /// cursor. Null when the page is empty.
  final DocumentSnapshot? cursor;

  final bool hasMore;
}
