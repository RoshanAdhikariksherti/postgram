import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/config/app_constants.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/shared/models/notification_model.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(FirebaseFirestore.instance);
});

/// Live count of unread notifications for the signed-in user (drives the
/// notification bell badge). Emits 0 when signed out.
final unreadNotificationCountProvider = StreamProvider<int>((ref) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
  if (uid.isEmpty) return Stream.value(0);
  return ref.watch(notificationRepositoryProvider).streamUnreadCount(uid);
});

/// Firestore-backed notifications (`notifications` collection, keyed by
/// `targetUid`). Event creation is invoked from social actions (follow,
/// like, comment, repost) at the repository layer; push delivery via FCM
/// remains a separate concern handled by [NotificationService].
class NotificationRepository {
  final FirebaseFirestore _firestore;

  NotificationRepository(this._firestore);

  DocumentReference<Map<String, dynamic>> _preferenceDocument(String uid) =>
      _userDocument(uid)
          .collection('preferences')
          .doc('notification_preferences');

  Future<Map<String, dynamic>> getNotificationPreferences(String uid) async =>
      (await _preferenceDocument(uid).get()).data() ?? <String, dynamic>{};

  Future<void> saveNotificationPreferences(
    String uid,
    Map<String, dynamic> preferences,
  ) async {
    if (uid.isEmpty) {
      throw StateError('Sign in to save notification preferences.');
    }
    await _preferenceDocument(uid).set({
      ...preferences,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  DocumentReference<Map<String, dynamic>> _userDocument(String uid) {
    return _firestore.collection(AppConstants.usersCollection).doc(uid);
  }

  /// Waits briefly for profile provisioning to finish before registering FCM.
  /// A token write must never create a partial user profile.
  Future<bool> waitForUserDocument(String uid) async {
    if (uid.isEmpty) return false;

    final userDocument = _userDocument(uid);
    try {
      final snapshot = await userDocument.get();
      if (snapshot.exists) return true;

      await userDocument
          .snapshots()
          .firstWhere((snapshot) => snapshot.exists)
          .timeout(const Duration(seconds: 20));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Stores the real FCM token on the existing signed-in user's document.
  Future<void> saveFcmToken(String uid, String token) async {
    if (uid.isEmpty || token.isEmpty) return;

    await _userDocument(uid).update({'fcmToken': token});
  }

  /// Removes this installation's token only if it has not already been
  /// replaced by another token for the same user.
  Future<void> deleteFcmToken(String uid, String expectedToken) async {
    if (uid.isEmpty || expectedToken.isEmpty) return;

    final userDocument = _userDocument(uid);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userDocument);
      if (!snapshot.exists || snapshot.data()?['fcmToken'] != expectedToken) {
        return;
      }
      transaction.update(userDocument, {
        'fcmToken': FieldValue.delete(),
      });
    });
  }

  Stream<List<NotificationModel>> streamNotifications(String uid) {
    return _notificationQuery(uid)
        .snapshots()
        .asyncMap((snap) => _filterNotifications(uid, snap));
  }

  /// Live count of unread notifications that would actually be shown in the
  /// list (muted senders and disabled preference categories excluded), so a
  /// badge never over-counts relative to [streamNotifications].
  Stream<int> streamUnreadCount(String uid) {
    if (uid.isEmpty) return Stream.value(0);
    return _notificationQuery(uid)
        .snapshots()
        .asyncMap((snap) async {
      final visible = await _filterNotifications(uid, snap);
      return visible.where((n) => !n.isRead).length;
    });
  }

  Query<Map<String, dynamic>> _notificationQuery(String uid) => _firestore
      .collection(AppConstants.notificationsCollection)
      .where('targetUid', isEqualTo: uid)
      .limit(100);

  Future<List<NotificationModel>> _filterNotifications(
    String uid,
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    final mutedSnapshot = await _userDocument(uid)
        .collection('muted_notification_senders')
        .get();
    final mutedActors = mutedSnapshot.docs.map((doc) => doc.id).toSet();
    final preferences = await getNotificationPreferences(uid);
    return snap.docs
        .map((doc) => NotificationModel.fromMap(doc.data(), doc.id))
        .where((notification) => !mutedActors.contains(notification.actorUid))
        .where((notification) => _isEnabled(notification.type, preferences))
        .toList()
      // Client-side sort: a server-side orderBy('createdAt') would require a
      // composite Firestore index (targetUid + createdAt DESC) that is not
      // deployed; without it the stream fails with failed-precondition.
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Maps a notification type onto the preference switches saved by
  /// [NotificationPreferencesScreen].
  bool _isEnabled(
    NotificationType type,
    Map<String, dynamic> preferences,
  ) {
    final push = preferences['push'];
    if (push is! Map) return true;
    final key = switch (type) {
      NotificationType.like => 'Likes',
      NotificationType.comment => 'Comments',
      NotificationType.repost => 'Reposts',
      NotificationType.follow => 'New Followers',
      NotificationType.mention => 'Mentions',
      NotificationType.call => 'Calls',
      NotificationType.liveInvite => 'Live Streams',
      NotificationType.live => 'Live Streams',
      NotificationType.system => null,
    };
    if (key == null) return true;
    final value = push[key];
    if (value is bool) return value;
    return true;
  }

  /// Fire-and-forget event write. Never throws into the caller's flow.
  Future<void> createNotification(NotificationModel notification) async {
    try {
      final reference =
          _firestore.collection(AppConstants.notificationsCollection).doc();
      await reference.set(notification.toMap());
    } catch (e) {
      // Notifications are non-critical side effects.
      assert(false, 'Failed to create notification: $e');
    }
  }

  /// Fan-out write for many recipients (e.g. followers of a new post). Uses a
  /// batched write in 400-operation chunks so a broadcast costs one round-trip
  /// per chunk instead of one per follower. Never throws into the caller.
  Future<void> createNotifications(
    Iterable<NotificationModel> notifications,
  ) async {
    try {
      final maps = notifications.map((n) => n.toMap()).toList();
      for (var start = 0; start < maps.length; start += 400) {
        final batch = _firestore.batch();
        for (final map
            in maps.skip(start).take(400)) {
          batch.set(
            _firestore.collection(AppConstants.notificationsCollection).doc(),
            map,
          );
        }
        await batch.commit();
      }
    } catch (e) {
      assert(false, 'Failed to create notifications: $e');
    }
  }

  Future<void> markRead(String notificationId) async {
    if (notificationId.isEmpty) return;
    await _firestore
        .collection(AppConstants.notificationsCollection)
        .doc(notificationId)
        .update({'isRead': true});
  }

  Future<void> deleteNotification(String notificationId) async {
    if (notificationId.isEmpty) return;
    await _firestore
        .collection(AppConstants.notificationsCollection)
        .doc(notificationId)
        .delete();
  }

  Future<void> muteSender(String uid, String actorUid) async {
    if (uid.isEmpty || actorUid.isEmpty) return;
    await _userDocument(uid)
        .collection('muted_notification_senders')
        .doc(actorUid)
        .set({'mutedAt': FieldValue.serverTimestamp()});
  }

  Future<void> unmuteSender(String uid, String actorUid) async {
    if (uid.isEmpty || actorUid.isEmpty) return;
    await _userDocument(uid)
        .collection('muted_notification_senders')
        .doc(actorUid)
        .delete();
  }

  Future<void> markAllRead(String uid) async {
    final docs = await _firestore
        .collection(AppConstants.notificationsCollection)
        .where('targetUid', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();
    final batch = _firestore.batch();
    for (final doc in docs.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}
