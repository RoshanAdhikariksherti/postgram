import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/user_profile.dart';

/// Repository for the Close Friends list.
///
/// The single source of truth is `users/{uid}/closeFriends/{friendId}` with an
/// `addedAt` field. Every surface that needs to know "is X a close friend of Y"
/// or "who is on my close friends list" reads from the live streams defined
/// here, so adding/removing a friend propagates instantly (and cross-device)
/// without a manual refresh.
class CloseFriendsRepository {
  CloseFriendsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String uid) => _firestore
      .collection(AppConstants.usersCollection)
      .doc(uid)
      .collection('closeFriends');

  /// Live set of close-friend uids for [uid]. Emits immediately from the local
  /// cache and then on every remote change, so a tap to add/remove reflects in
  /// the UI at once.
  Stream<Set<String>> streamCloseFriendIds(String uid) {
    if (uid.isEmpty) return Stream.value(<String>{});
    return _collection(uid).snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => doc.id).toSet(),
        );
  }

  /// Live close-friends list for [uid], hydrated to [UserProfile]s and ordered
  /// newest-added first. Friend docs whose user profile cannot be read are
  /// skipped so a single permission/network hiccup never empties the list.
  Stream<List<UserProfile>> streamCloseFriends(String uid) {
    if (uid.isEmpty) return Stream.value(<UserProfile>[]);
    return _collection(uid).snapshots().asyncMap((snapshot) async {
      final entries = snapshot.docs
          .map((doc) => MapEntry(doc.id, doc.data()['addedAt']))
          .toList();
      if (entries.isEmpty) return <UserProfile>[];

      // Sort newest first. addedAt may be a Timestamp, ISO string, or missing
      // (legacy docs) — normalise defensively.
      int rankAddedAt(dynamic value) {
        if (value is Timestamp) return value.seconds;
        if (value is String) {
          final parsed = DateTime.tryParse(value);
          if (parsed != null) return parsed.millisecondsSinceEpoch ~/ 1000;
        }
        return 0;
      }

      entries.sort((a, b) => rankAddedAt(b.value).compareTo(
            rankAddedAt(a.value),
          ));
      final orderedIds = entries.map((e) => e.key).toList();

      final profiles = <UserProfile>[];
      // Firestore `whereIn` caps at 30 document ids per query.
      for (var i = 0; i < orderedIds.length; i += 30) {
        final chunk = orderedIds.sublist(
          i,
          (i + 30 > orderedIds.length) ? orderedIds.length : i + 30,
        );
        try {
          final usersSnap = await _firestore
              .collection(AppConstants.usersCollection)
              .where(FieldPath.documentId, whereIn: chunk)
              .get();
          final byId = <String, UserProfile>{};
          for (final doc in usersSnap.docs) {
            byId[doc.id] = UserProfile.fromMap(doc.data(), doc.id);
          }
          for (final id in chunk) {
            final profile = byId[id];
            if (profile != null) profiles.add(profile);
          }
        } catch (_) {
          // Non-fatal: keep whatever we resolved so far.
        }
      }

      // Preserve the newest-first ordering across chunks.
      final orderIndex = {
        for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
      };
      profiles.sort(
        (a, b) => (orderIndex[a.uid] ?? 0).compareTo(orderIndex[b.uid] ?? 0),
      );
      return profiles;
    });
  }

  /// One-shot close-friend ids — used at publish time to snapshot the audience
  /// into a post/story's `allowedViewerUids`.
  Future<List<String>> getCloseFriendIds(String uid) async {
    if (uid.isEmpty) return const [];
    try {
      final snapshot = await _collection(uid).get();
      return snapshot.docs.map((doc) => doc.id).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Adds [friendId] to [uid]'s close friends (idempotent merge).
  Future<void> addCloseFriend({
    required String uid,
    required String friendId,
  }) async {
    await _collection(uid).doc(friendId).set({
      'uid': friendId,
      'addedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Removes [friendId] from [uid]'s close friends.
  Future<void> removeCloseFriend({
    required String uid,
    required String friendId,
  }) async {
    await _collection(uid).doc(friendId).delete();
  }

  /// Toggles membership, returning the new state (true = now a close friend).
  Future<bool> toggleCloseFriend({
    required String uid,
    required String friendId,
  }) async {
    final doc = _collection(uid).doc(friendId);
    final existing = await doc.get();
    if (existing.exists) {
      await doc.delete();
      return false;
    }
    await doc.set({
      'uid': friendId,
      'addedAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  /// Replaces the whole list with [ids] (batch diff) — used by the bulk editor.
  Future<void> setCloseFriends({
    required String uid,
    required List<String> ids,
  }) async {
    final collection = _collection(uid);
    final existing = await collection.get();
    final existingIds = existing.docs.map((doc) => doc.id).toSet();
    final target = ids.toSet();

    final batch = _firestore.batch();
    for (final id in target.difference(existingIds)) {
      batch.set(collection.doc(id), {
        'uid': id,
        'addedAt': FieldValue.serverTimestamp(),
      });
    }
    for (final id in existingIds.difference(target)) {
      batch.delete(collection.doc(id));
    }
    await batch.commit();
  }
}

final closeFriendsRepositoryProvider = Provider<CloseFriendsRepository>((ref) {
  return CloseFriendsRepository(FirebaseFirestore.instance);
});

/// Live close-friend uid set for the signed-in user (empty when signed out).
final myCloseFriendIdsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
  return ref.watch(closeFriendsRepositoryProvider).streamCloseFriendIds(uid);
});

/// Live hydrated close-friends list for the signed-in user.
final myCloseFriendsProvider = StreamProvider<List<UserProfile>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
  return ref.watch(closeFriendsRepositoryProvider).streamCloseFriends(uid);
});

/// Live close-friend uid set for an arbitrary [uid] (e.g. another profile's
/// list, when the rules permit — owner only — otherwise empty).
final closeFriendIdsProvider = StreamProvider.autoDispose
    .family<Set<String>, String>((ref, uid) {
      return ref.watch(closeFriendsRepositoryProvider).streamCloseFriendIds(uid);
    });

/// Convenience: whether [friendId] is currently a close friend of the signed-in
/// user, derived from the live [myCloseFriendIdsProvider].
final isMyCloseFriendProvider = Provider.family<bool, String>((ref, friendId) {
  final ids = ref.watch(myCloseFriendIdsProvider).valueOrNull;
  return ids != null && ids.contains(friendId);
});
