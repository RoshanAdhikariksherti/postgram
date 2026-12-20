import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/followers/models/following_model.dart';
import 'package:postgram/features/notifications/repositories/notification_repository.dart';
import 'package:postgram/shared/models/notification_model.dart';
import 'package:postgram/shared/models/user_profile.dart';

final followRepositoryProvider = Provider<FollowRepository>((ref) {
  return FollowRepository(FirebaseFirestore.instance);
});

final profileFollowersProvider = StreamProvider.autoDispose
    .family<List<UserProfile>, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).streamFollowers(uid);
    });

/// Live count of pending follow requests for a private account.
/// Used for the profile drawer badge so requests are discoverable.
final followRequestsCountProvider =
    StreamProvider.autoDispose.family<int, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).followRequestsCountStream(uid);
    });

/// Live profiles the user follows (sorted), for the Following tab.
final profileFollowingProvider = StreamProvider.autoDispose
    .family<List<UserProfile>, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).streamFollowing(uid);
    });

/// Live follower count for a profile, from the actual `followers` subcollection
/// size (source of truth), so the Profile stats row can never drift from the
/// denormalized `followersCount` field.
final profileFollowersCountProvider =
    StreamProvider.autoDispose.family<int, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).streamFollowersCount(uid);
    });

/// Live following count for a profile, from the actual `following` subcollection
/// size.
final profileFollowingCountProvider =
    StreamProvider.autoDispose.family<int, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).streamFollowingCount(uid);
    });

/// Live follow requests for a private account, hydrated with real `requestedAt`
/// and mutual-follower counts, so the requests screen updates in real time.
final followRequestsStreamProvider = StreamProvider.autoDispose
    .family<List<UserProfile>, String>((ref, uid) {
      return ref.watch(followRepositoryProvider).streamFollowRequests(uid);
    });

class FollowingPage {
  const FollowingPage({
    required this.users,
    required this.followedAt,
    required this.cursorUid,
    required this.hasMore,
  });

  final List<UserProfile> users;
  final Map<String, DateTime> followedAt;
  final String? cursorUid;
  final bool hasMore;
}

class FollowRepository {
  final FirebaseFirestore _firestore;

  FollowRepository(this._firestore);

  // 1. Follow User or Send Follow Request (Private Account)
  Future<void> followUser({
    required String currentUid,
    required String targetUid,
    required bool isTargetPrivate,
  }) async {
    final followingRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('following')
        .doc(targetUid);

    // Prevent duplicate follow relationship
    final existing = await followingRef.get();
    if (existing.exists) return;

    if (isTargetPrivate) {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(targetUid)
          .collection(AppConstants.followRequestsCollection)
          .doc(currentUid)
          .set({
            'fromUid': currentUid,
            'createdAt': DateTime.now().toIso8601String(),
          });
    } else {
      final batch = _firestore.batch();
      final followerRef = _firestore
          .collection(AppConstants.usersCollection)
          .doc(targetUid)
          .collection('followers')
          .doc(currentUid);

      final currentUserRef = _firestore
          .collection(AppConstants.usersCollection)
          .doc(currentUid);
      final targetUserRef = _firestore
          .collection(AppConstants.usersCollection)
          .doc(targetUid);

      batch.set(followingRef, {
        'uid': targetUid,
        'followedAt': DateTime.now().toIso8601String(),
      });
      batch.set(followerRef, {
        'uid': currentUid,
        'followedAt': DateTime.now().toIso8601String(),
      });
      batch.update(currentUserRef, {'followingCount': FieldValue.increment(1)});
      batch.update(targetUserRef, {'followersCount': FieldValue.increment(1)});

      await batch.commit();

      // Notify the followed user (event write, never blocks the follow).
      try {
        final actorDoc = await currentUserRef.get();
        final actorData = actorDoc.data() ?? {};
        await NotificationRepository(_firestore).createNotification(
          NotificationModel(
            id: '',
            targetUid: targetUid,
            actorUid: currentUid,
            actorUsername: (actorData['username'] as String?) ?? '',
            actorDisplayName:
                (actorData['displayName'] as String?) ?? 'Someone',
            actorPhotoUrl: actorData['photoUrl'] as String?,
            type: NotificationType.follow,
            previewText: 'started following you',
            createdAt: DateTime.now(),
          ),
        );
      } catch (_) {}
    }
  }

  // 2. Unfollow User
  Future<void> unfollowUser({
    required String currentUid,
    required String targetUid,
  }) async {
    final batch = _firestore.batch();

    final followingRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('following')
        .doc(targetUid);

    final followerRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(targetUid)
        .collection('followers')
        .doc(currentUid);

    final currentUserRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid);
    final targetUserRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(targetUid);

    batch.delete(followingRef);
    batch.delete(followerRef);
    batch.update(currentUserRef, {'followingCount': FieldValue.increment(-1)});
    batch.update(targetUserRef, {'followersCount': FieldValue.increment(-1)});

    await batch.commit();
  }

  // 3. Approve Follow Request
  Stream<bool> isFollowRequestedStream(String currentUid, String targetUid) {
    if (currentUid.isEmpty || targetUid.isEmpty) {
      return Stream<bool>.value(false);
    }
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(targetUid)
        .collection(AppConstants.followRequestsCollection)
        .doc(currentUid)
        .snapshots()
        .map((snapshot) => snapshot.exists);
  }

  Future<void> approveFollowRequest({
    required String currentUid,
    required String requesterUid,
  }) async {
    final batch = _firestore.batch();

    final requestRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection(AppConstants.followRequestsCollection)
        .doc(requesterUid);

    final followerRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('followers')
        .doc(requesterUid);

    final followingRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(requesterUid)
        .collection('following')
        .doc(currentUid);

    final currentUserRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid);
    final requesterUserRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(requesterUid);

    batch.delete(requestRef);
    batch.set(followerRef, {
      'uid': requesterUid,
      'followedAt': DateTime.now().toIso8601String(),
    });
    batch.set(followingRef, {
      'uid': currentUid,
      'followedAt': DateTime.now().toIso8601String(),
    });
    batch.update(currentUserRef, {'followersCount': FieldValue.increment(1)});
    batch.update(requesterUserRef, {'followingCount': FieldValue.increment(1)});

    await batch.commit();

    // Tell the requester their follow was approved (best-effort).
    try {
      final approverDoc = await currentUserRef.get();
      final approverData = approverDoc.data() ?? {};
      await NotificationRepository(_firestore).createNotification(
        NotificationModel(
          id: '',
          targetUid: requesterUid,
          actorUid: currentUid,
          actorUsername: (approverData['username'] as String?) ?? '',
          actorDisplayName:
              (approverData['displayName'] as String?) ?? 'Someone',
          actorPhotoUrl: approverData['photoUrl'] as String?,
          type: NotificationType.follow,
          targetPath: '/profile/$currentUid',
          previewText: 'approved your follow request',
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  // 4. Reject Follow Request
  Future<void> rejectFollowRequest({
    required String currentUid,
    required String requesterUid,
  }) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection(AppConstants.followRequestsCollection)
        .doc(requesterUid)
        .delete();
  }

  /// Cancels a follow request the current user previously **sent** to
  /// [targetUid] (i.e. deletes `users/{targetUid}/follow_requests/{currentUid}`).
  Future<void> cancelFollowRequest({
    required String currentUid,
    required String targetUid,
  }) async {
    if (currentUid.isEmpty || targetUid.isEmpty) return;
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(targetUid)
        .collection(AppConstants.followRequestsCollection)
        .doc(currentUid)
        .delete();
  }

  // 5. Block User
  Future<void> blockUser({
    required String currentUid,
    required String targetUid,
  }) async {
    await unfollowUser(currentUid: currentUid, targetUid: targetUid);
    await unfollowUser(currentUid: targetUid, targetUid: currentUid);

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection(AppConstants.blocksCollection)
        .doc(targetUid)
        .set({'blockedAt': DateTime.now().toIso8601String()});
  }

  // 6. Unblock User
  Future<void> unblockUser({
    required String currentUid,
    required String targetUid,
  }) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection(AppConstants.blocksCollection)
        .doc(targetUid)
        .delete();
  }

  // 7. Remove Follower
  Future<void> removeFollower({
    required String currentUid,
    required String followerUid,
  }) async {
    await unfollowUser(currentUid: followerUid, targetUid: currentUid);
  }

  Future<bool> isFollowing(String currentUid, String targetUid) async {
    if (currentUid.isEmpty || targetUid.isEmpty) return false;
    final doc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('following')
        .doc(targetUid)
        .get();
    return doc.exists;
  }

  Future<bool> toggleNotificationMute({
    required String currentUid,
    required String actorUid,
  }) async {
    if (currentUid.isEmpty || actorUid.isEmpty || currentUid == actorUid) {
      throw ArgumentError('Invalid notification mute target.');
    }
    final muteRef = _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('muted_notification_senders')
        .doc(actorUid);
    final current = await muteRef.get();
    if (current.exists) {
      await muteRef.delete();
      return false;
    }
    await muteRef.set({'mutedAt': FieldValue.serverTimestamp()});
    return true;
  }

  Future<FollowingPage> getFollowingPage(
    String uid, {
    String? afterUid,
    int limit = 20,
  }) async {
    if (uid.isEmpty) {
      return const FollowingPage(
        users: [],
        followedAt: {},
        cursorUid: null,
        hasMore: false,
      );
    }
    Query<Map<String, dynamic>> query = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .orderBy(FieldPath.documentId)
        .limit(limit + 1);
    if (afterUid != null && afterUid.isNotEmpty) {
      query = query.startAfter([afterUid]);
    }
    final snapshot = await query.get();
    final hasMore = snapshot.docs.length > limit;
    final relationships = snapshot.docs.take(limit).toList();
    final profiles = await Future.wait(
      relationships.map((relationship) async {
        final profileDoc = await _firestore
            .collection(AppConstants.usersCollection)
            .doc(relationship.id)
            .get();
        if (!profileDoc.exists || profileDoc.data() == null) return null;
        return UserProfile.fromMap(profileDoc.data()!, profileDoc.id);
      }),
    );
    final dates = <String, DateTime>{};
    for (final relationship in relationships) {
      final value = relationship.data()['followedAt'];
      final date = value is Timestamp
          ? value.toDate()
          : value is String
          ? DateTime.tryParse(value)
          : null;
      if (date != null) dates[relationship.id] = date;
    }
    return FollowingPage(
      users: profiles.whereType<UserProfile>().toList(),
      followedAt: dates,
      cursorUid: relationships.isEmpty ? afterUid : relationships.last.id,
      hasMore: hasMore,
    );
  }

  Future<Map<String, int>> getMutualFollowerCounts(
    String uid,
    Iterable<String> targetUids,
  ) async {
    if (uid.isEmpty) return {};
    final ownerFollowers = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('followers')
        .get();
    final ownerFollowerUids = ownerFollowers.docs.map((doc) => doc.id).toSet();
    final targets = targetUids.where((targetUid) => targetUid != uid).toSet();
    final counts = await Future.wait(
      targets.map((targetUid) async {
        final targetFollowers = await _firestore
            .collection(AppConstants.usersCollection)
            .doc(targetUid)
            .collection('followers')
            .get();
        final count = targetFollowers.docs
            .where((doc) => ownerFollowerUids.contains(doc.id))
            .length;
        return MapEntry(targetUid, count);
      }),
    );
    return Map<String, int>.fromEntries(counts);
  }

  Stream<bool> isFollowingStream(String currentUid, String targetUid) {
    if (currentUid.isEmpty || targetUid.isEmpty) return Stream.value(false);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(currentUid)
        .collection('following')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  // Get list of followers for a user
  Future<List<UserProfile>> getFollowers(
    String uid, {
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    if (uid.isEmpty) return [];
    Query query = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('followers')
        .limit(limit);

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    final snapshot = await query.get();
    final followers = <UserProfile>[];

    for (final doc in snapshot.docs) {
      final userDoc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(doc.id)
          .get();
      if (userDoc.exists) {
        followers.add(UserProfile.fromMap(userDoc.data()!, userDoc.id));
      }
    }

    return followers;
  }

  /// Live follower profiles for a profile's Followers tab.
  Stream<List<UserProfile>> streamFollowers(String uid) {
    if (uid.isEmpty) return Stream.value(<UserProfile>[]);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('followers')
        .snapshots()
        .asyncMap((snapshot) async {
          final profiles = await Future.wait(
            snapshot.docs.map((followerDoc) async {
              final profile = await _firestore
                  .collection(AppConstants.usersCollection)
                  .doc(followerDoc.id)
                  .get();
              if (!profile.exists || profile.data() == null) return null;
              return UserProfile.fromMap(profile.data()!, profile.id);
            }),
          );
          final followers = profiles.whereType<UserProfile>().toList();
          followers.sort(
            (a, b) => a.displayNameOrUsername.toLowerCase().compareTo(
              b.displayNameOrUsername.toLowerCase(),
            ),
          );
          return followers;
        });
  }

  // Get list of users that current user is following
  Future<List<UserProfile>> getFollowing(
    String uid, {
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    if (uid.isEmpty) return [];
    Query query = _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .limit(limit);

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    final snapshot = await query.get();
    final following = <UserProfile>[];

    for (final doc in snapshot.docs) {
      final userDoc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(doc.id)
          .get();
      if (userDoc.exists) {
        following.add(UserProfile.fromMap(userDoc.data()!, userDoc.id));
      }
    }

    return following;
  }

  /// Streams every followed account ID without loading each profile document.
  Stream<Set<String>> streamFollowingUids(String uid) {
    if (uid.isEmpty) return Stream.value(<String>{});
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet());
  }

  /// Streams the target user IDs the current user still has a **pending follow
  /// request** to (private accounts). Backed by a collection-group query over
  /// `users/{target}/follow_requests` filtered by `fromUid`, so the "Requested"
  /// state survives a reload instead of living only in screen memory.
  Stream<Set<String>> streamSentFollowRequestUids(String uid) {
    if (uid.isEmpty) return Stream.value(<String>{});
    return _firestore
        .collectionGroup(AppConstants.followRequestsCollection)
        .where('fromUid', isEqualTo: uid)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.reference.parent.parent?.id ?? '')
              .where((targetUid) => targetUid.isNotEmpty)
              .toSet(),
        );
  }

  /// Live follow requests for [uid], each hydrated with its real `requestedAt`
  /// (from the request doc) and the number of **mutual** followers (people who
  /// follow both you and the requester). Backed by the `follow_requests`
  /// snapshot stream so a new request or an approve/reject updates the list in
  /// real time without a manual refresh.
  Stream<List<UserProfile>> streamFollowRequests(String uid) {
    if (uid.isEmpty) return Stream.value(<UserProfile>[]);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.followRequestsCollection)
        .snapshots()
        .asyncMap((snapshot) async {
          if (snapshot.docs.isEmpty) return <UserProfile>[];

          // Your follower ids — used to compute mutuals per requester.
          final yourFollowersSnapshot = await _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .collection('followers')
              .get();
          final yourFollowerUids = yourFollowersSnapshot.docs
              .map((doc) => doc.id)
              .toSet();

          final profiles = await Future.wait(
            snapshot.docs.map((doc) async {
              final requesterUid = doc.id;
              final userDoc = await _firestore
                  .collection(AppConstants.usersCollection)
                  .doc(requesterUid)
                  .get();
              if (!userDoc.exists || userDoc.data() == null) return null;
              final requestedAt = _parseFollowDate(doc.data()['createdAt']);
              final mutual = await _mutualCountFor(
                requesterUid,
                yourFollowerUids,
              );
              final profile = UserProfile.fromMap(userDoc.data()!, userDoc.id);
              return profile.copyWith(
                mutualFollowers: mutual,
                requestedAt: requestedAt ?? profile.requestedAt,
              );
            }),
          );

          final list = profiles.whereType<UserProfile>().toList()
            ..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));
          return list;
        });
  }

  /// Number of accounts that follow both [uid] and [otherUid].
  Future<int> _mutualCountFor(String otherUid, Set<String> yourFollowerUids) async {
    if (yourFollowerUids.isEmpty) return 0;
    final theirFollowers = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(otherUid)
        .collection('followers')
        .get();
    return theirFollowers.docs
        .where((doc) => yourFollowerUids.contains(doc.id))
        .length;
  }

  DateTime? _parseFollowDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    if (value is DateTime) return value;
    return null;
  }

  /// Live profiles the user follows (newest follow first via client sort).
  Stream<List<UserProfile>> streamFollowing(String uid) {
    if (uid.isEmpty) return Stream.value(<UserProfile>[]);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .snapshots()
        .asyncMap((snapshot) async {
          final profiles = await Future.wait(
            snapshot.docs.map((doc) async {
              final profile = await _firestore
                  .collection(AppConstants.usersCollection)
                  .doc(doc.id)
                  .get();
              if (!profile.exists || profile.data() == null) return null;
              return UserProfile.fromMap(profile.data()!, profile.id);
            }),
          );
          final following = profiles.whereType<UserProfile>().toList();
          following.sort(
            (a, b) => a.displayNameOrUsername.toLowerCase().compareTo(
              b.displayNameOrUsername.toLowerCase(),
            ),
          );
          return following;
        });
  }

  /// Live count of an account's followers, derived from the actual
  /// `users/{uid}/followers` subcollection size (source of truth) rather than
  /// the denormalized `followersCount` field, so it can never drift.
  Stream<int> streamFollowersCount(String uid) {
    if (uid.isEmpty) return Stream.value(0);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('followers')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Live count of the accounts an account follows, from the
  /// `users/{uid}/following` subcollection size.
  Stream<int> streamFollowingCount(String uid) {
    if (uid.isEmpty) return Stream.value(0);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Live following list enriched with each relationship's `followedAt` (from
  /// the `following` doc) and the number of **mutual** followers, returned as
  /// [FollowingUser]s for the Following screen. Backed by the `following`
  /// snapshot stream, so following/unfollowing anywhere updates the list in
  /// real time. Default order is most-recently-followed first.
  Stream<List<FollowingUser>> streamFollowingUsers(String uid) {
    if (uid.isEmpty) return Stream.value(const <FollowingUser>[]);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection('following')
        .snapshots()
        .asyncMap((snapshot) async {
          if (snapshot.docs.isEmpty) return const <FollowingUser>[];
          final followedAt = <String, DateTime>{};
          final uids = <String>[];
          for (final doc in snapshot.docs) {
            uids.add(doc.id);
            final date = _parseFollowDate(doc.data()['followedAt']);
            if (date != null) followedAt[doc.id] = date;
          }

          final yourFollowers = await _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .collection('followers')
              .get();
          final yourFollowerUids = yourFollowers.docs
              .map((doc) => doc.id)
              .toSet();

          final results = await Future.wait(
            uids.map((targetUid) async {
              final profileDoc = await _firestore
                  .collection(AppConstants.usersCollection)
                  .doc(targetUid)
                  .get();
              if (!profileDoc.exists || profileDoc.data() == null) return null;
              final profile = UserProfile.fromMap(
                profileDoc.data()!,
                profileDoc.id,
              );
              final mutual = await _mutualCountFor(
                targetUid,
                yourFollowerUids,
              );
              return FollowingUser(
                user: profile,
                status: FollowingStatus.following,
                isVerified: profile.isVerified,
                mutualFollowers: mutual,
                followedAt: followedAt[targetUid],
              );
            }),
          );

          final users = results.whereType<FollowingUser>().toList()
            ..sort((a, b) {
              final at = a.followedAt ?? DateTime(0);
              final bt = b.followedAt ?? DateTime(0);
              return bt.compareTo(at);
            });
          return users;
        });
  }

  // Get count of follow requests for a user (stream)
  Stream<int> followRequestsCountStream(String uid) {
    if (uid.isEmpty) return Stream.value(0);
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.followRequestsCollection)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Stream<List<UserProfile>> searchUsers(String queryText) {
    if (queryText.isEmpty) {
      return Stream.value([]);
    }
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('username', isGreaterThanOrEqualTo: queryText.toLowerCase())
        .where('username', isLessThanOrEqualTo: '${queryText.toLowerCase()}\nz')
        .limit(AppConstants.usersPerPage)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => UserProfile.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }
}
