import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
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

  // Get list of follow requests for a user
  Future<List<UserProfile>> getFollowRequests(String uid) async {
    if (uid.isEmpty) return [];
    final snapshot = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .collection(AppConstants.followRequestsCollection)
        .get();

    final requests = <UserProfile>[];

    for (final doc in snapshot.docs) {
      final requesterUid = doc.id;
      final userDoc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(requesterUid)
          .get();
      if (userDoc.exists) {
        requests.add(UserProfile.fromMap(userDoc.data()!, userDoc.id));
      }
    }

    return requests;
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
